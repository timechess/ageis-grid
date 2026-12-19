extends "res://tests/coop/LocalPeers.gd"

func _initialize() -> void:
	var pilot := preload("Pilot.gd").new()
	root.add_child(pilot)
	process_frame.connect(func() -> void:
		if pilot.ui and pilot.ui.party and pilot.ui.party.radio.ice.is_empty():
			local_peer(pilot.ui.party.radio)
	)
	change_scene_to_file("res://src/app/Game.tscn")
