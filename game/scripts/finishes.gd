extends RefCounted

const SURFACE = preload("res://scripts/finish.gdshader")
const DATA = preload("res://models/alloy_fields.png")
var by_material = {}
var verts = PackedVector3Array()
var normals = PackedVector3Array()

func finish(tint:Color,metal:float,rough:float,panels:=false,plate:=false):
	var s = ShaderMaterial.new()
	s.shader = SURFACE
	s.set_shader_parameter("paint",tint)
	s.set_shader_parameter("metal",metal)
	s.set_shader_parameter("polish",rough)
	s.set_shader_parameter("panel",panels)
	s.set_shader_parameter("floor_plate",plate)
	s.set_shader_parameter("field",DATA)
	return s

func imported(node):
	if node is MeshInstance3D and node.mesh:
		for i in node.mesh.get_surface_count():
			var m = node.mesh.surface_get_material(i)
			if m is StandardMaterial3D and not m.emission_enabled:
				if not by_material.has(m):
					var heavy = "alloy" in m.resource_name or "slate" in m.resource_name
					by_material[m] = finish(m.albedo_color,m.metallic+0.11 if heavy else m.metallic,m.roughness+0.045)
				node.set_surface_override_material(i,by_material[m])
	for item in node.get_children(): imported(item)

# A closed chamfered unit solid. The vertex shader computes an absolute bevel
# for each individual part, including very long and thin pressure ribs.
func face(pts:Array):
	var normal = (pts[1]-pts[0]).cross(pts[2]-pts[0]).normalized()
	if normal.dot(pts[0])<0: normal = -normal
	else: pts.reverse()
	for k in range(2,pts.size()):
		for a in [0,k-1,k]:
			verts.append(pts[a])
			normals.append(normal)

func shell_mesh() -> ArrayMesh:
	for i in 3:
		var x = Vector3.ZERO
		var y = Vector3.ZERO
		var z = Vector3.ZERO
		x[i] = 1
		y[(i+1)%3] = 1
		z[(i+2)%3] = 1
		for d in [-1,1]:
			var mid = x*0.5*d
			face([mid-y*0.46-z*0.46,mid+y*0.46-z*0.46,mid+y*0.46+z*0.46,mid-y*0.46+z*0.46])
			for e in [-1,1]:
				var p = x*d*0.5+y*e*0.46
				var q = x*d*0.46+y*e*0.5
				face([p+z*0.46,p-z*0.46,q-z*0.46,q+z*0.46])
	for x in [-1,1]:
		for y in [-1,1]:
			for z in [-1,1]:
				var s = Vector3(x,y,z)
				face([s*Vector3(0.5,0.46,0.46),s*Vector3(0.46,0.5,0.46),s*Vector3(0.46,0.46,0.5)])
	var mesh = ArrayMesh.new()
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
