extends SceneTree

# Editor CLI and standalone builds share the same listener.
func _initialize() -> void:
	root.add_child(preload("SignalNode.gd").new())
