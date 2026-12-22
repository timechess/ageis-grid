extends Node

# Optional private signaling endpoint. Keep this listener on loopback behind
# a TLS WebSocket reverse proxy. No telemetry, save or battle data is stored.
const Beacon := preload("res://src/coop/Beacon.gd")
var service := Beacon.new()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var port := args[0].to_int() if args.size() else 9076
	var protocol := Beacon.AUTO_PROTOCOL if "--autopilot" in args else Beacon.PROTOCOL
	if port<1 or port>65535 or service.listen(port,protocol,Beacon.CAPACITY,"","127.0.0.1")!=OK:
		printerr("Cannot start the signaling listener")
		get_tree().quit(1)
		return
	Engine.max_fps = 90
	print("Aegis Grid signaling ready on loopback port ",port)

func _process(_dt: float) -> void:
	service.poll(Time.get_ticks_msec())

func _exit_tree() -> void:
	service.stop()
