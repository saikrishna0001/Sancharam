---
description: "Use when writing or editing Godot shaders (.gdshader, .gdshaderinc): grass, sky, water, foliage wind; Forward+ renderer; low-poly realistically lit style."
applyTo: "**/*.{gdshader,gdshaderinc}"
---
- Godot 4.8 shading language, Forward+ renderer (desktop). Web is not a target (D-21).
- Prefer `StandardMaterial3D` palette materials (shared/materials/pal_*.tres). Write a shader only when a material cannot do it (wind sway, sky, water, vertex effects).
- Style (docs/STYLE_BIBLE.md): low-poly shapes under realistic soft light. Use the default PBR light model: no custom toon `light()`, no ink outlines.
- Colours use `source_color` hints and palette hex values; set ROUGHNESS explicitly (0.8-0.95 for natural surfaces).
- Sky shaders must not use TIME (the sky feeds ambient light; TIME forces a radiance update every frame). Animate through uniforms from a script.
- Guard against NaN (normalize zero vectors, divide by max(x, 1e-4)).
- Every shader starts with a 2-3 line comment: purpose, what you should see.
- Shared shaders live in shared/shaders/; feature-specific ones next to their scene.
