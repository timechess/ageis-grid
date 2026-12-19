extends SceneTree

func _initialize() -> void:
	root.add_child(preload("Pilot.gd").new())
	change_scene_to_file("res://src/app/Game.tscn")
