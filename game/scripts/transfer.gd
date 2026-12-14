extends RefCounted

const WALL_Z := -32.0
const CATCH := Vector3(3.68, -1.51, -44.5)

func install(bay):
	# Seven non-overlapping solids. The two apertures retain full clearance
	# through the entire thickness, including their face trim.
	for rect in [
		Rect2(-11.0, -7.0, 9.7, 14.0), Rect2(1.3, -7.0, 2.6, 14.0),
		Rect2(8.1, -7.0, 2.9, 14.0),
		Rect2(-1.3, -7.0, 2.6, 5.7), Rect2(-1.3, 1.3, 2.6, 5.7),
		Rect2(3.9, -7.0, 4.2, 7.35), Rect2(3.9, 4.55, 4.2, 2.45)
	]:
		var center: Vector2 = rect.get_center()
		bay.solid(Vector3(center.x, center.y, WALL_Z), Vector3(rect.size.x, rect.size.y, 1.2), "carbon")

	for face: int in [-1, 1]:
		_panels(bay, face)
		_port(bay, Vector3(0, 0, WALL_Z), 1.30, face, true)
		_port(bay, Vector3(6, 2.45, WALL_Z), 2.10, face, false)
		_signs(bay, face)
	_catcher(bay)
	bay.light(Vector3(-1.7, 1.6, -29.7), Color("ffbc7b"), 1.65, 5.4)
	bay.light(Vector3(6.9, 2.65, -31.8), Color("74f7ef"), 1.05, 4.1)
	bay.light(CATCH + Vector3(0.22, 1.45, 1.4), Color("ffdfa8"), 1.88, 4.15)

func _panels(bay, f: int):
	# The left-hand machine bank and the low return duct share a continuous
	# orange datum. All cladding is outside the openings.
	var base := Vector3(0, 0, WALL_Z + f * 0.60)
	for panel in [
		Rect2(-10.31, -6.33, 7.90, 12.66), Rect2(-2.32, 3.32, 4.64, 3.01),
		Rect2(-2.32, -6.33, 4.64, 3.62), Rect2(2.40, -6.33, 1.00, 12.66),
		Rect2(3.49, -6.33, 5.02, 6.06), Rect2(8.60, -6.33, 1.67, 12.66)
	]:
		var c: Vector2 = panel.get_center()
		bay.part(base + Vector3(c.x, c.y, f * 0.035), Vector3(panel.size.x, panel.size.y, 0.09), "steel")
	for j in range(4):
		var x: float = [-6.36, 0.0, 6.0, 9.41][j]
		var span: float = [7.45, 4.31, 4.63, 1.32][j]
		var at := base + Vector3(x, -4.2, f * 0.102)
		bay.part(at, Vector3(span, 2.55, 0.112), "blue")
		bay.part(at + Vector3(0, 0.88, f * 0.065), Vector3(span, 0.47, 0.045), "orange")
		bay.part(at + Vector3(0, -0.36, f * 0.061), Vector3(span - 0.25, 1.53, 0.054), "black")
		for k in range(5):
			bay.part(at + Vector3(0, 0.18 - 0.266 * k, f * 0.125),
					Vector3(span - 0.43, 0.122, 0.093), "steel", Vector3(f * 0.43, 0, 0))
		for d: int in [-1, 1]:
			bay.part(at + Vector3(d * span * 0.27, -0.37, f * 0.17), Vector3(0.125, 1.68, 0.10), "carbon")
		bay.part(at + Vector3(0, -1.68, f * 0.005), Vector3(span - 0.16, 0.10, 0.13), "black")

	for j in range(3):
		var at := base + Vector3(-8.81 + 2.42 * j, 4.42, f * 0.092)
		bay.part(at, Vector3(2.32, 2.6, 0.13), "blue")
		bay.part(at + Vector3(0, 0.07, f * 0.072), Vector3(2.17, 2.32, 0.075), "paint")
		bay.part(at + Vector3(0, -0.64, f * 0.124), Vector3(1.88, 0.54, 0.072), "carbon")
		for k in range(6):
			bay.part(at + Vector3(-0.676 + k * 0.272, -0.64, f * 0.165),
					Vector3(0.14, 0.436, 0.05), "steel", Vector3(0, 0, -0.24))
		bay.part(at + Vector3(-0.61, 0.96, f * 0.119), Vector3(0.60, 0.14, 0.052), "orange")
	for d: int in [-1, 1]:
		var girder := base + Vector3(6 + d * 3.30, 2.05, f * 0.132)
		bay.part(girder, Vector3(0.45, 8.18, 0.13), "black")
		for k in range(6):
			var pad := girder + Vector3(0, 3.375 - k * 1.35, f * 0.076)
			bay.part(pad, Vector3(0.39, 1.14, 0.10), "blue")
			bay.part(pad + Vector3(0, 0.36, f * 0.059), Vector3(0.11, 0.11, 0.035), "carbon")
	bay.part(base + Vector3(0, 4.59, f * 0.11), Vector3(4.28, 1.89, 0.11), "black")
	for k in range(6):
		bay.part(base + Vector3(0, 5.24 - k * 0.26, f * 0.18), Vector3(3.94, 0.145, 0.095), "blue")
	bay.part(base + Vector3(-4.22, 5.99, f * 0.104), Vector3(11.54, 0.16, 0.13), "black")
	bay.part(base + Vector3(-4.22, 5.99, f * 0.184), Vector3(11.19, 0.062, 0.05), "lamp")

func _port(bay, center: Vector3, radius: float, f: int, freight: bool):
	var enamel := "orange" if freight else "teal"
	var lit := "amber" if freight else "ice"
	for side in range(4):
		var rot := Vector3(0, 0, side * PI * 0.5)
		var along := Vector3.RIGHT.rotated(Vector3.BACK, rot.z)
		var up := Vector3.UP.rotated(Vector3.BACK, rot.z)
		var p := center + up * radius
		# Set the darker inner return flush with the cutout. Two lit face
		# rings and their corner fixtures deliberately stand proud of it.
		bay.part(p + up * 0.21 + Vector3.BACK * (0.657 * f), Vector3(radius * 2 + 0.84, 0.42, 0.166), "black", rot)
		bay.part(p + up * 0.27 + Vector3.BACK * (0.75 * f), Vector3(radius * 2 + 0.72, 0.21, 0.124), enamel, rot)
		bay.part(p + up * 0.082 + Vector3.BACK * (0.764 * f), Vector3(radius * 2 - 0.07, 0.09, 0.098), lit, rot)
		for d: int in [-1, 1]:
			var bracket := p + up * 0.271 + along * d * (radius - 0.31) + Vector3.BACK * (f * 0.83)
			bay.part(bracket, Vector3(0.27, 0.29, 0.134), "steel", rot)
			bay.part(bracket + Vector3.BACK * (f * 0.072), Vector3(0.116, 0.124, 0.046), "paint", rot)
		var corner := p + up * 0.24 + along * (radius + 0.24) + Vector3.BACK * (f * 0.83)
		bay.part(corner, Vector3(0.40, 0.40, 0.144), "black", rot)
		bay.part(corner + Vector3.BACK * (f * 0.078), Vector3(0.247, 0.247, 0.066), enamel, rot)
		for k in range(3):
			bay.part(p + up * 0.26 + along * (k - 1) * 0.19 + Vector3.BACK * (0.823 * f),
					Vector3(0.091, 0.148, 0.036), "black", rot + Vector3(0, 0, 0.38))

func _signs(bay, f: int):
	var rot := Vector3(0, 0 if f > 0 else PI, 0)
	var sign_base := Vector3(0, 0, WALL_Z + 0.6 * f)
	# A single large information panel, then concise signs directly over
	# each route. The outbound instruction is only printed on the launch face.
	var board := sign_base + Vector3(-6.30, 0.07, 0.139 * f)
	bay.part(board, Vector3(7.04, 5.30, 0.14), "carbon")
	bay.part(board + Vector3(0, 0, f * 0.077), Vector3(6.81, 5.12, 0.075), "ivory")
	bay.part(board + Vector3(0, -1.85, f * 0.122), Vector3(6.81, 1.42, 0.043), "orange")
	bay.decal("人 货 分 流", board + Vector3(0, 1.25, f * 0.14), 1.05, "carbon", rot, true)
	bay.decal("C A R G O   /   R E L A Y", board + Vector3(0, -0.23, f * 0.14), 0.48, "steel", rot)
	for j in range(7):
		bay.part(board + Vector3(0.455 * (j - 3), -1.85, f * 0.157), Vector3(0.225, 1.29, 0.032), "black", Vector3(0, 0, -0.39))
	for x: int in [-1, 1]:
		for y: int in [-1, 1]:
			bay.part(board + Vector3(x * 3.18, y * 2.31, f * 0.155), Vector3(0.104, 0.104, 0.063), "steel")

	var cargo := sign_base + Vector3(0, 2.49, f * 0.102)
	bay.part(cargo, Vector3(4.44, 1.36, 0.24), "black")
	bay.part(cargo + Vector3(0, 0, f * 0.13), Vector3(4.23, 1.15, 0.061), "orange")
	bay.decal("货 箱 传 递 窗", cargo + Vector3(0, 0.03, f * 0.18), 0.55, "black", rot, true)
	var strip := sign_base + Vector3(0, -2.26, f * 0.101)
	bay.part(strip, Vector3(3.58, 0.81, 0.21), "black")
	bay.decal("F   /   投 送 货 箱" if f > 0 else "C A R G O   I N", strip + Vector3(0, 0.02, f * 0.125), 0.38, "yellow", rot, f > 0)
	var crew := sign_base + Vector3(6, 5.59, f * 0.118)
	bay.part(crew, Vector3(4.86, 1.065, 0.266), "black")
	bay.decal("人 员 通 道", crew + Vector3(0, 0.02, f * 0.155), 0.63, "ice", rot, true)
	var low := sign_base + Vector3(6, -1.55, f * 0.126)
	bay.part(low, Vector3(4.62, 1.87, 0.132), "teal")
	bay.decal("空 手 通 行", low + Vector3(0, 0.29, f * 0.085), 0.59, "white", rot, true)
	bay.decal("C R E W   O N L Y", low + Vector3(0, -0.50, f * 0.085), 0.27, "white", rot)

func _catcher(bay):
	# Cantilever from the right. No upper lip or left-side column: the courier
	# departs diagonally left over the low shelf, carrying the same package.
	var p := CATCH
	bay.solid(p + Vector3(0.43, -0.01, -0.866), Vector3(2.34, 1.78, 0.434), "carbon")
	bay.solid(p + Vector3(0.04, -0.618, -0.103), Vector3(1.77, 0.27, 1.44), "steel")
	bay.solid(p + Vector3(0.67, -2.993, -0.74), Vector3(0.81, 4.36, 0.62), "steel")
	bay.part(p + Vector3(0.67, -5.02, -0.74), Vector3(1.51, 0.42, 1.42), "black")
	bay.part(p + Vector3(0.67, -4.81, -0.74), Vector3(1.31, 0.21, 1.15), "blue")
	bay.part(p + Vector3(0.67, -2.78, -0.414), Vector3(0.59, 3.8, 0.10), "black")
	bay.part(p + Vector3(0.67, -2.81, -0.339), Vector3(0.108, 3.44, 0.054), "amber")
	for j in range(3):
		bay.part(p + Vector3(0.67, -1.42 - 1.33 * j, -0.725), Vector3(0.94, 0.18, 0.858), "blue")
	# Segmented resilient pads stop at the package's back and bottom faces.
	for d: int in [-1, 1]:
		bay.part(p + Vector3(d * 0.355, 0, -0.605), Vector3(0.645, 1.38, 0.132), "orange")
		for row in range(4):
			bay.part(p + Vector3(d * 0.35, 0.46 - row * 0.30, -0.49), Vector3(0.56, 0.251, 0.118), "black")
		bay.part(p + Vector3(d * 0.39, -0.484, 0), Vector3(0.49, 0.029, 0.893), "black")
		bay.part(p + Vector3(d * 0.66, -0.606, 0.632), Vector3(0.248, 0.16, 0.065), "orange")
		bay.part(p + Vector3(d * 0.66, -0.606, 0.67), Vector3(0.147, 0.065, 0.023), "amber")
	bay.part(p + Vector3(0.03, 0.78, -0.603), Vector3(1.42, 0.084, 0.11), "amber")
	bay.part(p + Vector3(0.01, -0.62, 0.624), Vector3(0.96, 0.191, 0.042), "black")
	bay.decal("M A G   /   0 1", p + Vector3(0.01, -0.612, 0.657), 0.101, "white")
	var control := p + Vector3(1.15, 0, -0.56)
	bay.part(control, Vector3(0.757, 1.62, 0.263), "blue")
	bay.part(control + Vector3(0, 0.168, 0.157), Vector3(0.62, 1.09, 0.093), "black")
	bay.decal("接\n货", control + Vector3(0, 0.178, 0.219), 0.331, "yellow", Vector3.ZERO, true)
	for j in range(5):
		bay.part(control + Vector3(-0.23 + 0.115 * j, -0.59, 0.143), Vector3(0.062, 0.148, 0.057), "amber" if j < 2 else "steel")
