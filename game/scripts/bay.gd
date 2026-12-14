extends Node3D

# All dimensions in metres. Navigation coordinates are eye positions above the grips.
const STOPS = [
	Vector3(0,-1.35,3.0), Vector3(-2.8,1.15,-10.5), Vector3(0,-0.1,-66.5),
	Vector3(-3.1,1,-77), Vector3(-3,-0.65,-91), Vector3(-2.9,0.8,-105),
	Vector3(7.6,-1.95,-74), Vector3(7.6,-2.3,-83), Vector3(7.6,2.35,-90.5),
	Vector3(7.6,2.35,-99.5), Vector3(7.6,-1.55,-107.5), Vector3(7.6,-1.55,-114.5),
	Vector3(1,-0.1,-121), Vector3(-3.4,2.5,-172.5), Vector3(0,0,-181.5),
	Vector3(-2.8,1.15,-22.5), Vector3(6,2.45,-27),Vector3(6,2.45,-38),
	Vector3(3.68,-1.15,-41.5),Vector3(-3,1.6,-54),
	Vector3(-3.26,1.28,-134.5),Vector3(-3.42,1.12,-146.75),
	Vector3(3.35,-1.0,-154),Vector3(3.1,-1.15,-166)
]
const NAMES = ["00","01","02","A1","A2","A3","B1","B2","B3","B4","B5","B6","03","04","05","P1","P2","P3","P4","P5","C1","C2","C3","C4"]
const SOCKET = Vector3(0,0,-185.5)
const LOAD = Vector3(0.12,-1.82,0.15)
const RACKS = [Vector3(-3,1,-81.8),Vector3(-3,-0.95,-95.8),Vector3(-3,0.55,-109.4)]
const RAIL = preload("res://models/rail.glb")
const DOCK = preload("res://models/dock.glb")
const PALETTE = {
	"black":"0a151f", "carbon":"202c36", "steel":"42515c", "blue":"61717e",
	"paint":"95a3ae", "ivory":"bbc3c7", "white":"f5f5df", "red":"ac3926",
	"orange":"f66b21", "yellow":"ffb331","teal":"118c94", "aqua":"35d8c7",
	"lamp":"e0f8ff", "ice":"4df4ea", "amber":"ff912d", "alarm":"ff3930"
}
var mats = {}
var batches = {}
var barriers = []
var gates = []
var movers = []
var dock
var clamps = []
var rail_nodes = []
var font: SystemFont
var tiny_font: SystemFont
var finishes = preload("res://scripts/finishes.gd").new()
var _mesh : ArrayMesh
var treated = {}
var carriage_mats = {}
var _static: Node3D
var _bucket: Node3D
var stars: MultiMeshInstance3D
var rotors = preload("res://scripts/rotors.gd").new()

func build():
	_mesh = finishes.shell_mesh()
	_static = Node3D.new()
	_static.name = "Hold"
	add_child(_static)
	_bucket = _static
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Bahnschrift","Arial","Microsoft YaHei"])
	font.font_weight = 850
	tiny_font = SystemFont.new()
	tiny_font.font_names = PackedStringArray(["Microsoft YaHei","Segoe UI"])
	tiny_font.font_weight = 700
	for key in PALETTE:
		var m = StandardMaterial3D.new()
		m.albedo_color = Color(PALETTE[key])
		m.roughness = 0.59
		if key in ["steel","carbon","blue"]:
			m.metallic = 0.48
			m.roughness = 0.39
		if key in ["lamp","ice","amber","alarm"]:
			m.emission_enabled = true
			m.emission = Color(PALETTE[key])
			m.emission_energy_multiplier = 6.6 if key == "lamp" else 3.2
		mats[key] = m
		treated[key] = m if m.emission_enabled else finishes.finish(m.albedo_color,m.metallic+0.1,m.roughness-0.09,true,key in ["paint","steel"])
		if not m.emission_enabled:
			var on_guide = treated[key].duplicate()
			on_guide.set_shader_parameter("retracting",true)
			carriage_mats[key] = on_guide
	lighting()
	shell()
	load_bay()
	bulkhead(0,Vector3(-2.8,1.15,-15.7),4.25,3.9,"01")
	bulkhead(1,Vector3(1,-0.1,-125.6),4.55,4.1,"03")
	preload("res://scripts/transfer.gd").new().install(self)
	rotors.install(self)
	sorting()
	receiver()
	for i in STOPS.size():
		station(i)
	preload("res://scripts/utilities.gd").new().install(self)
	flush()
	finishes.imported(self)
	dust()
	sync(0.0,0.0,0.0)

func lighting():
	var w = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("071a2c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("95b5d0")
	env.ambient_light_energy = 0.33
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.glow_enabled = true
	env.glow_intensity = 0.77
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.25
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.5
	env.ssao_detail = 1.25
	env.ssao_power = 1.62
	env.ssao_light_affect = 0.74
	env.ssao_ao_channel_affect = 0.5
	env.ssil_enabled = true
	env.ssil_radius = 3.0
	env.ssil_intensity = 1.15
	env.volumetric_fog_enabled = true
	env.volumetric_fog_length = 44
	env.volumetric_fog_density = 0.009
	env.volumetric_fog_albedo = Color("b6c8d0")
	env.volumetric_fog_ambient_inject = 0.16
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_anisotropy = 0.38
	env.volumetric_fog_temporal_reprojection_amount = 0.79
	env.fog_enabled = true
	env.fog_light_color = Color("6494b5")
	env.fog_density = 0.0018
	env.fog_light_energy = 0.54
	env.fog_sky_affect = 0.0
	w.environment = env
	add_child(w)
	var sun = DirectionalLight3D.new()
	sun.light_color = Color("ffebcd")
	sun.light_energy = 3.35
	sun.light_volumetric_fog_energy = 2.0
	sun.rotation_degrees = Vector3(-22,-59,0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.021
	sun.shadow_normal_bias = 0.65
	sun.light_angular_distance = 0.82
	add_child(sun)
	for i in range(17):
		light(Vector3(3,4.6,2-i*12),Color("d3eaff"),2.4,13)
		light(Vector3(-7,-3.9,-3-i*12),Color("5faedc"),1.35,10)
	light(Vector3(2.5,-0.15,3.4),Color("fff2e1"),1.4,7)
	spot(Vector3(-2.75,3.6,1.45),LOAD,Color("fff4dc"),8.6,10,31)
	spot(Vector3(3.2,2.7,-1.25),LOAD,Color("90d6ff"),6.9,8,32)
	spot(Vector3(2.05,3,-180.8),SOCKET,Color("d9f3ff"),3.2,10,35)
	for j in range(8):
		var probe = ReflectionProbe.new()
		probe.position = Vector3(-0.4,0,-4-j*25)
		probe.size = Vector3(22,14.6,30.0)
		probe.box_projection = true
		probe.interior = true
		probe.enable_shadows = true
		probe.intensity = 0.68
		probe.max_distance = 44
		probe.blend_distance = 2.0
		add_child(probe)
	light(Vector3(-3,1.9,-183.2),Color("ffecd9"),1.6,6)

func spot(p:Vector3,at:Vector3,tint:Color,strength:float,radius:float,angle:float):
	var source = SpotLight3D.new()
	add_child(source)
	source.position = p
	source.look_at(at)
	source.light_color = tint
	source.light_energy = strength
	source.spot_range = radius
	source.spot_attenuation = 0.85
	source.spot_angle = angle
	source.spot_angle_attenuation = 0.75
	source.shadow_enabled = true
	source.light_size = 0.22
	source.light_specular = 0.38
	source.shadow_bias = 0.02
	source.shadow_normal_bias = 0.36
	source.distance_fade_enabled = true
	source.distance_fade_begin = 16
	source.distance_fade_length = 6
	source.distance_fade_shadow = 16
	source.light_volumetric_fog_energy = 0.53

func light(p:Vector3, tint:Color, strength:float, radius:float):
	var lamp = OmniLight3D.new()
	lamp.position = p
	lamp.light_color = tint
	lamp.light_energy = strength
	lamp.omni_range = radius
	lamp.omni_attenuation = 0.86
	lamp.light_specular = 0.52
	lamp.light_volumetric_fog_energy = 0.3
	add_child(lamp)

# Instance the many repeated architectural parts in one draw list per finish and moving unit.
func part(p:Vector3,s:Vector3,k:String,rot:=Vector3.ZERO):
	if not batches.has(_bucket):
		batches[_bucket] = {}
	if not batches[_bucket].has(k):
		batches[_bucket][k] = []
	batches[_bucket][k].append(Transform3D(Basis.from_euler(rot).scaled_local(s),p))

func flush():
	for host in batches:
		for k in batches[host]:
			var poses = batches[host][k]
			var mm = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _mesh
			mm.instance_count = poses.size()
			for j in poses.size():
				mm.set_instance_transform(j,poses[j])
			var strip = MultiMeshInstance3D.new()
			strip.multimesh = mm
			strip.material_override = carriage_mats.get(k,treated[k]) if host.is_in_group("carriage") else treated[k]
			host.add_child(strip)
	batches.clear()

func decal(s:String,p:Vector3,h:float,k:String,rot:=Vector3.ZERO,cn:=false):
	var l = Label3D.new()
	l.text = s
	l.font = tiny_font if cn else font
	l.font_size = 96
	l.pixel_size = h / 96.0
	l.outline_size = 0
	l.modulate = Color(PALETTE[k])
	l.position = p
	l.rotation = rot
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bucket.add_child(l)
	return l

func solid(p:Vector3,s:Vector3,k:String,risk:=false):
	part(p,s,k)
	return collider(p,s,risk)

func collider(p:Vector3,s:Vector3,risk:=false):
	var item = {"bounds":AABB(p-s*0.5,s),"v":Vector3.ZERO,"risk":risk}
	barriers.append(item)
	return item

func shell():
	# An open truss around pressure glass, with a sealed physics envelope.
	for d in [-1,1]:
		collider(Vector3(d*11.32,0,-90),Vector3(1.1,20,204))
		collider(Vector3(0,d*7.15,-90),Vector3(26,1.1,204))
	collider(Vector3(0,0,-188.5),Vector3(28,20,1.5))
	solid(Vector3(0,0,7.6),Vector3(24,15,1.2),"steel")
	part(Vector3(0,0,6.9),Vector3(10,9,0.4),"carbon")
	decal("07",Vector3(0,0,6.6),5.0,"paint",Vector3(0,PI,0))
	var flat = Vector3(-PI*0.5,0,0)
	var right = Vector3(0,-PI*0.5,0)
	for i in range(25):
		var z = 4.0 - i*8.0
		part(Vector3(0,-7.15,z),Vector3(22,0.42,8),"carbon")
		# Pressure hull and inset utility cabinets
		part(Vector3(11.18,0,z),Vector3(0.42,14,8),"carbon")
		for d in [-1,1]:
			part(Vector3(-11,d*5.85,z),Vector3(0.44,2.5,8),"steel")
			part(Vector3(-10.74,d*4.65,z),Vector3(0.5,0.27,8),"ivory")
			part(Vector3(-10.65,d*4.36,z),Vector3(0.26,0.12,8),"black")
			part(Vector3(d*7.55,7,z),Vector3(7.7,0.56,8),"steel")
			part(Vector3(d*4.1,6.57,z),Vector3(0.54,0.56,8),"black")
			part(Vector3(d*4.1,6.25,z),Vector3(0.17,0.11,6.45),"lamp")
			part(Vector3(d*6.85,6.54,z),Vector3(4.05,0.52,7.35),"paint")
			part(Vector3(d*7.85,6.21,z),Vector3(0.66,0.2,6.1),"carbon")
			part(Vector3(d*9.87,5.68,z),Vector3(2.82,0.62,7.92),"blue",Vector3(0,0,-d*0.7854))
			part(Vector3(d*9.6,-5.75,z),Vector3(3.36,0.64,7.91),"steel",Vector3(0,0,d*0.7854))
			part(Vector3(d*8.75,-6.08,z),Vector3(0.38,0.34,8),"orange")
			part(Vector3(d*8.38,-6.42,z),Vector3(0.32,0.32,8),"black")
			part(Vector3(d*6,-6.85,z),Vector3(3.9,0.32,7.52),"blue")
			part(Vector3(d*6,-6.66,z),Vector3(3.55,0.15,7.1),"steel")
			for j in range(4):
				part(Vector3(d*7.37,-6.57,z-2.55+j*1.65),Vector3(0.42,0.035,1.26),"black")
				part(Vector3(d*6.95,-6.57,z-2.55+j*1.65),Vector3(0.08,0.05,1.2),"blue")
			part(Vector3(d*3.67,-6.69,z),Vector3(0.35,0.4,7.95),"black")
			part(Vector3(d*3.67,-6.47,z),Vector3(0.13,0.05,6.95),"ice")
			part(Vector3(d*3.14,-6.73,z),Vector3(0.12,0.06,7.9),"yellow")
			for j in range(2):
				part(Vector3(d*1.5,-6.86,z-1.99+j*4.0),Vector3(2.94,0.26,3.9),"paint")
				part(Vector3(d*1.4,-6.7,z-3.43+j*4.0),Vector3(1.5,0.075,0.08),"steel")
		# Starboard service lockers
		for row in [-1,0,1]:
			var y = row * 3.1
			part(Vector3(10.86,y,z),Vector3(0.38,3,7.33),"blue")
			part(Vector3(10.62,y,z),Vector3(0.21,2.83,7.04),"paint" if row else "ivory")
			part(Vector3(10.49,y+0.93,z),Vector3(0.12,0.1,6.38),"steel")
			part(Vector3(10.47,y-0.08,z-2.5),Vector3(0.15,1.55,0.7),"carbon")
			for j in range(5):
				part(Vector3(10.36,y-0.63+j*0.28,z-2.5),Vector3(0.08,0.13,0.52),"steel")
			part(Vector3(10.44,y-1.05,z+1.95),Vector3(0.12,0.1,1.68),"orange")
		part(Vector3(10.36,3.9,z),Vector3(0.17,0.25,6.6),"black")
		part(Vector3(10.25,3.9,z),Vector3(0.06,0.1,6.0),"lamp")
		decal("C  /  %02d" % (i+1),Vector3(10.48,-0.13,z+0.47),1.48,"carbon",right)
		decal("▲",Vector3(0,-6.7,z+0.6),1.45,"steel",flat,true)
		# Structural hoops, window seals and transverse beams
		var b = z-4.0
		part(Vector3(0,6.53,b),Vector3(19,0.76,0.6),"carbon")
		part(Vector3(0,6.11,b),Vector3(18.5,0.11,0.28),"blue")
		for d in [-1,1]:
			part(Vector3(d*10.62,0,b),Vector3(0.75,10.5,0.74),"black")
			part(Vector3(d*10.16,0,b),Vector3(0.3,9.15,0.46),"blue")
			for h in [-1,1]:
				part(Vector3(d*9.41,h*5.57,b),Vector3(3.24,0.9,0.76),"carbon",Vector3(0,0,-h*d*PI*0.25))
				part(Vector3(d*9.15,h*5.29,b+0.4),Vector3(2.15,0.16,0.13),"lamp",Vector3(0,0,-h*d*PI*0.25))
				part(Vector3(d*10.06,h*3.6,b),Vector3(0.52,1.01,0.75),"orange")
				part(Vector3(d*9.92,h*2.42,b),Vector3(0.19,1.02,0.32),"lamp")
		part(Vector3(-10.84,0,z),Vector3(0.12,9,0.12),"carbon")
		part(Vector3(0,6.97,z),Vector3(8,0.15,0.11),"carbon")

func load_bay():
	var p = LOAD - Vector3(0,0.59,0)
	solid(p,Vector3(2.48,0.23,1.64),"carbon")
	part(p+Vector3(0,0.07,0),Vector3(2.31,0.11,1.5),"steel")
	part(p+Vector3(0,-0.18,0),Vector3(2.15,0.25,1.39),"orange")
	part(p+Vector3(0,-0.35,0),Vector3(1.8,0.19,1.1),"black")
	solid(p+Vector3(0,-2.22,0),Vector3(1.22,3.96,0.86),"steel")
	for d in [-1,1]:
		part(p+Vector3(d*1.09,0.15,0),Vector3(0.22,0.24,1.5),"yellow")
		part(p+Vector3(d*1.09,0.152,0.72),Vector3(0.224,0.25,0.132),"carbon")
		part(p+Vector3(d*1.09,0.142,0.79),Vector3(0.129,0.068,0.013),"steel")
		part(p+Vector3(d*1.09,0.273,0),Vector3(0.058,0.012,1.1),"carbon")
		for k in range(8):
			part(p+Vector3(1.208*d,0.132,0.478-0.134*k),Vector3(0.025,0.084,0.075),"black")
		for k in [-1,1]:
			part(p+Vector3(0.781*d,0.132,k*0.645),Vector3(0.069,0.025,0.076),"black")
			part(p+Vector3(0.781*d,0.147,k*0.645),Vector3(0.039,0.014,0.039),"paint")
		part(p+Vector3(d*0.87,0.135,0),Vector3(0.058,0.03,1.31),"lamp")
		part(p+Vector3(d*0.92,-0.03,0.83),Vector3(0.46,0.055,0.045),"ice")
		part(p+Vector3(d*0.53,-2.2,0.44),Vector3(0.07,3.5,0.07),"orange")
	decal("P I C K   U P    /    0 1",p+Vector3(0,-0.009,0.83),0.103,"white")
	# Flanking banks of tie-downs make the departure apron read as a loading area.
	for d in [-1,1]:
		for j in range(3):
			var c = Vector3(d*(7.95-j*0.55),-4.86,-3.9-j*3.37)
			collider(c,Vector3(3.15,3.72,3.13))
			var locker = preload("res://models/locker.glb").instantiate()
			_static.add_child(locker)
			locker.position = c


func bulkhead(id:int, p:Vector3, w:float, h:float, num:String):
	var sheet = []
	for d in [-1,1]:
		var side = 11.0-w-d*p.x
		var vert = 7.0-h-d*p.y
		var a = Vector3(p.x+d*(w+side/2),0,p.z)
		solid(a,Vector3(side,14.0,1.0),"carbon")
		solid(p+Vector3(0,d*(h+vert/2),0),Vector3(w*2,vert,1.0),"steel")
		part(a+Vector3(0,0,0.48),Vector3(side-0.28,13.3,0.36),"blue")
		part(a+Vector3(0,0,0.71),Vector3(side-0.67,8.15,0.13),"ivory")
		part(a+Vector3(0,-3.41,0.8),Vector3(side-0.67,1.36,0.08),"orange")
		for j in [-1,1]:
			for k in range(4):
				part(a+Vector3(0,j*(4.63+k*0.4),0.73),Vector3(side-1.1,0.18,0.12),"carbon")
		if side>5.1:
			decal(num,a+Vector3(0,0.93,0.81),4.2,"carbon")
			decal("TRANSIT  //  07",a+Vector3(0,-1.58,0.81),0.53,"steel")
			for j in range(6):
				part(a+Vector3(j*0.43-1.1,-3.41,0.86),Vector3(0.18,1.3,0.05),"carbon",Vector3(0,0,0.4))
		else:
			decal("≫" if d < 0 else "≪",a+Vector3(0,0.75,0.83),1.9,"carbon",Vector3.ZERO,true)
		part(p+Vector3(0,d*h,0),Vector3(2*w+0.52,0.36,1.54),"black")
		part(p+Vector3(0,d*h,0.83),Vector3(2*w-0.35,0.082,0.08),"ice")
		part(p+Vector3(d*w,0,0),Vector3(0.42,h*2,1.72),"black")
		part(p+Vector3(d*w,0,0.9),Vector3(0.095,h*1.62,0.1),"ice")
		for s in [-1,1]:
			var rim = a+Vector3(s*(side/2-0.46),0,0.84)
			part(rim,Vector3(0.13,8.25,0.084),"steel")
			for j in range(9):
				part(rim+Vector3(0,j*0.94-3.76,0.057),Vector3(0.084,0.084,0.05),"black")
			for j in [0,1]:
				var latch = a+Vector3(s*(side/2-0.9),2.82-j*4.93,0.86)
				part(latch,Vector3(0.5,0.82,0.17),"blue")
				part(latch+Vector3(0,0,0.085),Vector3(0.36,0.64,0.066),"black")
				for k in range(5):
					part(latch+Vector3(0,0.205-0.1*k,0.135),Vector3(0.3,0.04,0.055),"steel",Vector3(0.47,0,0))
			part(a+Vector3(0,s*6.22,0.81),Vector3(side-0.91,0.14,0.14),"black")
			part(a+Vector3(0,s*6.22,0.9),Vector3(side*0.56,0.08,0.055),"lamp")
		var leaf = Node3D.new()
		leaf.name = "TransitGate_%d_%d" % [id,d]
		add_child(leaf)
		_bucket = leaf
		var size = Vector3(2*w,h,0.4)
		var col = solid(Vector3.ZERO,size,"steel")
		part(Vector3(0,d*0.19,0.24),Vector3(2*w-0.38,h-0.69,0.1),"blue")
		part(Vector3(0,-d*(h*0.5-0.14),0.23),Vector3(w*2,0.23,0.1),"black")
		part(Vector3(0,-d*(h*0.5-0.13),0.3),Vector3(w*1.75,0.075,0.06),"amber")
		for s in [-1,1]:
			part(Vector3(s*(w-0.64),0.12*d,0.3),Vector3(0.46,h-0.98,0.09),"carbon")
			for j in range(3):
				part(Vector3(s*(w-0.64),(-0.37+0.43*j)*d,0.37),Vector3(0.46,0.17,0.07),"yellow",Vector3(0,0,-d*s*0.52))
		part(Vector3(0,d*0.19,0.314),Vector3(5.01,1.14,0.079),"carbon")
		part(Vector3(0,d*0.19,0.361),Vector3(4.8,0.928,0.039),"black")
		decal(("G A T E     /     "+num) if d>0 else "TRANSIT   •   STANDBY",Vector3(0,d*0.19,0.39),0.44 if d>0 else 0.31,"ice" if d>0 else "paint")
		for s in [-1,1]:
			part(Vector3(2.89*s,d*0.19,0.35),Vector3(0.41,1.41,0.1),"steel")
			for k in range(4):
				part(Vector3(2.89*s,d*0.19+0.4-k*0.28,0.423),Vector3(0.21,0.14,0.07),"orange" if k>0 else "amber")
			for k in [-1,1]:
				part(Vector3(1.4*s,d*0.19+k*0.995,0.34),Vector3(2.58,0.22,0.12),"carbon")
				part(Vector3(1.4*s,d*0.19+k*0.995,0.42),Vector3(2.37,0.066,0.05),"paint")
				part(Vector3(2.68*s,d*0.19+k*1.11,0.37),Vector3(0.705,0.15,0.13),"steel",Vector3(0,0,-k*s*0.63))
				part(Vector3(s*2.3,d*0.19+k*0.39,0.389),Vector3(0.083,0.083,0.02),"paint")
		sheet.append([leaf,col,p,h*d,size])
		_bucket = _static
	gates.append(sheet)

func sorting():
	# The solid spine keeps the fast chute separated from the alternating wall route.
	solid(Vector3(3.6,0,-92.6),Vector3(0.8,14,39.2),"steel")
	part(Vector3(3.6,0,-72.94),Vector3(1.09,13.6,0.25),"carbon")
	for x in [3.22,4.02]:
		part(Vector3(x,0,-72.78),Vector3(0.13,13.2,0.12),"lamp")
	for side in [-1,1]:
		for j in range(6):
			var z = -76-j*6.5
			part(Vector3(3.6+side*0.49,0,z),Vector3(0.19,12.8,6),"blue")
			for d in [-1,1]:
				part(Vector3(3.6+side*0.62,d*4.22,z),Vector3(0.1,0.16,6.3),"amber" if side<0 else "ice")
			decal("› › ›" if side>0 else "‹ ‹ ‹",Vector3(3.6+side*0.63,0,z),2.2,"paint",Vector3(0,PI*0.5*side,0))
		var c = Vector3(-3.65 if side<0 else 7.42,5.09,-73.15)
		var sx = 10.7 if side<0 else 6.45
		solid(c,Vector3(sx,2.36,0.75),"carbon")
		part(c+Vector3(0,1.01,0.4),Vector3(sx-0.22,0.085,0.05),"amber" if side<0 else "ice")
		decal("A    /    直 穿" if side<0 else "B    /    绕 行",c+Vector3(0,0.25,0.42),0.96,"yellow" if side<0 else "ice",Vector3.ZERO,true)
		decal("MOVING  RACKS" if side<0 else "WALL  RAILS",c+Vector3(0,-0.68,0.42),0.38,"ivory")
	for i in range(3):
		var p = RACKS[i]
		# The frames moving together keep the opening constant while shifting it laterally.
		for d in [-1,1]:
			var h = 7.0-d*p.y-2.96
			var mid = Vector3(-3.88,p.y+d*(2.96+h*0.5),p.z)
			solid(mid,Vector3(14.02,h,2.05),"steel",true)
			part(mid+Vector3(0,0,1.04),Vector3(13.65,h-0.44,0.08),"blue")
			part(mid+Vector3(0,-d*(h*0.5-0.13),1.1),Vector3(13.78,0.105,0.1),"yellow")
			decal("R A C K    /    0 %d" % (i+1),mid+Vector3(0,0,1.12),0.51,"carbon")
			var rack = Node3D.new()
			add_child(rack)
			rack.add_to_group("carriage")
			_bucket = rack
			var size = Vector3(8.45 if d==-1 else 6.7,5.9,2.0)
			var action = solid(Vector3.ZERO,size,"carbon",true)
			for j in range(3):
				var q = Vector3(0,j*1.86-1.86,0)
				part(q,Vector3(size.x-0.2,1.76,2.07),"steel")
				for k in range(3):
					var a = q+Vector3((k-1)*(size.x-0.7)/3,0,0)
					part(a,Vector3((size.x-0.91)/3,1.52,2.18),"orange" if (j+k+i)%3==0 else "paint")
					for s in [-1,1]:
						part(a+Vector3(s*size.x*0.085,0,0),Vector3(0.09,1.56,2.23),"black")
					part(a+Vector3(0,0.35,1.1),Vector3(0.38,0.21,0.08),"carbon")
					part(a+Vector3(-0.05,0.35,1.147),Vector3(0.17,0.12,0.014),"ivory")
					for row in range(3):
						part(a+Vector3(0,-0.2-row*0.15,1.095),Vector3(size.x*0.12,0.065,0.058),"blue")
					for sign_x in [-1,1]:
						part(a+Vector3(sign_x*size.x*0.085,-0.21,1.135),Vector3(0.184,0.23,0.07),"steel")
						part(a+Vector3(sign_x*size.x*0.085,-0.21,1.171),Vector3(0.095,0.145,0.02),"black")
			var end = -d*size.x*0.5
			part(Vector3(end,0,0),Vector3(0.21,5.94,2.32),"black")
			part(Vector3(end,0,1.18),Vector3(0.125,5.79,0.12),"amber")
			for j in range(10):
				part(Vector3(end-d*0.3,-2.47+j*0.55,1.15),Vector3(0.47,0.22,0.1),"yellow",Vector3(0,0,-d*0.48))
			movers.append([rack,action,p+Vector3(d*(2.03+size.x/2),0,0),size,i])
			_bucket = _static
		# Alternate high/low barriers on the protected side.
		var sign_y = -1 if i==1 else 1
		var stop = Vector3(7.5,sign_y*3.65,[-79.5,-94.8,-111.5][i])
		solid(stop,Vector3(7.0,6.82,1.02),"carbon")
		part(stop+Vector3(0,0,0.54),Vector3(6.45,6.26,0.12),"teal")
		part(stop+Vector3(0,-sign_y*3.12,0.62),Vector3(6.4,0.14,0.11),"ice")
		decal("▼" if sign_y>0 else "▲",stop+Vector3(0,-sign_y*1.29,0.63),2.02,"white",Vector3.ZERO,true)
		decal("B    /    0%d" % (i+1),stop+Vector3(0,sign_y*0.97,0.64),0.72,"ice")

func receiver():
	# Final offset baffle changes the approach height and shields the berth.
	for d in [-1,1]:
		part(Vector3(0,d*6.15,-176.2),Vector3(21,0.41,1.5),"steel")
		part(Vector3(0,d*5.91,-175.41),Vector3(18.0,0.11,0.1),"lamp")
	solid(Vector3(5.13,0,-175.35),Vector3(11.44,13.8,1.32),"blue")
	solid(Vector3(-5.8,-3.66,-175.35),Vector3(10.44,6.54,1.32),"steel")
	part(Vector3(5.24,0,-174.56),Vector3(10.68,12.6,0.28),"ivory")
	decal("05",Vector3(4.94,0.94,-174.39),4.7,"carbon")
	decal("RECEIVING",Vector3(4.99,-1.76,-174.39),0.85,"teal")
	part(Vector3(-0.64,2.9,-174.62),Vector3(0.11,6.7,0.12),"ice")
	part(Vector3(-5.6,-0.35,-174.62),Vector3(10,0.11,0.12),"ice")
	dock = DOCK.instantiate()
	dock.position = SOCKET
	add_child(dock)
	clamps = [dock.find_child("Clamp_L",true,false),dock.find_child("Clamp_R",true,false)]
	solid(SOCKET+Vector3(0,0,-1.12),Vector3(4.75,13.9,0.5),"steel")
	collider(SOCKET,Vector3(3.36,2.7,1.0))
	part(SOCKET+Vector3(0,0,-0.83),Vector3(4.34,7.6,0.14),"carbon")
	decal("05    /    签 收",SOCKET+Vector3(0,2.3,-0.7),0.53,"ice",Vector3.ZERO,true)
	decal("D O C K I N G   B A Y",SOCKET+Vector3(0,-2.18,-0.7),0.23,"white")
	for d in [-1,1]:
		part(SOCKET+Vector3(2.12*d,0,-0.66),Vector3(0.11,12.1,0.09),"ice")
		part(SOCKET+Vector3(6.35*d,0,-1.51),Vector3(0.45,14,0.45),"carbon")
		for j in range(9):
			part(SOCKET+Vector3(1.88*d,j*0.36-1.44,-0.66),Vector3(0.18,0.045,0.065),"yellow")

func station(i):
	var p = STOPS[i] + Vector3(0,-1.09,0)
	var grip = RAIL.instantiate()
	grip.position = p
	add_child(grip)
	rail_nodes.append(grip)
	var back = p-Vector3(0,0,0.395)
	part(back,Vector3(2.26,0.51,0.22),"carbon")
	part(back+Vector3(0,-0.43,0),Vector3(1.59,0.36,0.2),"steel")
	part(back+Vector3(0,-0.71,0),Vector3(0.72,0.24,0.19),"black")
	for d in [-1,1]:
		part(back+Vector3(d*1.06,0,0.14),Vector3(0.095,0.47,0.09),"amber" if i in [3,4,5] else "ice")
	decal(NAMES[i],back+Vector3(0,-0.41,0.115),0.29,"white")
	if i>=6 and i<12:
		part(back+Vector3(1.85,0,-0.04),Vector3(3.02,0.22,0.19),"steel")
		part(back+Vector3(2.12,0,0.07),Vector3(1.8,0.076,0.04),"ice")
	elif i!=14:
		var h = back.y + 6.57
		part(back+Vector3(0,-h*0.5,0),Vector3(0.25,h,0.16),"steel")
		part(back+Vector3(0,-h*0.5,0.09),Vector3(0.07,h,0.02),"teal")
		part(back+Vector3(0,-h+0.2,0),Vector3(1.04,0.4,0.81),"carbon")

func dust():
	var mesh = BoxMesh.new()
	mesh.size = Vector3.ONE * 0.012
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = 3100
	var rng = RandomNumberGenerator.new()
	rng.seed = 354
	for i in mm.instance_count:
		var at = Vector3(rng.randf_range(-10,10),rng.randf_range(-6,6),rng.randf_range(-188,7))
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,at))
	stars = MultiMeshInstance3D.new()
	stars.multimesh = mm
	stars.material_override = mats["lamp"]
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stars)

func rack_x(j:int,t:float) -> float:
	return RACKS[j].x+1.88*sin(t*[0.76,0.92,1.03][j]+2.35*j)

func sync(t:float,g1:float,g2:float):
	rotors.animate(t)
	for i in gates.size():
		for obj in gates[i]:
			var at = obj[2]+Vector3(0,obj[3]*(0.5+(g1 if i==0 else g2)*1.06),0)
			obj[0].position = at
			obj[1].bounds = AABB(at-obj[4]*0.5,obj[4])
	for obj in movers:
		var freq = [0.76,0.92,1.03][obj[4]]
		var phase = t*freq+obj[4]*2.35
		var side = signf(obj[2].x+3.0)
		var inner = rack_x(obj[4],t)+side*2.03
		var outer = -11.1 if side<0 else 3.54
		var sz = Vector3(absf(outer-inner),obj[3].y+0.39,obj[3].z)
		var at = Vector3((outer+inner)*0.5,obj[2].y+0.19*sin(phase*1.6),obj[2].z)
		obj[0].position = Vector3(inner+side*obj[3].x*0.5,at.y,at.z)
		obj[1].bounds = AABB(at-sz*0.5,sz)
		obj[1].v = Vector3(1.88*freq*cos(phase),0.304*freq*cos(phase*1.6),0)
	stars.position = Vector3(sin(t*0.09),cos(t*0.13),sin(t*0.11))

func set_clamps(f:float):
	for i in 2:
		clamps[i].position.x = (-1.0 if i==0 else 1.0)*(1.075-0.32*f)
