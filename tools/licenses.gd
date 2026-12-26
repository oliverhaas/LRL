extends SceneTree
## Prints the licence texts of Godot and of what is built into it, for tools/export.sh.


func _init() -> void:
	print("LRL is made with the Godot Engine (https://godotengine.org).\n\n", Engine.get_license_text())
	print("\nGodot contains these parts of other projects:\n")
	for part in Engine.get_copyright_info():
		print("- ", part.name)
		for p in part.parts:
			for c in p.copyright:
				print("    (c) ", c)
			print("    License: ", p.license)
	var texts := Engine.get_license_info()
	for name in texts:
		print("\n\n=== ", name, " ===\n\n", texts[name])
	quit()
