---
description: "Use when working on vehicles: VehicleBase, Wheel, VehicleConfig, motorbike balance, raycast suspension, tyre grip, gearbox, chase camera, trailer joints, bot-drive harness."
applyTo: "vehicles/**"
---
- Custom raycast-wheel controller on `RigidBody3D` (Jolt). Never `VehicleBody3D`.
- All tunables live in a `VehicleConfig` Resource (.tres). No magic numbers in scripts.
- VehicleBase must stay vehicle-agnostic: no bike-only code in it; bike balance lives in the bike script/component.
- Physics cheat-sheet and architecture: docs/PLAN.md section 6.4.
- Forces in `_physics_process` via `apply_force(force, position - global_position)`. Fixed-step safe; no allocations per tick.
- Guard rails: clamp forces and speeds, check `is_finite()` on velocities, add flip/stuck recovery (no fail states).
- Input through a `VehicleInput` provider (player, AI, bot, replay), never read `Input` inside VehicleBase.
- Camera rig is a sibling of the vehicle body, never a child.
- Call `reset_physics_interpolation()` after spawning or teleporting.
- Trailer: Jolt ignores some joint softness props; use simple limits plus a kinematic-follower fallback.
- Every change must pass the bot-drive harness (tests/ or gameplay/scenes/test_arena).
