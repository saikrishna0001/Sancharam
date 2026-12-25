---
description: "Phase 0 P0-D: Compatibility-safe toon, outline, sky and grass shaders plus palette materials."
agent: "agent"
argument-hint: "slice number or extra constraints"
---
Follow [project rules](../../AGENTS.md), [shaders rules](../instructions/shaders.instructions.md). Source: docs/PROMPTS.md (P0-D).

TASK P0-D: Write Compatibility-safe shaders in shared/shaders/ plus palette materials in shared/materials/.
1) toon.gdshader: albedo (source_color), optional vertex colour, faceted normals via dFdx/dFdy, custom light() with 3 bands from the global uniforms, no specular, ATTENUATION for shadows, ambient left to the Environment.
2) outline.gdshader: inverted hull (cull_front, unshaded), screen-space constant width in pixels at 1080p from outline_width, colour from outline_color, a switch between normal-based and radial extrusion, no NaNs; document limits for hard-edged meshes.
3) sky_gradient.gdshader (sky): zenith, horizon and ground colours, sun disc from LIGHT0, optional flat-shape clouds.
4) grass.gdshader: base-to-tip gradient, world-space wind sway, cull_disabled, fog-compatible.
5) one ShaderMaterial .tres per palette colour sharing one outline material.
Constraints: Godot 4.8 shading language; no normal/roughness buffer. Give a "what you should see" note per shader.

Work in slices. Stop after each slice and wait. If more than 6 files need changes outside the deliverables, stop and ask.
