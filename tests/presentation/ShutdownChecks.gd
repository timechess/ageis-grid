extends "res://src/app/Game.gd"

# Run the actual root scene's desktop shutdown while both sound banks play.
# Propagate the engine's close notification without targeting any OS window.
var requests := 0
var issued_at := -1
var failed := 0
var checks := 0

func check_close(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(message)

func _ready() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("Desktop shutdown checks require a graphical display")
		get_tree().quit(1)
		return
	super._ready()
	if OS.get_cmdline_user_args().has("restored-window"):
		check_close(preferences.english and preferences.resolution==0 and incoming.duel==duel,"restore window before first duel sync")
		check_close(get_window().size.x<=960 and get_window().title.begins_with("Aegis Grid"),"apply saved window size and language at startup")
	await get_tree().create_timer(0.25).timeout
	check_close(get_tree().current_scene==self and not get_tree().auto_accept_quit,"root owns close request")
	check_close(audio.music.current>=0 and audio.music.active.playing,"title plays synchronized stems")
	preload("res://tests/fixtures/BuildFixture.gd").launch(self,3,4)
	await get_tree().create_timer(0.19).timeout
	audio.notify("phase")
	audio.cue("gun")
	audio.cue("invoke")
	audio.burn(1.0,0.9,1.0)
	check_close(audio.motors[1].playing and audio.voices[14].playing,"effects active before shutdown")
	issued_at = Time.get_ticks_msec()
	for i in 2:
		requests += 1
		get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	check_close(exiting and not is_processing() and not is_physics_processing(),"close freezes the simulation")
	check_close(audio.muted and audio.music.current<0,"shutdown cannot re-arm music")
	await get_tree().create_timer(1.0).timeout
	push_error("Desktop close timed out")
	get_tree().quit(1)

func _exit_tree() -> void:
	check_close(requests==2 and issued_at>=0 and Time.get_ticks_msec()-issued_at>=80,"waited for last mix after duplicate close")
	print("Shutdown checks: ",checks," failures: ",failed)
	super._exit_tree()
