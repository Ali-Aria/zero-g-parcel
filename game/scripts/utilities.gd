extends RefCounted

# Surface-mounted equipment. The glass between the overhead beams stays clear.
var _tubes := {}

func install(bay):
	for side: int in [-1, 1]:
		# Split the runs at the pressure doors and the route-specific baffles.
		# Distances measured towards the delivery end of the hold.
		var gaps := [Vector2(14.84, 16.2), Vector2(31.25,32.75),Vector2(72.77,73.53)]
		if side < 0:
			for rack in bay.RACKS:
				gaps.append(Vector2(-rack.z - 1.13, -rack.z + 1.03))
		else:
			gaps.append(Vector2(78.89, 80.01))
			gaps.append(Vector2(110.89, 112.01))
		gaps.append(Vector2(124.74, 126.1))
		gaps.append(Vector2(174.42, 176.96))
		for i in range(25):
			var from_m := maxf(-6.97, i * 8.0 - 7.53)
			var to_m := minf(187.72, i * 8.0 - 0.47)
			for gap in gaps:
				if gap.x >= to_m or gap.y <= from_m:
					continue
				_segment(bay, side, i, from_m, gap.x)
				from_m = gap.y
			_segment(bay, side, i, from_m, to_m)
	# Window mullions. Omit frames buried in gates or moving racks.
	for i in [0, 1, 3, 4, 6, 8, 9, 10, 11, 13, 14, 15, 17, 19, 20, 21, 23]:
		_mullion(bay, -8.0 * i, i)
	_batch_tubes(bay)

func _segment(bay, side: int, index: int, a: float, b: float):
	var run := b - a
	if run < 0.77:
		return
	var z := -(a + b) * 0.5
	var style := (index + side + 1) % 4
	var rail := Vector3(side * 5.68, 6.28, z)
	# Cable ladder with two transverses and an insulated loom.
	bay.part(rail + Vector3.DOWN * 0.012, Vector3(1.16, 0.032, run), "carbon")
	for d: int in [-1, 1]:
		bay.part(rail + Vector3(0.55 * d, -0.058, 0), Vector3(0.048, 0.13, run), "steel")
		bay.part(rail + Vector3(0, -0.082, d * (run * 0.5 - 0.10)),
				Vector3(1.29, 0.17, 0.194), "blue")
		bay.part(rail + Vector3(0.43 * side, -0.174, d * (run * 0.5 - 0.10)),
				Vector3(0.18, 0.025, 0.11), "ivory")
	var colours := ["steel", "paint", "blue", "orange" if side < 0 else "teal", "steel"]
	for j in range(5):
		var radius := 0.065 if j < 3 else 0.047
		var p := rail + Vector3(side * (j - 2) * 0.187, -0.092, 0)
		_pipe(p, Vector3.BACK, run - 0.30, radius, colours[j])
	for j in range(int(run / 1.55)):
		var at := rail + Vector3(0, -0.16, (j + 1) * run / (int(run / 1.55) + 1) - run * 0.5)
		bay.part(at, Vector3(1.16, 0.041, 0.097), "blue")

	# The chamfered wall carries a supply and a return line in strapped saddles.
	var angle := Vector3(0, 0, -side * PI * 0.25)
	var u := Vector3(side, -1, 0).normalized()
	var outward := Vector3(-side, -1, 0).normalized()
	var p0 := Vector3(9.87 * side, 5.68, z) + outward * 0.31
	bay.part(p0, Vector3(1.46, 0.046, run), "steel", angle)
	for d: int in [-1, 1]:
		var line := p0 + u * (d * 0.242) + outward * 0.093
		var r := 0.077 if d < 0 else 0.060
		_pipe(line, Vector3.BACK, run - 0.24, r, "ivory" if d < 0 else "paint")
		for end: int in [-1, 1]:
			var edge := line + Vector3.BACK * end * (run * 0.5 - 0.215)
			_pipe(edge, Vector3.BACK, 0.15, r + 0.018, "black")
			_pipe(edge - Vector3.BACK * end * 0.10, Vector3.BACK, 0.067, r + 0.011, "orange" if d < 0 else "blue")
		var cap := p0 + outward * 0.08 + Vector3.BACK * d * (run * 0.5 - 0.069)
		bay.part(cap, Vector3(1.19, 0.18, 0.14), "carbon", angle)
	if run > 2.8:
		var manifold := p0 + Vector3.BACK * (0.14 * run if style < 2 else -0.14 * run)
		bay.part(manifold + outward * 0.084, Vector3(1.37, 0.184, 0.65), "carbon", angle)
		bay.part(manifold + outward * 0.179, Vector3(0.85, 0.021, 0.47), "blue", angle)
		for d: int in [-1, 1]:
			_pipe(manifold + u * d * 0.535 + outward * 0.18, outward, 0.036, 0.072, "paint")

	if side < 0:
		for d: int in [-1, 1]:
			var sill := Vector3(-10.48, d * 4.65, z)
			_pipe(sill + Vector3.RIGHT * 0.058, Vector3.BACK, run - 0.18, 0.066, "steel")
			for joint: int in [-1, 1]:
				bay.part(sill + Vector3(0.074, 0, joint * (run * 0.5 - 0.10)), Vector3(0.178, 0.235, 0.20), "blue")
	if run < 2.2:
		return
	var vent := Vector3(side * 6.80, 6.28, z + run * (0.19 if style % 2 else -0.19))
	bay.part(vent + Vector3.DOWN * 0.025, Vector3(0.86, 0.077, 1.32), "steel")
	bay.part(vent + Vector3.DOWN * 0.063, Vector3(0.72, 0.046, 1.18), "black")
	if style == 0 or style == 3:
		for j in range(6):
			bay.part(vent + Vector3(0, -0.111, j * 0.178 - 0.445),
					Vector3(0.67, 0.061, 0.091), "blue", Vector3(0.47, 0, 0))
	else:
		# Twin recessed round access covers, with captive slotted fasteners.
		for d: int in [-1, 1]:
			var hub := vent + Vector3(0, -0.1, 0.285 * d)
			_pipe(hub, Vector3.UP, 0.083, 0.25, "blue")
			_pipe(hub + Vector3.DOWN * 0.048, Vector3.UP, 0.041, 0.185, "steel")
			bay.part(hub + Vector3.DOWN * 0.073, Vector3(0.24, 0.025, 0.046), "paint", Vector3(0, 0.56, 0))

func _mullion(bay, z: float, index: int):
	var p := Vector3(-10.01, 0, z)
	bay.part(p + Vector3(0.013, 0, 0), Vector3(0.043, 3.76, 0.37), "carbon")
	for d: int in [-1, 1]:
		_pipe(p + Vector3(0.093, 0, 0.088 * d), Vector3.UP, 3.48, 0.053, "paint" if d == 1 else "blue")
		bay.part(p + Vector3(0.077, d * 1.76, 0), Vector3(0.185, 0.22, 0.435), "steel")
		var hinge := Vector3(-9.8, d * 3.60, z)
		bay.part(hinge + Vector3.RIGHT * 0.033, Vector3(0.084, 0.61, 0.50), "carbon")
		_pipe(hinge + Vector3.RIGHT * 0.082, Vector3.RIGHT, 0.104, 0.187, "steel")
		_pipe(hinge + Vector3.RIGHT * 0.14, Vector3.RIGHT, 0.053, 0.106, "paint")
	var box := p + Vector3(0.078, 0.58 if index % 2 == 0 else -0.58, 0)
	bay.part(box, Vector3(0.16, 0.60, 0.42), "black")
	bay.part(box + Vector3.RIGHT * 0.090, Vector3(0.032, 0.49, 0.32), "blue")
	bay.part(box + Vector3(0.111, 0.113, 0), Vector3(0.017, 0.064, 0.19), "orange")

func _pipe(p: Vector3, axis: Vector3, length: float, radius: float, k: String):
	if not _tubes.has(k):
		_tubes[k] = []
	var basis := Basis(Quaternion(Vector3.UP, axis)).scaled_local(Vector3(radius, length, radius))
	_tubes[k].append(Transform3D(basis, p))

func _batch_tubes(bay):
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 12
	cylinder.rings = 0
	cylinder.height = 1.0
	cylinder.top_radius = 1.0
	cylinder.bottom_radius = 1.0
	for k in _tubes:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = cylinder
		batch.instance_count = _tubes[k].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i, _tubes[k][i])
		var node := MultiMeshInstance3D.new()
		node.name = "Conduits_" + k
		node.material_override = bay.mats[k]
		node.multimesh = batch
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bay.add_child(node)
	_tubes.clear()
