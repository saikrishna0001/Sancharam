@tool
class_name MotionBlurEffect
extends CompositorEffect
## Speed motion blur, run after the transparent pass (before tonemapping) on a camera's
## Compositor. Each pixel is smeared along its screen motion from the velocity buffer, as a
## camera shutter open for `shutter_time` would; the frame rate does not change how long
## the smear is. The owner sets `strength` (0..1) and turns `enabled` off when it is 0, so
## the velocity buffer and both passes cost nothing standing still or on foot.
## Shaders: motion_blur_copy.glsl (copy of the frame), motion_blur.glsl (the smear).

const CONTEXT: StringName = &"motion_blur"
const COPY: StringName = &"copy"
const GROUP: int = 8  ## local size of both shaders
const COPY_SHADER: RDShaderFile = preload("res://core/rendering/motion_blur_copy.glsl")
const BLUR_SHADER: RDShaderFile = preload("res://core/rendering/motion_blur.glsl")

## 0..1, set from the game thread each frame (read on the render thread).
var strength: float = 0.0
@export var shutter_time: float = 0.012  ## s the shutter is open at full strength
@export var max_length: float = 0.035  ## longest smear, share of the screen width
@export_range(4, 24) var samples: int = 10

var _rd: RenderingDevice
var _copy_shader: RID
var _copy_pipeline: RID
var _blur_shader: RID
var _blur_pipeline: RID
var _sampler: RID  ## linear, for the frame
var _point: RID  ## nearest, for depth and velocity
var _prev_basis: Basis = Basis.IDENTITY
var _last_usec: int = 0
var _copy_push := PackedByteArray()  ## 16 bytes: vec2 size, pad
var _blur_push := PackedByteArray()  ## 80 bytes, the Params block of motion_blur.glsl
var _u_color_in := RDUniform.new()
var _u_copy_out := RDUniform.new()
var _u_color_out := RDUniform.new()
var _u_source := RDUniform.new()
var _u_velocity := RDUniform.new()
var _u_depth := RDUniform.new()
var _copy_set: Array[RDUniform] = []
var _blur_set: Array[RDUniform] = []


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	needs_motion_vectors = true
	enabled = false
	_copy_push.resize(16)
	_blur_push.resize(80)
	_copy_push.fill(0)
	_blur_push.fill(0)
	_setup_uniform(_u_color_in, RenderingDevice.UNIFORM_TYPE_IMAGE, 0)
	_setup_uniform(_u_copy_out, RenderingDevice.UNIFORM_TYPE_IMAGE, 1)
	_setup_uniform(_u_color_out, RenderingDevice.UNIFORM_TYPE_IMAGE, 0)
	_setup_uniform(_u_source, RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, 1)
	_setup_uniform(_u_velocity, RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, 2)
	_setup_uniform(_u_depth, RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, 3)
	_copy_set = [_u_color_in, _u_copy_out]
	_blur_set = [_u_color_out, _u_source, _u_velocity, _u_depth]
	RenderingServer.call_on_render_thread(_create)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd:
		for rid: RID in [_sampler, _point, _copy_shader, _blur_shader]:  # pipelines go with their shader
			if rid.is_valid():
				_rd.free_rid(rid)


## Shutter strength for a vehicle at `kmh`: none below `from_kmh`, full at `full_kmh`.
static func strength_for_speed(kmh: float, from_kmh: float, full_kmh: float) -> float:
	return smoothstep(from_kmh, full_kmh, kmh)


static func _setup_uniform(u: RDUniform, type: RenderingDevice.UniformType, binding: int) -> void:
	u.uniform_type = type
	u.binding = binding


func _create() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return  # headless or a renderer without compute
	_copy_shader = _make_shader(COPY_SHADER)
	_blur_shader = _make_shader(BLUR_SHADER)
	if not _copy_shader.is_valid() or not _blur_shader.is_valid():
		return
	_copy_pipeline = _rd.compute_pipeline_create(_copy_shader)
	_blur_pipeline = _rd.compute_pipeline_create(_blur_shader)
	var state := RDSamplerState.new()
	state.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	state.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	state.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	state.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_sampler = _rd.sampler_create(state)
	state.min_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	state.mag_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	_point = _rd.sampler_create(state)


func _make_shader(file: RDShaderFile) -> RID:
	var spirv: RDShaderSPIRV = file.get_spirv()
	if spirv.compile_error_compute != "":
		push_error("MotionBlurEffect: " + spirv.compile_error_compute)
		return RID()
	return _rd.shader_create_from_spirv(spirv)


func _render_callback(_type: int, render_data: RenderData) -> void:
	if _rd == null or not _blur_pipeline.is_valid():
		return
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	var data := render_data.get_render_scene_data() as RenderSceneDataRD
	if buffers == null or data == null:
		return
	var basis: Basis = data.get_cam_transform().basis
	var now: int = Time.get_ticks_usec()
	var dt: float = float(now - _last_usec) * 1e-6
	_last_usec = now
	var turn: Basis = (_prev_basis.inverse() * basis).transposed()  # rows of prev^-1 * current
	_prev_basis = basis
	if dt > 0.1 or dt <= 0.0 or strength <= 0.0:
		return  # first frame after a pause: no previous frame to blur towards
	var size: Vector2i = buffers.get_internal_size()
	if size.x <= 0 or size.y <= 0:
		return
	var views: int = buffers.get_view_count()
	if not buffers.has_texture(CONTEXT, COPY):
		buffers.create_texture(CONTEXT, COPY, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
				RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT,
				RenderingDevice.TEXTURE_SAMPLES_1, size, views, 1, true, false)
	var proj: Projection = data.get_cam_projection()
	_copy_push.encode_float(0, size.x)
	_copy_push.encode_float(4, size.y)
	var p: PackedByteArray = _blur_push
	p.encode_float(0, size.x)
	p.encode_float(4, size.y)
	p.encode_float(8, strength * shutter_time / dt)
	p.encode_float(12, max_length)
	for row: int in 3:
		var r: Vector3 = turn[row]
		p.encode_float(16 + row * 16, r.x)
		p.encode_float(20 + row * 16, r.y)
		p.encode_float(24 + row * 16, r.z)
	p.encode_float(64, proj.x.x)
	p.encode_float(68, proj.y.y)
	p.encode_float(72, samples)
	var gx: int = ceili(size.x / float(GROUP))
	var gy: int = ceili(size.y / float(GROUP))
	for view: int in views:
		var velocity: RID = buffers.get_velocity_layer(view, false)
		if not velocity.is_valid():
			continue
		var color: RID = buffers.get_color_layer(view, false)
		var copy: RID = buffers.get_texture_slice(CONTEXT, COPY, view, 0, 1, 1)
		_u_color_in.clear_ids()
		_u_color_in.add_id(color)
		_u_copy_out.clear_ids()
		_u_copy_out.add_id(copy)
		var list: int = _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(list, _copy_pipeline)
		_rd.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(_copy_shader, 0, _copy_set), 0)
		_rd.compute_list_set_push_constant(list, _copy_push, _copy_push.size())
		_rd.compute_list_dispatch(list, gx, gy, 1)
		_rd.compute_list_end()
		_u_color_out.clear_ids()
		_u_color_out.add_id(color)
		_u_source.clear_ids()
		_u_source.add_id(_sampler)
		_u_source.add_id(copy)
		_u_velocity.clear_ids()
		_u_velocity.add_id(_point)
		_u_velocity.add_id(velocity)
		_u_depth.clear_ids()
		_u_depth.add_id(_point)
		_u_depth.add_id(buffers.get_depth_layer(view, false))
		list = _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(list, _blur_pipeline)
		_rd.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(_blur_shader, 0, _blur_set), 0)
		_rd.compute_list_set_push_constant(list, _blur_push, _blur_push.size())
		_rd.compute_list_dispatch(list, gx, gy, 1)
		_rd.compute_list_end()
