extends Node3D

const Bay = preload("res://scripts/bay.gd")
const ORBIT = preload("res://scripts/orbit.gd")
const HUD = preload("res://scripts/hud.gd")
const CRATE = preload("res://models/crate.glb")
const POINTS = Bay.STOPS
const REACH = 3.5
const PALM = Vector3(0.70,-1.36,-1.83)
const TOL_XY = 0.072
const TOL_ANGLE = 4.0
enum Mode { TITLE, FLIGHT, TRIM, SEATING, SIGNED, BROKEN }
var mode = Mode.TITLE
var paused = false
var bay
var cam: Camera3D
var crate: Node3D
var ui
var sfx = {}
var muted = false
var elapsed = 0.0
var visual_time = 0.0
var pos = POINTS[0]
var vel = Vector3.ZERO
var yaw = 0.0
var pitch = 0.0
var anchored = 0
var saved = 0
var near_id = -1
var target = -1
var grab_cd = 0.0
var snap = Vector3.ZERO
var carrying = false
var taken = false
var loose_vel = Vector3.ZERO
var spin = Vector3.ZERO
var parcel_blend = 0.0
var hp = 3
var hits = 0
var rescues = 0
var launches = 0
var route = ""
var safe = false
const CHUTE = Vector3(0,0,-32)
const CATCH = Vector3(3.68,-1.51,-44.5)
enum Relay { PACKED, SAILING, CAUGHT, RETURNED }
var relay = Relay.PACKED
var passed_window = false
var rotor_passes = 0
var scanned = false
var gate1 = 0.0
var gate2 = 0.0
var message = ""
var message_t = 0.0
var danger = 0.0
var hit_cd = 0.0
var bump = 0.0
var grab_flash = 0.0
var offset = Vector2.ZERO
var roll = 0.0
var tuned = false
var inserting = false
var timer = 0.0
var locked = false
var from_pose = Transform3D.IDENTITY
var boot = 0.0

func _ready():
	get_window().size_changed.connect(scale_view)
	scale_view()
	bay = Bay.new()
	add_child(bay)
	bay.build()
	var orbit = ORBIT.new()
	add_child(orbit)
	orbit.build()
	cam = Camera3D.new()
	cam.near = 0.04
	cam.far = 1600
	cam.fov = 69
	add_child(cam)
	cam.current = true
	var lens = CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_distance = 3.92
	lens.dof_blur_far_transition = 10.0
	lens.dof_blur_amount = 0.09
	cam.attributes = lens
	crate = CRATE.instantiate()
	add_child(crate)
	bay.finishes.imported(crate)
	crate.position = Bay.LOAD
	ui = HUD.new()
	var layer = CanvasLayer.new()
	add_child(layer)
	layer.add_child(ui)
	ui.game = self
	for sound in ["ambient","grab","launch","drop","pick","lock","align","impact","mend","ping","win"]:
		var node = AudioStreamPlayer.new()
		var stream = load("res://audio/"+sound+".wav")
		if sound == "ambient":
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = roundi(stream.get_length()*stream.mix_rate)
		node.stream = stream
		node.volume_db = -4.5 if sound == "ambient" else -2.0
		add_child(node)
		sfx[sound] = node
	play("ambient")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	title_cam()

func scale_view():
	# Supersample the 3D scene at small window sizes, cap extra work on large screens.
	get_viewport().scaling_3d_scale = clampf(1792.0/maxi(1,get_window().size.x),1.0,1.20)

func play(sound):
	sfx[sound].play()

func tell(s:String, duration:=2.2):
	message = s
	message_t = duration

func reset():
	# Explicitly reset even transient mechanical and visual state on a replay.
	for sound in sfx:
		if sound != "ambient": sfx[sound].stop()
	mode = Mode.FLIGHT
	cam.attributes.dof_blur_far_enabled = false
	paused = false
	elapsed = 0.0
	visual_time = 0.0
	pos = POINTS[0]
	vel = Vector3.ZERO
	yaw = 0
	pitch = -0.145
	snap = Vector3.ZERO
	anchored = 0
	saved = 0
	near_id = -1
	target = -1
	grab_cd = 0
	carrying = false
	taken = false
	loose_vel = Vector3.ZERO
	spin = Vector3.ZERO
	parcel_blend = 0
	hp = 3
	hits = 0
	rescues = 0
	launches = 0
	route = ""
	safe = false
	relay = Relay.PACKED
	passed_window = false
	rotor_passes = 0
	scanned = false
	gate1 = 0
	gate2 = 0
	message = ""
	message_t = 0
	danger = 0
	hit_cd = 0
	bump = 0
	grab_flash = 0
	offset = Vector2.ZERO
	roll = 0
	tuned = false
	inserting = false
	timer = 0
	locked = false
	from_pose = Transform3D.IDENTITY
	bay.set_clamps(0)
	bay.sync(0,0,0)
	if crate.get_parent()!=self: crate.reparent(self,true)
	crate.transform = Transform3D(Basis.IDENTITY,Bay.LOAD)
	cam.fov = 69
	update_cam()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	play("ping")

func _input(event):
	if event is InputEventMouseMotion:
		if mode==Mode.FLIGHT and not paused :
			yaw = wrapf(yaw-event.relative.x*0.0023,-PI,PI)
			pitch = clampf(pitch-event.relative.y*0.0023,-1.39,1.39)
		return
	var click = event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed
	var key = 0
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.keycode
	if not click and not key: return
	if key==KEY_M:
		muted = not muted
		AudioServer.set_bus_mute(0,muted)
		return
	if key==KEY_F11:
		var fullscreen = DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if key==KEY_T:
		reset()
		return
	if paused:
		if key==KEY_ESCAPE or key==KEY_H or key==KEY_ENTER or click:
			paused = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if mode==Mode.TITLE else Input.MOUSE_MODE_CAPTURED
		return
	if key==KEY_ESCAPE or key==KEY_H:
		if mode not in [Mode.SIGNED,Mode.BROKEN]:
			paused = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if mode==Mode.TITLE:
		if click or key in [KEY_ENTER,KEY_SPACE,KEY_F]: reset()
		return
	if mode == Mode.SIGNED:
		if key==KEY_ENTER: reset()
		return
	if mode == Mode.BROKEN:
		if key==KEY_R: recall()
		return
	if mode==Mode.SEATING: return
	if key==KEY_R:
		recall()
		return
	if mode==Mode.TRIM:
		if key==KEY_F or click:
			if aligned():
				mode = Mode.SEATING
				timer = 0
				from_pose = crate.transform
				inserting = true
				message_t = 0
			else:
				tell("偏差过大，先对齐三个刻度",1.6)
		return
	if key==KEY_F:
		cargo_action()
	elif key==KEY_E or click:
		grab()
	elif key==KEY_SPACE:
		launch(Input.is_key_pressed(KEY_SHIFT) or event.shift_pressed)
	elif key==KEY_B:
		if not carrying or anchored<0:
			tell("在扶手上抓稳货箱后，才能补充缓冲")
		elif hp==3: tell("缓冲层完好")
		else:
			hp = 3
			danger = 0
			play("mend")
			tell("缓冲层已更换")
			check_station()

func on_course() -> bool:
	return (-look_basis().z).dot((CHUTE-pos).normalized())>0.9955

func separate():
	if not on_course():
		tell("对准橙色小窗的菱形，再按 F 推箱",1.8)
		return
	var dir = (CHUTE-pos).normalized()
	var impulse = dir.lerp(-look_basis().z,0.24).normalized()
	crate.transform = Transform3D(Basis.IDENTITY,pos+dir*1.38)
	loose_vel = impulse*4.25
	spin = Vector3(0,0,0.067)
	relay = Relay.SAILING
	passed_window = false
	carrying = false
	play("drop")
	tell("货箱正在滑行  ·  从右侧青色通道接应",2.6)

func cargo_action():
	if carrying and anchored==15 and relay==Relay.PACKED:
		separate()
		return
	if relay in [Relay.SAILING,Relay.CAUGHT]:
		if relay==Relay.CAUGHT and pos.distance_to(crate.position)<3.9 and visible_path(pos,crate.position):
			relay = Relay.RETURNED
			saved = 18
			play("mend")
			print("TRANSFER  time=%.2f  handoff verified" % elapsed)
		else:
			tell("走右侧青色通道，到 P4 接货")
			return
	if carrying:
		var dir = -cam.global_basis.z
		carrying = false
		var release = cam.to_global(Vector3(0.25,-0.25,-1.6))
		if visible_path(pos,release): crate.position = release
		loose_vel = vel+dir*1.18+Vector3.UP*0.2
		spin = Vector3(0.19,-0.32,0.21)
		play("drop")
		tell("货箱已释放  ·  靠近按 F 抓回，或用 R 召回")
	elif pos.distance_to(crate.position)<3.9 and visible_path(pos,crate.position):
		taken = true
		carrying = true
		parcel_blend = 0.0
		loose_vel = Vector3.ZERO
		spin = Vector3.ZERO
		play("pick")
		message_t = 0
		check_station()
	else:
		tell("靠近货箱至 3.9 m 内，或按 R 救回")

func recall():
	rescues += 1
	if mode==Mode.BROKEN:
		hp = 3
		play("mend")
	else:
		play("grab")
	var waiting = relay==Relay.CAUGHT and saved in [16,17,18]
	if not waiting and relay in [Relay.SAILING,Relay.CAUGHT]:
		relay = Relay.PACKED
		passed_window = false
		saved = 15
	mode = Mode.FLIGHT
	anchored = saved
	vel = Vector3.ZERO
	pos = POINTS[saved]
	snap = Vector3.ZERO
	grab_cd = 0.0
	loose_vel = Vector3.ZERO
	spin = Vector3.ZERO
	carrying = taken and not waiting
	bump = 0
	danger = 0
	grab_flash = 0.4
	tell("已返回上个扶手  ·  "+Bay.NAMES[saved])
	if saved==15 and relay==Relay.PACKED: aim_toward(CHUTE)
	elif saved==18 and waiting: aim_toward(CATCH)
	else: aim_toward(POINTS[next_ids()[0]] if saved!=14 else Bay.SOCKET)
	if not taken: pitch = -0.145
	update_cam()
	if carrying:
		crate.transform = palm_pose()
		parcel_blend = 1
	check_station()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func aim_toward(p:Vector3):
	var dir = (p-pos).normalized()
	pitch = asin(dir.y)
	yaw = atan2(-dir.x,-dir.z)

func grab():
	if anchored>=0:
		tell("已抓稳  ·  瞄准下个扶手，按空格借力",1.45)
		return
	near_id = find_near()
	if near_id<0:
		tell("靠近青色扶手  ·  3.5 m 内可抓握",1.1)
		return
	anchored = near_id
	if carrying or (relay==Relay.CAUGHT and anchored in [16,17,18]): saved = anchored
	snap = cam.position-POINTS[anchored]
	pos = POINTS[anchored]
	vel = Vector3.ZERO
	grab_flash = 0.46
	message_t = 0
	play("grab")
	check_station()

func check_station():
	if not carrying: return
	if anchored>=0: saved = anchored
	if anchored==1 and not safe:
		safe = true
		tell("制动完成  ·  训练门已放行")
		play("ping")
	if anchored==15 and relay==Relay.PACKED:
		tell("把箱子送过小窗  ·  人从右侧走")
	if anchored==12 and not scanned and relay==Relay.RETURNED:
		if hp<3:
			tell("检查未通过  ·  按 B 更换缓冲层")
			return
		scanned = true
		tell("货箱检查通过  ·  到 C1 观察旋转闸")
		play("ping")
	if anchored==14 and scanned and rotor_passes==2:
		if hp<3:
			tell("签收前请按 B 更换缓冲层")
			return
		mode = Mode.TRIM
		offset = Vector2(0.54,-0.36)
		roll = -32.0
		timer = 0
		tuned = false
		from_pose = crate.transform
		message_t = 0
		play("ping")

func launch(fast:bool):
	if not taken:
		tell("先按 F 取出易碎货箱")
		return
	if anchored<0:
		tell("抓住青色扶手后才能借力",1.3)
		return
	if anchored==15 and relay==Relay.PACKED:
		tell("先瞄准橙色传递窗，按 F 推箱")
		return
	if anchored==18 and relay==Relay.CAUGHT:
		tell("按 F 从接收架取回货箱")
		return
	if anchored in [12,14] and carrying and hp<3:
		tell("请先按 B 修复货箱")
		return
	target = aim_target()
	var dir = -look_basis().z
	if target>=0:
		dir = (POINTS[target]-pos).normalized()
	vel = dir*(6.5 if fast else 2.75)
	launches += 1
	anchored = -1
	near_id = -1
	grab_cd = 0.58
	bump = 0.22
	message_t = 0
	play("launch")

func next_ids():
	if not safe: return [1]
	if relay==Relay.PACKED: return [15]
	if relay in [Relay.SAILING,Relay.CAUGHT]:
		if pos.z> -25.8 and anchored!=16: return [16]
		if pos.z> -36.6 and anchored!=17: return [17]
		return [18]
	if scanned:
		if rotor_passes==0:
			if pos.z> -132.2 and anchored!=20: return [20]
			return [21]
		if rotor_passes==1:
			if pos.z> -145.4 and pos.x<0 and anchored!=21: return [21]
			if pos.z> -152.9 and anchored!=22: return [22]
			return [23]
		if pos.z> -164.5 and anchored!=23: return [23]
		if pos.z> -170.6 and anchored!=13: return [13]
		return [14]
	if pos.z> -52.0 and anchored!=19: return [19]
	if pos.z> -62.5 and saved!=2: return [2]
	if pos.z> -72.4 and saved not in [3,6]: return [3,6]
	if pos.z> -114.0:
		if pos.x>=3.59:
			for i in range(6,12):
				if i!=saved and POINTS[i].z<pos.z-0.45: return [i]
		else:
			for i in range(3,6):
				if i!=saved and POINTS[i].z<pos.z-0.45: return [i]
	return [12]

func aim_target():
	var best = -1
	var score = 0.968
	for i in next_ids():
		var dif = POINTS[i]-pos
		if dif.length()>21.5 or dif.length()<0.3: continue
		var dot = (-look_basis().z).dot(dif.normalized())
		if dot>score:
			score = dot
			best = i
	return best

func visible_path(a:Vector3,b:Vector3):
	for ob in bay.barriers:
		if ob.bounds.intersects_segment(a,b)!=null:
			return false
	return true

func find_near():
	var best = -1
	if grab_cd>0: return best
	var dist = REACH
	for i in POINTS.size():
		if i==saved and grab_cd>-0.65: continue
		if relay==Relay.PACKED and POINTS[i].z< -32: continue
		if relay in [Relay.SAILING,Relay.CAUGHT] and i not in [15,16,17,18]: continue
		var d = POINTS[i].distance_to(pos)
		if d<dist and visible_path(pos,POINTS[i]):
			best = i
			dist = d
	return best

func look_basis():
	return Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)

func title_cam():
	cam.position = Vector3(-1.20,-1.19,2.55)+Vector3(sin(boot*0.33)*0.07,cos(boot*0.5)*0.045,0)
	cam.look_at(Vector3(-0.98,-1.68,-0.6))
	cam.fov = 63.5

func update_cam():
	cam.position = pos+snap
	cam.rotation = Vector3(pitch,yaw,0.0)
	if danger>0:
		cam.position += Vector3(sin(danger*91),cos(danger*60),0)*danger*0.032

func palm_pose():
	var local = PALM+Vector3(sin(visual_time*1.5)*0.016,0.02*cos(visual_time*2.2)-bump*0.23,0.07*vel.length()/6.5)
	var face = Basis.from_euler(Vector3(0.24,-0.18,-0.056))
	return Transform3D(cam.basis*face,cam.to_global(local))

func impact(speed:float,hazard:bool,parcel:bool):
	if not parcel or hit_cd>0 or hp==0: return
	if speed < (2.32 if hazard else 3.55): return
	hit_cd = 0.95
	hits += 1
	hp = maxi(0,hp-(2 if speed>5.15 else 1))
	play("impact")
	danger = 0.92
	tell("撞击 %.1f m/s   ·   缓冲受损，请抓住扶手按 B" % speed,3.1)
	if hp==0:
		mode = Mode.BROKEN
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# Deterministic contact solver. A moving rack transfers its normal velocity.
# A fixed 90 Hz step keeps the maximum displacement well below the thinnest barrier.
func move_body(p:Vector3,v:Vector3,dt:float,r:float,parcel:bool,person:=false):
	var old = p
	p += v*dt
	# The small parcel aperture is screened against people. The walkway
	# releases when the crate is in transit.
	if person and old.z>=-32 and p.z< -31.4+r and (p.x<3.9 or relay==Relay.PACKED):
		if p.z> -32:
			p.z = -31.39+r
			if v.z<0:
				tell("先在 P1 投递，人员走右侧青色通道",1.6)
				v.z *= -0.34
	if person and relay in [Relay.SAILING,Relay.CAUGHT] and p.z< -43.6:
		p.z = -43.59
		v.z = absf(v.z)*0.27
	var rotor = bay.rotors.contact(p,r)
	if rotor>=0:
		var plane = bay.rotors.Z[rotor]
		var side = signf(old.z-plane)
		p.z = plane+side*(0.53+r)
		impact(maxf(2.55,absf(v.z)),true,parcel)
		v.z = side*maxf(1.6,absf(v.z)*0.37)
		if person and hp>0: tell("旋转闸碰撞  ·  R 回扶手，B 换缓冲层",2.3)
	for ob in bay.barriers:
		var bounds:AABB = ob.bounds.grow(r)
		if not bounds.has_point(p): continue
		var rel = p-bounds.get_center()
		var depth = bounds.size*0.5-rel.abs()
		var axis = depth.min_axis_index()
		var normal = Vector3.ZERO
		normal[axis] = 1 if rel[axis]>=0 else -1
		p += normal*(depth[axis]+0.002)
		var inward = -(v-ob.v).dot(normal)
		if inward>0:
			impact(inward,ob.risk,parcel)
			v += normal*inward*1.34
	return [p,v]

func steer():
	return Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_W))-float(Input.is_key_pressed(KEY_S))).limit_length()

func fly(dt):
	grab_cd -= dt
	snap = snap.lerp(Vector3.ZERO,1-exp(-11.5*dt))
	target = aim_target() if anchored>=0 else -1
	if anchored<0:
		var input = steer()
		var thrust = look_basis()*Vector3(input.x,0,-input.y)
		if thrust.dot(vel)<2.18:
			vel += thrust*dt*1.54
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_key_pressed(KEY_CTRL):
			vel = vel.move_toward(Vector3.ZERO,dt*4.1)
		vel *= exp(-0.011*dt)
		var motion = move_body(pos,vel,dt,0.71 if carrying else 0.42,carrying,true)
		pos = motion[0]
		vel = motion[1]
		if carrying and scanned:
			for k in 2:
				if pos.z<bay.rotors.Z[k]-1.22 and rotor_passes==k:
					rotor_passes += 1
					play("ping")
					print("ROTARY  ",rotor_passes,"  t=%.3f" % elapsed)
		if pos.z < -73.2 and pos.z>-111.0:
			route = "B" if pos.x>3.6 else "A"
		var fresh = find_near()
		if fresh>=0 and fresh!=near_id and fresh!=saved: play("ping")
		near_id = fresh
	else:
		near_id = -1
	update_cam()
	if carrying:
		parcel_blend = minf(parcel_blend+dt*3.5,1)
		var palm = palm_pose()
		# Draw the box closer when looking into a wall, never through the wall.
		var ray:Vector3 = palm.origin-cam.position
		var frac = 1.0
		for ob in bay.barriers:
			var meet = ob.bounds.grow(0.47).intersects_segment(cam.position,palm.origin)
			if meet!=null: frac = minf(frac,cam.position.distance_to(meet)/ray.length())
		palm.origin = cam.position+ray*maxf(0.24,frac)
		crate.transform = crate.transform.interpolate_with(palm,parcel_blend)
	elif taken and relay!=Relay.CAUGHT:
		var slide = move_body(crate.position,loose_vel,dt,0.53,true)
		crate.position = slide[0]
		loose_vel = slide[1]*exp(-dt*0.022)
		if spin.length_squared()>0: crate.rotate_object_local(spin.normalized(),spin.length()*dt)
		if relay==Relay.SAILING:
			if absf(crate.position.z-CHUTE.z)<0.1 and Vector2(crate.position.x,crate.position.y).length()<0.87:
				passed_window = true
			if passed_window and crate.position.distance_to(CATCH)<1.0:
				relay = Relay.CAUGHT
				loose_vel = Vector3.ZERO
				crate.transform = Transform3D(Basis.IDENTITY,CATCH)
				if anchored in [16,17,18]: saved = anchored
				play("ping")
				tell("接收架已缓冲  ·  前往 P4 取回",1.9)
			elif loose_vel.z>0:
				relay = Relay.PACKED
				saved = 15
				tell("已偏离传递窗  ·  按 R 重试")
	cam.fov = lerpf(cam.fov,69+minf(vel.length()*0.91,6.3),1-exp(-dt*6))

func aligned():
	return absf(offset.x)<=TOL_XY and absf(offset.y)<=TOL_XY and absf(roll)<=TOL_ANGLE and timer>=0.5

func trim(dt):
	timer += dt
	snap = snap.lerp(Vector3.ZERO,1-exp(-10*dt))
	yaw = lerpf(yaw,0,1-exp(-10*dt))
	pitch = lerpf(pitch,0,1-exp(-10*dt))
	cam.fov = lerpf(cam.fov,58,1-exp(-dt*7))
	update_cam()
	offset += steer()*dt*0.55
	offset = offset.clamp(Vector2(-1,-0.81),Vector2(1,0.81))
	roll = clampf(roll+dt*44*(float(Input.is_key_pressed(KEY_Q))-float(Input.is_key_pressed(KEY_E))),-90,90)
	var show = Transform3D(Basis(Vector3.BACK,deg_to_rad(roll)),Bay.SOCKET+Vector3(offset.x,offset.y,1.30))
	crate.transform = from_pose.interpolate_with(show,smoothstep(0,0.48,timer))
	if aligned() and not tuned: play("align")
	tuned = aligned()

func seat(dt):
	timer += dt
	var finish = Transform3D(Basis.IDENTITY,Bay.SOCKET)
	if inserting: crate.transform = from_pose.interpolate_with(finish,smoothstep(0,0.62,timer))
	if inserting and timer>=0.62:
		var relative = bay.dock.global_transform.affine_inverse()*crate.global_transform
		if not (anchored==14 and carrying and hp==3 and scanned and relay==Relay.RETURNED and rotor_passes==2 and relative.origin.length()<0.002 and relative.basis.get_rotation_quaternion().get_angle()<0.01):
			mode = Mode.TRIM
			timer = 0
			inserting = false
			tell("未入槽，请重新对准")
			return
		# This transition physically constrains the package to the socket. Only then may
		# the clamp meshes move or the latch sound play. Receipt also requires closed jaws.
		crate.reparent(bay.dock,true)
		crate.transform = Transform3D.IDENTITY
		locked = true
		carrying = false
		inserting = false
		play("lock")
		print("LATCH  t=%.3f  offset=%.6f  roll=%.4f  integrity=%d" % [elapsed,relative.origin.length(),relative.basis.get_rotation_quaternion().get_angle(),hp])
	if locked:
		bay.set_clamps(smoothstep(0.62,0.86,timer))
		if timer>=1.21 and is_zero_approx(crate.position.length()) and crate.get_parent()==bay.dock and absf(bay.clamps[0].position.x+0.755)<0.001 and absf(bay.clamps[1].position.x-0.755)<0.001:
			mode = Mode.SIGNED
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			play("win")
			print("SIGNED  time=%.3f  path=%s  hits=%d  launches=%d  recoveries=%d" % [elapsed,route,hits,launches,rescues])

func _physics_process(dt):
	if paused: return
	if mode==Mode.TITLE:
		boot += dt
		title_cam()
		return
	if mode in [Mode.SIGNED,Mode.BROKEN]: return
	visual_time += dt
	elapsed += dt
	message_t = maxf(0,message_t-dt)
	danger = maxf(0,danger-dt)
	grab_flash = maxf(0,grab_flash-dt)
	bump = maxf(0,bump-dt)
	hit_cd = maxf(0,hit_cd-dt)
	if safe: gate1 = minf(1,gate1+dt*0.84)
	if scanned: gate2 = minf(1,gate2+dt*0.84)
	bay.sync(visual_time,smoothstep(0,1,gate1),smoothstep(0,1,gate2))
	match mode:
		Mode.FLIGHT: fly(dt)
		Mode.TRIM: trim(dt)
		Mode.SEATING: seat(dt)

# Show a forecast, without changing the trajectory or waiting on behalf of the player.
func clearance(speed:float) -> bool:
	if anchored in [20,22]:
		return bay.rotors.forecast(pos,POINTS[target],0 if anchored==20 else 1,speed)
	var j = anchored-3
	var vz = (POINTS[target]-pos).normalized()*speed
	for depth in [1.76,0.88,0.0,-0.88,-1.76]:
		var t = (Bay.RACKS[j].z+depth-pos.z)/vz.z
		var arrival = -log(1.0-0.011*t)/0.011
		var x = pos.x+vz.x*t
		if absf(bay.rack_x(j,visual_time+arrival)-x)>1.19: return false
	return true
