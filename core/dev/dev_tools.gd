class_name DevTools
extends RefCounted
## Helpers for command-line tooling: user args after `--`, screenshots, paths.


## `-- --key=value --flag` -> {"key": "value", "flag": ""}
static func parse_user_args() -> Dictionary:
	var result: Dictionary = {}
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with("--"):
			continue
		var eq: int = arg.find("=")
		if eq == -1:
			result[arg.substr(2)] = ""
		else:
			result[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	return result


static func resolve_path(path: String) -> String:
	if path.begins_with("res://") or path.begins_with("user://"):
		return ProjectSettings.globalize_path(path)
	if path.is_absolute_path():
		return path
	# Relative: from the project folder when run from source, else next to the executable.
	var base: String = ProjectSettings.globalize_path("res://")
	if OS.has_feature("template"):
		base = OS.get_executable_path().get_base_dir()
	return base.path_join(path)


static func save_viewport(viewport: Viewport, path: String) -> Error:
	var out_path: String = resolve_path(path)
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
	var err: Error = viewport.get_texture().get_image().save_png(out_path)
	if err == OK:
		print("Screenshot saved: ", out_path)
	else:
		push_error("Screenshot failed (%s): %s" % [error_string(err), out_path])
	return err


static func timestamp() -> String:
	return Time.get_datetime_string_from_system().replace(":", "").replace("-", "")
