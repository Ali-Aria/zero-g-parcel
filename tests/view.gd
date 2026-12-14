extends SceneTree

var g
var out = ProjectSettings.globalize_path("res://../tests/")
func _initialize():
	start.call_deferred()
func start():
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await create_timer(1.8).timeout
	await shot("title")
	key(KEY_ENTER)
	await create_timer(0.65).timeout
	await shot("begin")
	key(KEY_F)
	await create_timer(0.65).timeout
	await shot("grabbed")
	key(KEY_H)
	await create_timer(0.3).timeout
	await shot("help")
	quit()

func key(code):
	for pressed in [true,false]:
		var event = InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)

func shot(key_name):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+key_name+".png")

