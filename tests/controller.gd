extends SceneTree

# A local keyboard and mouse relay for hands-on testing from a text terminal.
# Reads no level or player state. Only sends InputEvents, logs elapsed time and captures frames.
var folder = ProjectSettings.globalize_path("res://../tests/")
var last = ""
var start_time = 0
var step = 0
func _initialize(): begin.call_deferred()

func stroke(code:int,down:bool,boost=false):
	var e = InputEventKey.new()
	e.keycode = code
	e.pressed = down
	e.shift_pressed = boost
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func begin():
	var level = load("res://main.tscn").instantiate()
	root.add_child(level)
	await create_timer(1.3).timeout
	print("OPERATOR READY  TAA=",root.use_taa,"   Scale=",root.scaling_3d_scale)
	while true:
		await create_timer(0.06).timeout
		if not FileAccess.file_exists(folder+"input.txt"): continue
		var msg = FileAccess.get_file_as_string(folder+"input.txt").strip_edges()
		if msg==last or msg=="": continue
		last = msg
		if msg=="QUIT":
			quit()
			return
		if start_time==0: start_time = Time.get_ticks_msec()
		print("%.2f  " % ((Time.get_ticks_msec()-start_time)/1000.0),msg)
		for cmd in msg.split(" ",false):
			if cmd.is_valid_float(): await create_timer(float(cmd)).timeout
			elif cmd.contains(","):
				var e = InputEventMouseMotion.new()
				e.relative = Vector2(float(cmd.get_slice(",",0)),float(cmd.get_slice(",",1)))
				Input.parse_input_event(e)
				Input.flush_buffered_events()
			else:
				var bits = cmd.split("/")
				var code = OS.find_keycode_from_string(bits[0]) if cmd!="Boost" else KEY_SPACE
				stroke(code,true,cmd=="Boost")
				if bits.size()>1: await create_timer(float(bits[1])).timeout
				stroke(code,false)
		await create_timer(0.52).timeout
		await RenderingServer.frame_post_draw
		step += 1
		root.get_texture().get_image().save_png(folder+"control.png")
		print("IMAGE ",step,"  fps=",Engine.get_frames_per_second(),"  mix (dB)=",AudioServer.get_bus_peak_volume_left_db(0,0))
