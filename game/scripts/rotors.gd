extends RefCounted

const Z = [-140.65,-159.85]
const OMEGA = [0.56,-0.79]
const TIP = 5.2
const HUB = 1.04
const HALF_BLADE = 0.59
const DEPTH = 0.5
var discs = []
var phase = 0.0

func install(bay):
	for k in 2:
		var p = Vector3(0,0,Z[k])
		var disc = preload("res://models/rotor.glb").instantiate()
		bay.add_child(disc)
		disc.position = p
		discs.append(disc)
		# Round pressure sleeve in an outer reinforced frame.
		for d in [-1,1]:
			bay.part(p+Vector3(d*8.31,0,0),Vector3(5.38,14,1.32),"steel")
			bay.part(p+Vector3(d*8.31,0,0.68),Vector3(4.92,12.97,0.12),"blue")
			bay.part(p+Vector3(d*8.31,0,0.78),Vector3(4.58,8.3,0.13),"carbon")
			bay.decal("0%d" % (k+1),p+Vector3(d*8.31,0.93,0.89),2.7,"paint")
			bay.decal("ROTARY",p+Vector3(d*8.31,-1.09,0.89),0.54,"yellow")
			bay.part(p+Vector3(0,d*6.34,0),Vector3(11.27,1.48,1.32),"steel")
			for row in [-1,1]:
				bay.part(p+Vector3(d*8.31,row*3.52,0.86),Vector3(4.19,0.086,0.11),"amber")
				for n in range(4):
					bay.part(p+Vector3(d*8.31,row*(4.6+n*0.45),0.84),Vector3(3.36,0.27,0.15),"steel")
		for j in 64:
			var a = TAU*j/64
			var axis = Vector3(cos(a),sin(a),0)
			var r = 5.71/maxf(absf(axis.x),absf(axis.y))
			bay.part(p+axis*((5.58+r)*0.5),Vector3(r-5.54,0.87,0.83),"steel",Vector3(0,0,a))
			bay.part(p+axis*5.86,Vector3(0.34,0.575,1.21),"carbon",Vector3(0,0,a))
			bay.part(p+axis*5.83+Vector3.BACK*0.64,Vector3(0.073,0.43,0.081),"lamp" if j%4==0 else "blue",Vector3(0,0,a))
		bay.light(p+Vector3(0,3.9,3.1),Color("ffc187"),3.2,9)
		bay.light(p+Vector3(-3.4,-3.1,2.1),Color("8bd6ff"),1.5,8)
	# A short diagonal traverse between the counter-rotating gates.
	for d in [-1,1]:
		var p = Vector3(7.8*d,0,-150.3)
		bay.solid(p,Vector3(6.4,13.75,0.88),"steel")
		bay.part(p+Vector3(0,0,0.51),Vector3(6,10.6,0.19),"teal")
		bay.part(p+Vector3(-3.05*d,0,0.66),Vector3(0.12,10.6,0.12),"ice")
		bay.decal("C  /  03",p+Vector3(0,1.44,0.66),1.0,"ice")
		bay.decal("› › ›",p+Vector3(0,-0.4,0.66),1.8,"white",Vector3.ZERO,true)

func animate(t):
	phase = t
	for k in 2: discs[k].rotation.z = angle(k,t)

func angle(k,t):
	return t*OMEGA[k]+0.62*k

# Same clearances for the launch prediction and for actual contact at each step.
func blocked(q:Vector2,k:int,t:float,r:float) -> bool:
	if q.length()>TIP-r or q.length()<HUB+r: return true
	var a = angle(k,t)
	for j in 3:
		var blade = Vector2.from_angle(a+j*TAU/3.0)
		if blade.dot(q)>0 and absf(blade.cross(q))<HALF_BLADE+r: return true
	return false

func contact(p:Vector3,r:float):
	for k in 2:
		if absf(p.z-Z[k])<DEPTH+r and blocked(Vector2(p.x,p.y),k,phase,r):
			return k
	return -1

func forecast(p:Vector3,dest:Vector3,k:int,speed:float):
	var velocity = (dest-p).normalized()*speed
	if velocity.z>=-0.1: return false
	for j in range(13):
		var z = Z[k]+lerpf(1.27,-1.27,float(j)/12)
		var t = (z-p.z)/velocity.z
		var future = -log(1.0-0.011*t)/0.011
		var q = p+velocity*t
		if blocked(Vector2(q.x,q.y),k,phase+future,0.79): return false
	return true

