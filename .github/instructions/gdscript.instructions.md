---
description: "Use when writing or editing GDScript (.gd): static typing, naming, signals, node references, performance and Web-safety rules for Godot 4.8."
applyTo: "**/*.gd"
---
- Type every variable, parameter and return (`var speed: float = 0.0`, `func f(x: int) -> void`). Use `:=` only when the type is obvious.
- `@export` for tunables, `@onready` for node refs. Prefer `%UniqueName` or exported `NodePath`s over `get_node("a/b/c")` chains.
- `class_name` in PascalCase; files, folders, variables and functions in lowercase snake_case; constants in UPPER_SNAKE; signals past tense (`landed`, `vehicle_mounted`).
- Signals up, calls down. A scene never reaches into its parent; the parent injects references.
- Physics and movement only in `_physics_process`; no `await` there. Cache lookups in `_ready`; no `Array`/`Dictionary`/`String` allocation in hot paths.
- Resources for data. Never mutate a shared resource at runtime: `duplicate()` it first.
- Use InputMap actions (`Input.get_axis("move_left", "move_right")`), never raw keycodes.
- Web-safe: no `Thread`, no `AudioStreamGenerator`, no reliance on AudioEffects.
- Errors at boundaries only: `push_warning` / `push_error` for bad input or files; `assert` for programmer errors.
- Godot 3 APIs are wrong here: no `export`, `onready`, `yield`, `connect("sig", obj, "m")`, `instance()`, `KinematicBody`, `Spatial`, `move_and_slide(vel)`, `rand_range`.
- Known pitfalls: (add a bullet when the same mistake happens twice)
