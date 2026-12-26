extends SceneTree
const Renderer := preload("res://src/render/ModuleRenderer.gd")
var view := SubViewport.new()
var canvas := Node2D.new()
var length := 0
var age := 0
const LIFE := Renderer.TrailArt.Exhaust.AFTERGLOW
func _initialize() -> void:
	call_deferred("sample")
func paint() -> void:
	var a := Vector2(96,96)
	Renderer.draw_rays(canvas,[{"kind":93,"a":a,"b":a+Vector2.RIGHT*length,"color":Color("f1bc7c"),"life":LIFE,"end":LIFE,"first":true,"weak":false,"layers":120,"radius":0,"contacts":[a+Vector2.RIGHT*length]}],age,null,null,false)
func sample() -> void:
	view.size = Vector2i(320,192)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(canvas)
	canvas.draw.connect(paint)
	var failed := false
	for sample_at: Array in [[0,5],[153,5],[153,23],[153,34],[153,LIFE]]:
		length = sample_at[0]
		age = sample_at[1]
		canvas.queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := view.get_texture().get_image()
		var pixels := 0
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x,y).a>0.25: pixels += 1
		print("93 length=",length," age=",age," pixels=",pixels)
		if age==LIFE: failed = failed or pixels>0
		elif pixels<(10 if age==34 else 100): failed = true
	quit(int(failed))
