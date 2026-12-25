---
description: "Use when writing or editing Godot shaders (.gdshader, .gdshaderinc): toon, outline, sky, grass, water; Compatibility renderer limits and global style uniforms."
applyTo: "**/*.{gdshader,gdshaderinc}"
---
- Godot 4.8 shading language. Must compile on the Compatibility renderer (GLES3/WebGL2).
- Not available: normal/roughness buffer, SSR/SSIL, volumetric fog, TAA/FXAA/SMAA, CompositorEffects. Depth and screen textures are available (`hint_depth_texture`, `hint_screen_texture`).
- Style knobs come from global uniforms declared in project.godot: `global uniform float outline_width;`, `outline_color`, `toon_band_1`, `toon_band_2`, `toon_mid_level`, `toon_softness`. Do not hard-code them.
- Colours use `source_color` hints and palette hex values from docs/STYLE_BIBLE.md.
- Toon look: faceted normals (dFdx/dFdy), 3 bands, no specular, shadows via ATTENUATION, ambient left to the Environment (cool tinted).
- Outline: inverted hull only (cull_front, unshaded), constant screen-space width. Do not mix with a depth-edge outline (see docs/DECISIONS.md S3).
- Guard against NaN (normalize zero vectors, divide by max(x, 1e-4)).
- Keep shaders few; prefer one shader with uniforms over many variants.
- Every shader starts with a 2-3 line comment: purpose, what you should see.
- Shared shaders live in shared/shaders/; feature-specific ones next to their scene.
