extends SceneTree

# Integration driver: real scene, standard 1x physics, OS-equivalent input events.
# No writes to gameplay state. Run from the game's directory via --script ../tests/pilot.gd.
var g
var out = ProjectSettings.globalize_path("res://../tests/")
var mark = 0
var records = []
var headless = DisplayServer.get_name()=="headless"
var failed = false
var route_a = false
var shift_held = false

func _initialize():
	start.call_deferred()

func press(code,down):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = down
	if code==KEY_SHIFT: shift_held = down
	event.shift_pressed = shift_held
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(code):
	press(code,true)
	press(code,false)

func point(p):
	var dir = (p-g.pos).normalized()
	var ev = InputEventMouseMotion.new()
	ev.relative = Vector2(wrapf(g.yaw-atan2(-dir.x,-dir.z),-PI,PI),g.pitch-asin(dir.y))/0.0023
	var scale_f = root.get_screen_transform().get_scale()
	ev.relative *= scale_f
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func shot(label):
	if headless: return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+label+".png")

func expect(val,what):
	if not val:
		failed = true
		print("FAIL  ",what,"  ",g.pos, "  ",g.vel,"  ",g.mode)
		quit(1)
	else: print("PASS  ",what)

func travel(id,fast=false):
	point(g.POINTS[id])
	await create_timer(0.23).timeout
	if id in [21,23]:
		var t = g.elapsed
		await shot("rotor"+str(id))
		while not g.clearance(6.5 if fast else 2.75):
			if g.elapsed-t>6:
				expect(false,"no safe rotor forecast")
				return
			await physics_frame
		if fast: press(KEY_SHIFT,true)
	elif fast:
		# Wait for a moving opening that the launch can actually clear.
		var j = [4,5,12].find(id)
		var wave = [0.76,0.92,1.03][j]
		var goal = 0.69 if j==2 else 0.0
		while absf(sin((g.elapsed+0.74)*wave+2.35*j)-goal)>0.18: await physics_frame
		press(KEY_SHIFT,true)
	tap(KEY_SPACE)
	if fast: press(KEY_SHIFT,false)
	var start_at = g.elapsed
	var captured = false
	while g.pos.distance_to(g.POINTS[id])>1.6:
		await physics_frame
		if not captured and g.elapsed-start_at>0.9 and id in [1,4,8,12,14]:
			await shot(("A" if route_a else "B")+"_coast"+str(id))
			captured = true
		if g.elapsed-start_at>10 or g.mode==g.Mode.BROKEN:
			expect(false,"stalled going to "+str(id))
			return
	tap(KEY_E)
	expect(g.anchored==id,"gripped "+str(id)+" at %.2f / hp=%d" % [g.elapsed,g.hp])
	await create_timer(0.56).timeout
	if g.hp<3: tap(KEY_B)

func start():
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	route_a = "A" in OS.get_cmdline_user_args()
	await create_timer(1.35).timeout
	tap(KEY_ENTER)
	await physics_frame
	tap(KEY_F)
	await create_timer(0.6).timeout
	if not route_a:
		tap(KEY_F)
		var start_pos = g.crate.position
		# The parcel bounces off the pickup stand. Sample after 72 physics
		# ticks (0.8 s at 90 Hz) so the rebound clears 30 cm at any render rate.
		for tick in 72:
			await physics_frame
		expect(not g.carrying and start_pos.distance_to(g.crate.position)>0.3,"independent cargo drift")
		tap(KEY_F)
		expect(g.carrying,"close pickup")
		tap(KEY_F)
		await create_timer(0.6).timeout
		tap(KEY_R)
		expect(g.carrying and g.anchored==0 and g.rescues==1,"remote recovery")
		for i in range(2):
			point(Vector3(1,0,-16))
			await create_timer(0.33).timeout
			press(KEY_SHIFT,true)
			tap(KEY_SPACE)
			press(KEY_SHIFT,false)
			print('speed at release ',g.vel)
			await create_timer(3.1).timeout
			print("Impact ",g.hp," position ",g.pos)
			if i==0:
				expect(g.hp==1 and not g.safe,"speed damage, gate stays closed")
				await shot("damage")
				tap(KEY_R)
			else:
				expect(g.mode==g.Mode.BROKEN and g.hp==0 and not g.locked,"packaging failure")
				await shot("broken")
		tap(KEY_R)
		expect(g.hp==3 and g.anchored==0 and g.carrying,"repacked")
		tap(KEY_T)
		expect(not g.carrying and not g.taken and g.hits==0 and g.elapsed==0 and g.hp==3 and g.crate.position==g.Bay.LOAD,"restart cleared failure")
	else:
		tap(KEY_T)
	mark = Time.get_ticks_msec()
	tap(KEY_F)
	await create_timer(0.66).timeout
	await travel(1)
	await travel(15)
	await shot("relay")
	if not route_a:
		tap(KEY_F)
		expect(g.relay==g.Relay.PACKED and g.carrying,"off-target feeder refused")
		point(g.CHUTE)
		await create_timer(0.25).timeout
		tap(KEY_F)
		await create_timer(0.6).timeout
		tap(KEY_R)
		expect(g.relay==g.Relay.PACKED and g.carrying and g.anchored==15,"interrupted transfer recalled safely")
	point(g.CHUTE)
	await create_timer(0.27).timeout
	tap(KEY_F)
	expect(g.relay==g.Relay.SAILING and not g.carrying,"pushed through aperture")
	await create_timer(1.32).timeout
	await shot("released")
	await travel(16)
	await travel(17)
	await travel(18)
	expect(g.passed_window and g.relay==g.Relay.CAUGHT,"box crossed aperture and stopped in cradle")
	point(g.CATCH)
	await create_timer(0.4).timeout
	await shot("catch")
	tap(KEY_F)
	expect(g.carrying and g.relay==g.Relay.RETURNED,"collected same package")
	await travel(19)
	await travel(2)
	await shot("junction")
	var route = [3,4,5] if route_a else [6,7,8,9,10,11]
	for i in route:
		await travel(i, route_a and i>3)
	await travel(12,route_a)
	await travel(20)
	if not route_a:
		# Deliberately time one quick launch into a moving arm.
		point(g.POINTS[21])
		await create_timer(0.3).timeout
		while not g.bay.rotors.blocked(Vector2(-3.34,1.20),0,g.elapsed+0.96,0.03): await physics_frame
		press(KEY_SHIFT,true)
		tap(KEY_SPACE)
		press(KEY_SHIFT,false)
		await create_timer(1.48).timeout
		expect(g.hp<3 and g.rotor_passes==0,"arm collision costs integrity")
		tap(KEY_R)
		expect(g.hp<3 and g.anchored==20,"rotor checkpoint keeps damage")
		await shot("buffer")
		tap(KEY_B)
		expect(g.hp==3,"buffer replaced")
	await travel(21,false)
	await travel(22)
	await travel(23,true)
	expect(g.rotor_passes==2,"both rotary checks")
	await travel(13)
	await travel(14)
	expect(g.mode==g.Mode.TRIM and not g.locked,"arrival is not delivery")
	await shot("trim")
	tap(KEY_F)
	expect(not g.locked and not g.inserting and g.mode==g.Mode.TRIM,"misalignment rejects latch")
	await create_timer(0.8).timeout
	press(KEY_A,true)
	var t0 = g.elapsed
	while g.offset.x>0.017 and g.elapsed-t0<2.1: await physics_frame
	press(KEY_A,false)
	press(KEY_W,true)
	while g.offset.y< -0.017 and g.elapsed-t0<3.2: await physics_frame
	press(KEY_W,false)
	press(KEY_Q,true)
	while g.roll < -1.2 and g.elapsed-t0<4.35: await physics_frame
	press(KEY_Q,false)
	await create_timer(0.35).timeout
	await shot("aligned")
	expect(g.aligned(),"manual trim with W A Q")
	tap(KEY_F)
	await create_timer(0.32).timeout
	expect(g.inserting and not g.locked and absf(g.bay.clamps[0].position.x+1.075)<0.001 and not g.sfx["lock"].playing,"no clamp or sound before seating")
	await create_timer(0.6).timeout
	expect(g.locked and g.crate.get_parent()==g.bay.dock and absf(g.bay.clamps[0].position.x+0.755)<0.001,"parented to dock before clamp closes")
	await shot("closed")
	while g.mode!=g.Mode.SIGNED and g.timer<3.5: await physics_frame
	print("REALTIME %.3f sec  UI %.3f sec  route " % [(Time.get_ticks_msec()-mark)/1000.0,g.elapsed],g.route)
	expect(g.mode==g.Mode.SIGNED and g.locked,"mission success")
	await create_timer(0.75).timeout
	await shot("signed")
	tap(KEY_T)
	expect(not g.locked and g.crate.get_parent()==g and not g.safe and not g.scanned and g.relay==g.Relay.PACKED and g.rotor_passes==0 and g.gate1==0 and g.gate2==0 and g.route=="" and g.elapsed==0 and absf(g.bay.clamps[1].position.x-1.075)<0.001,"replay clears locks, gates, time and path")
	await create_timer(0.5).timeout
	g.queue_free()
	await process_frame
	# Fixed-FPS runs can finish before the audio thread releases its streams.
	if headless: OS.delay_msec(300)
	quit(1 if failed else 0)
