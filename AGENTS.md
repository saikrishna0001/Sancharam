# Sancharam rules
- Godot 4.8, typed GDScript only. Compatibility renderer everywhere (Web must stay possible): no normal/roughness buffer, volumetric fog, TAA/FXAA/SMAA or CompositorEffects; MSAA only; no automatic instancing, use MultiMesh.
- Jolt physics. Vehicles: custom raycast-wheel RigidBody3D + VehicleConfig resources, never VehicleBody3D.
- Style, budgets, decisions: docs/STYLE_BIBLE.md, docs/BUDGETS.md, docs/DECISIONS.md. Plan: docs/PLAN.md.
- Conventions: files/folders lowercase snake_case; PascalCase classes; @export tunables; signals up, calls down; no long node paths; physics in _physics_process; no per-frame allocations; Web-safe (no threads, no procedural audio).
- Assets live next to the scene that uses them; shared items in shared/; third-party in addons/. Fictional brands only.
- Godot 4 API only: @export, @onready, await, signal.connect(callable), instantiate(), CharacterBody3D.velocity + move_and_slide(), Node3D/MeshInstance3D, source_color, randf_range.
- Output: minimal diffs, no recap, state assumptions, give test steps. Do not run builds, tests or exports unless asked.
