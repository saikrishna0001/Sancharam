extends SceneTree
## CI diagnostics: prints the platform feature tags GDExtension matching uses.

func _initialize() -> void:
	var tags: Array[String] = []
	for f: String in ["linux", "linuxbsd", "macos", "windows", "x86_64", "arm64", "debug", "release", "editor", "template"]:
		if OS.has_feature(f):
			tags.append(f)
	print("FEATURES os=%s arch=%s version=%s tags=%s" % [OS.get_name(), Engine.get_architecture_name(), Engine.get_version_info().string, ",".join(tags)])
	quit()
