extends Node
## Autoload "SaveSystem": saves and loads the game as JSON in user://saves/.
## - Every node in the group "persist" with save_state() -> Dictionary and
##   load_state(Dictionary) is saved under its path from the current scene (Player,
##   TimeOfDay, later vehicles and discoveries).
## - Atomic write: the new file is written next to the old one (.tmp), the old one becomes
##   the backup (.bak), then the new one takes its name. A damaged save falls back to the
##   backup; if both are bad, loading fails with a message and the game carries on.
## - Every save has a "version"; older saves are upgraded step by step by MIGRATIONS.

signal saved(slot: int)
signal loaded(slot: int)
signal failed(message: String)

const VERSION: int = 1
const GROUP: StringName = &"persist"

## Where saves live; tests point this at a scratch folder.
var save_dir: String = "user://saves"
var last_error: String = ""


# ---------------------------------------------------------------- public API

func slot_path(slot: int) -> String:
	return save_dir.path_join("slot_%d.json" % slot)


func has_save(slot: int = 0) -> bool:
	var path: String = slot_path(slot)
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


## Saves the current scene's persistent nodes. Returns OK or an error code.
func save_game(slot: int = 0) -> Error:
	var tree: SceneTree = get_tree()
	if tree.current_scene == null:
		return _fail(ERR_UNCONFIGURED, "Nothing to save.")
	var data: Dictionary = collect_state(tree.current_scene)
	DirAccess.make_dir_recursive_absolute(save_dir)
	var err: Error = write_atomic(slot_path(slot), JSON.stringify(data, "\t"))
	if err != OK:
		return _fail(err, "Could not write the save file (error %d)." % err)
	last_error = ""
	saved.emit(slot)
	return OK


## Loads a slot. Changes scene first if the save is from another region.
func load_game(slot: int = 0) -> Error:
	var result: Dictionary = read_slot(slot)
	if not result["ok"]:
		return _fail(ERR_FILE_CORRUPT, result["error"])
	var data: Dictionary = result["data"]
	var tree: SceneTree = get_tree()
	var scene_path: String = str(data.get("scene", ""))
	if scene_path != "" and (tree.current_scene == null or tree.current_scene.scene_file_path != scene_path):
		if not ResourceLoader.exists(scene_path):
			return _fail(ERR_FILE_NOT_FOUND, "The saved region no longer exists.")
		tree.paused = false
		tree.change_scene_to_file(scene_path)
		await tree.scene_changed
	apply_state(tree.current_scene, data)
	last_error = "Loaded from the backup copy (the main save was damaged)." if result["used_backup"] else ""
	loaded.emit(slot)
	return OK


# ---------------------------------------------------------------- state

func collect_state(scene: Node) -> Dictionary:
	var nodes: Dictionary = {}
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		if scene.is_ancestor_of(node) and node.has_method(&"save_state"):
			nodes[str(scene.get_path_to(node))] = node.call(&"save_state")
	return {
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"scene": scene.scene_file_path,
		"nodes": nodes,
	}


func apply_state(scene: Node, data: Dictionary) -> void:
	var nodes: Dictionary = data.get("nodes", {})
	for key: String in nodes:
		var node: Node = scene.get_node_or_null(NodePath(key))
		if node and node.has_method(&"load_state") and nodes[key] is Dictionary:
			node.call(&"load_state", nodes[key])


# ---------------------------------------------------------------- files (static, tested)

## Reads a slot, falling back to its backup. Returns {ok, data, error, used_backup}.
func read_slot(slot: int) -> Dictionary:
	var path: String = slot_path(slot)
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak"):
		return {"ok": false, "data": {}, "error": "No saved game yet.", "used_backup": false}
	var main: Dictionary = parse_save(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) \
			else {"ok": false, "data": {}, "error": "missing"}
	if main["ok"]:
		main["used_backup"] = false
		return main
	var backup: Dictionary = parse_save(FileAccess.get_file_as_string(path + ".bak")) \
			if FileAccess.file_exists(path + ".bak") else {"ok": false, "data": {}, "error": "missing"}
	if backup["ok"]:
		backup["used_backup"] = true
		return backup
	return {"ok": false, "data": {}, "used_backup": false,
		"error": "The saved game is damaged and could not be loaded (%s)." % main["error"]}


## Parses save text and upgrades it to VERSION. Returns {ok, data, error}.
static func parse_save(text: String) -> Dictionary:
	if text.strip_edges().is_empty():
		return {"ok": false, "data": {}, "error": "empty file"}
	var json := JSON.new()
	if json.parse(text) != OK:
		return {"ok": false, "data": {}, "error": "not valid JSON at line %d" % json.get_error_line()}
	if not json.data is Dictionary:
		return {"ok": false, "data": {}, "error": "not a save object"}
	var data: Dictionary = json.data
	var version: int = int(data.get("version", 0))
	if version > VERSION:
		return {"ok": false, "data": {}, "error": "made by a newer version of the game (v%d)" % version}
	data = migrate(data)
	if not data.get("nodes") is Dictionary:
		return {"ok": false, "data": {}, "error": "missing saved state"}
	return {"ok": true, "data": data, "error": ""}


## Upgrades older saves one version at a time.
static func migrate(data: Dictionary) -> Dictionary:
	var version: int = int(data.get("version", 0))
	while version < VERSION:
		match version:
			0:
				data = _migrate_v0_to_v1(data)
		version += 1
		data["version"] = version
	return data


## v0 (prototype) saves kept the player position and clock at the top level.
static func _migrate_v0_to_v1(old: Dictionary) -> Dictionary:
	var nodes: Dictionary = {}
	if old.has("player_position"):
		nodes["Player"] = {"position": old["player_position"], "facing": float(old.get("player_facing", 0.0))}
	if old.has("time"):
		nodes["TimeOfDay"] = {"hours": float(old["time"])}
	return {"version": 1, "saved_at": str(old.get("saved_at", "")),
		"scene": str(old.get("scene", "res://scenes/main/main.tscn")), "nodes": nodes}


## Writes text to path safely: path.tmp first, the old file becomes path.bak, then rename.
static func write_atomic(path: String, text: String) -> Error:
	var tmp: String = path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	f.flush()
	var write_err: Error = f.get_error()
	f.close()
	if write_err != OK:
		DirAccess.remove_absolute(tmp)
		return write_err
	var bak: String = path + ".bak"
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		var err_bak: Error = DirAccess.rename_absolute(path, bak)
		if err_bak != OK:
			return err_bak
	return DirAccess.rename_absolute(tmp, path)


func _fail(err: Error, message: String) -> Error:
	last_error = message
	push_warning("SaveSystem: " + message)
	failed.emit(message)
	return err
