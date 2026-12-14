extends Control

const INK = Color("071822")
const NAVY = Color("092433")
const GLASS = Color("061a28e8")
const WHITE = Color("f4f9f7")
const FADE = Color("a8c1cb")
const ICE = Color("64f5de")
const GOLD = Color("ffb547")
const ORANGE = Color("ff822e")
const RED = Color("ff614c")
const CENTER = Vector2(800,450)
var game
var cn : SystemFont
var big : SystemFont
var latin : SystemFont
var mono : SystemFont
var shade : GradientTexture1D
var edge : GradientTexture2D

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	cn = face(["Microsoft YaHei","DengXian","Noto Sans CJK SC"],550)
	big = face(["Microsoft YaHei","DengXian","Noto Sans CJK SC"],900)
	latin = face(["Bahnschrift","Segoe UI","Arial"],750)
	mono = face(["Consolas","Lucida Console","Courier New"],700)
	var grad = Gradient.new()
	grad.colors = PackedColorArray([Color("041423fb"),Color("041423e8"),Color("04142300")])
	grad.offsets = PackedFloat32Array([0,0.5,1])
	shade = GradientTexture1D.new()
	shade.gradient = grad
	var rim = Gradient.new()
	rim.colors = PackedColorArray([Color("020d1700"),Color("020d1711"),Color("020d179e")])
	rim.offsets = PackedFloat32Array([0,0.52,1])
	edge = GradientTexture2D.new()
	edge.gradient = rim
	edge.fill = GradientTexture2D.FILL_RADIAL
	edge.fill_from = Vector2(0.5,0.5)
	edge.fill_to = Vector2(1.05,0.8)
	edge.width = 400
	edge.height = 225

func face(families,weight):
	var f = SystemFont.new()
	f.font_names = PackedStringArray(families)
	f.font_weight = weight
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return f

func _process(_dt):
	queue_redraw()

func rect(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)
func line(x,y,x2,y2,c,w=1.5):
	draw_line(Vector2(x,y),Vector2(x2,y2),c,w,true)
func poly(pts,c):
	var shape = PackedVector2Array(pts)
	draw_colored_polygon(shape,c)
	shape.append(shape[0])
	draw_polyline(shape,Color(c,0.58*c.a),0.85,true)
func label(s,x,y,sz,c=WHITE,f=null,align=0):
	if f==null: f = cn
	var dx = 0
	if align!=0: dx = f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x*align*0.5
	draw_string(f,Vector2(round(x-dx),round(y)),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,c)

func panel(x,y,w,h,c=GLASS,cut=12):
	poly([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h-cut),Vector2(x+w-cut,y+h),Vector2(x,y+h)],c)

func keycap(s,x,y,w=37,col=ICE):
	panel(x,y,w,33,col,5)
	label(s,x+w/2.0,y+24,18,INK,latin,1)

func logo(x,y,s,col):
	# Three flights of the orbital parcel emblem.
	var a = Vector2(x,y)
	for i in range(3):
		var b = a+Vector2(i*12,0)*s
		poly([b,b+Vector2(8,0)*s,b+Vector2(17,14)*s,b+Vector2(8,28)*s,b+Vector2(0,28)*s,b+Vector2(9,14)*s],col)

func carton(p:Vector2,s:float,c):
	var pts = []
	for q in [Vector2(0,-1),Vector2(0.9,-0.52),Vector2(0.9,0.52),Vector2(0,1),Vector2(-0.9,0.52),Vector2(-0.9,-0.52)]:
		pts.append(p+q*s)
	for i in range(6): draw_line(pts[i],pts[(i+1)%6],c,2.5,true)
	for i in [1,3,5]: draw_line(p,pts[i],c,2.4,true)

func clock_text(t):
	return "%02d:%02d" % [int(t/60),int(t)%60]

func _draw():
	if not game: return
	draw_texture_rect(edge,Rect2(0,0,1600,900),false)
	if game.paused:
		help_screen()
		return
	match game.mode:
		game.Mode.TITLE: title()
		game.Mode.BROKEN: failure()
		game.Mode.SIGNED: receipt()
		game.Mode.FLIGHT: in_flight()
		_: alignment()
	if game.message_t>0 and game.mode in [game.Mode.FLIGHT,game.Mode.TRIM]:
		var w = maxf(268,cn.get_string_size(game.message,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+62)
		panel(800-w*0.5,125,w,49,GLASS,8)
		rect(800-w*0.5,125,4,49,RED if game.danger else ICE)
		label(game.message,800,157,20,WHITE,cn,1)

func title():
	draw_texture_rect(shade,Rect2(0,0,1020,900),false)
	logo(83,72,1.03,ICE)
	label("ORBITAL   /   EXPRESS",143,95,21,WHITE,latin)
	label("轨 道 运 输 局     +     第  07  货 舱",83,144,16,FADE,big)
	rect(85,262,50,5,GOLD)
	label("ZERO-G     PARCEL",83,318,29,GOLD,latin)
	label("失重快递",76,445,108,WHITE,big)
	label("取出易碎货箱，借扶手穿过失重货舱。",86,518,25,WHITE,cn)
	label("把它完好地扣进 05 号卡槽。",86,560,25,WHITE,cn)
	panel(85,654,316,70,ICE,15)
	label("开始配送",111,699,27,INK,big)
	label("ENTER",294,696,19,INK,mono,1)
	logo(340,678,0.75,INK)
	label("H    操作指南",438,697,21,WHITE,big)
	line(84,800,575,800,Color("96c4cd68"))
	label("CARGO   01    /    FRAGILE",83,840,17,FADE,mono)
	for i in range(29):
		rect(435+i*5,825,2+(i*7)%3,17,FADE)
	panel(1362,48,186,45,GLASS,9)
	draw_circle(Vector2(1389,70),4.5,ICE)
	label("系统在线",1404,77,17,WHITE,big)
	label("07",1527,77,18,ICE,mono,2)

func help_screen():
	rect(0,0,1600,900,Color("02101bbe"))
	panel(308,84,984,731,Color("081f2ef9"),26)
	rect(308,84,984,5,ICE)
	logo(364,132,1,ICE)
	label("操作指南",428,161,34,WHITE,big)
	label("FLIGHT   MANUAL    /    07",1234,154,19,FADE,mono,2)
	label("朝准菱形，等它变成实心再借力。离扶手 3.5 米内按 E 即可停下。",365,212,21,FADE)
	var rows = [
		["F","取件、放手或抓回货箱。进入卡槽后确认送入。"],
		["SPACE","朝视线借力松手。按住 Shift 再借力可加速。"],
		["E","抓最近的扶手制动。抓住 01 和 03 可打开闸门。"],
		["W A S D","小幅推移，右键或 Ctrl 刹车。转头不会改变惯性。"],
		["B","抓稳扶手后更换受损的缓冲层。"],
		["R   /   T","R 带箱回上个扶手或重新装箱。T 从头再来。"],
		["Q   /   E","入槽时旋转货箱，WASD 平移，三个刻度全绿后按 F。"],
		["M   /   F11","静音或恢复声音，切换全屏。"]]
	for i in rows.size():
		var y = 249+i*55
		line(364,y,1236,y,Color("325466"))
		label(rows[i][0],369,y+35,20,ICE,mono)
		label(rows[i][1],551,y+36,20,WHITE,cn)
	keycap("ESC",366,731,65)
	label("继续",452,757,21,WHITE,big)
	label("鼠标控制视角    /    镜头滚转已锁定",1231,753,18,FADE,cn,2)

func topbar(step,task,code):
	panel(40,37,417,87)
	rect(40,37,5,87,ICE)
	logo(64,55,0.59,ICE)
	label(step,106,71,17,ICE,big)
	label(task,63,106,23,WHITE,big)
	panel(1324,37,235,87)
	label("T  +",1344,69,18,FADE,mono)
	label(clock_text(game.elapsed),1535,73,28,WHITE,mono,2)
	line(1346,83,1536,83,Color("38606c"))
	label(code,1535,110,18,ICE,mono,2)
	if game.muted: label("静音",1548,155,18,WHITE,big,2)

func corners(p:Vector2,w,h,c,arm=16):
	for i in [-1,1]:
		for j in [-1,1]:
			var k = p+Vector2(w*0.5*i,h*0.5*j)
			draw_line(k,k-Vector2(arm*i,0),c,3,true)
			draw_line(k,k-Vector2(0,arm*j),c,3,true)

func marker(point:Vector3,txt,col,active=false):
	var diff = game.cam.to_local(point)
	# Points on the camera plane have no finite screen projection.
	var outside = diff.z >= -game.cam.near
	var screen = Vector2.ZERO
	if not outside:
		screen = game.cam.unproject_position(point)
		outside = screen.x<110 or screen.x>1490 or screen.y<176 or screen.y>672
	if outside:
		var vec = Vector2(diff.x,-diff.y).normalized()
		if vec.length()<0.001: vec = Vector2.UP
		screen = CENTER+vec*minf(623.0/maxf(0.001,absf(vec.x)),220.0/maxf(0.001,absf(vec.y)))
		var side = vec.orthogonal()
		poly([screen+vec*30,screen-vec*3+side*16,screen-vec*3-side*16],INK)
		poly([screen+vec*25,screen+side*11,screen-side*11],col)
	else:
		var r = 17 if not active else 20
		var dia = PackedVector2Array([screen+Vector2.UP*r,screen+Vector2.RIGHT*r,screen+Vector2.DOWN*r,screen+Vector2.LEFT*r,screen+Vector2.UP*r])
		draw_polyline(dia,INK,6.5,true)
		draw_polyline(dia,col,3,true)
		draw_circle(screen,7,INK)
		if active: draw_circle(screen,5,col)
	var width = cn.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+29
	var y = screen.y-67 if screen.y>200 else screen.y+33
	var x = clampf(screen.x,width/2+38,1562-width/2)
	panel(x-width*0.5,y,width,34,col if active else GLASS,6)
	label(txt,x,y+24,18,INK if active else col,big,1)

func prompt(key,txt,hint,col=ICE):
	var w = maxf(290.0,big.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x+138)
	var x = 800-w/2
	panel(x,689,w,63,GLASS,12)
	keycap(key,x+18,704,78,col)
	label(txt,x+114,729,23,WHITE,big)
	if hint!="":
		var length = cn.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+43
		panel(800-length*0.5,762,length,38,GLASS,7)
		label(hint,800,788,18,WHITE,cn,1)

func instruments():
	var g = game
	var col = ICE if g.hp==3 else GOLD if g.hp==2 else RED
	panel(40,754,300,109)
	carton(Vector2(79,800),20,col)
	label("已携带   /   易碎" if g.carrying else ("传递中" if g.relay==g.Relay.SAILING else "接收架待取" if g.relay==g.Relay.CAUGHT else "脱手漂移" if g.taken else "等待取件"),120,799,21,WHITE,big)
	label("缓冲层",120,837,17,FADE)
	for i in range(3):
		rect(187+i*41,825,34,10,col if i<g.hp else Color("49616d"))
	panel(1278,754,281,109)
	var speed = g.vel.length()
	var color = GOLD if speed>3.55 else ICE
	label("%04.1f" % speed,1301,804,40,WHITE,mono)
	label("m/s",1401,801,18,FADE,mono)
	label("抓稳" if g.anchored>=0 else ("高速" if speed>3.55 else "漂浮"),1536,798,19,color,big,2)
	for j in range(24):
		rect(1303+j*9.83,823,7,14 if j%4==0 else 10,color if speed>j*0.29 else Color("3d5969"))
	panel(40,135,248,34,Color("071d2bd5"),6)
	label("H  指南     R  救回     T  重开",55,159,16,WHITE,big)

func in_flight():
	var g = game
	var transfer = g.relay in [g.Relay.CAUGHT,g.Relay.SAILING]
	var toss = g.anchored==15 and g.carrying and g.relay==g.Relay.PACKED
	var collect = g.anchored==18 and transfer
	var goal = "05    /    %03d M" % roundi(g.pos.distance_to(g.Bay.SOCKET))
	if not g.taken: topbar("01   /   取件区","取出橙色货箱",goal)
	elif transfer: topbar("01 B   /   人货分流","从接收架取回货箱" if collect else "走右侧通道，到 P4 接货",goal)
	elif not g.carrying: topbar("!    /   货箱脱手","找回货箱，或按 R 救回",goal)
	elif not g.safe: topbar("01   /   制动训练","抓住 01 扶手打开闸门",goal)
	elif g.relay==g.Relay.PACKED: topbar("01 B   /   人货分流","对准橙色传递窗投送" if toss else "抓住 P1 扶手准备投送",goal)
	elif g.scanned and g.rotor_passes<2: topbar("03 B   /   旋转货运闸","穿过转闸   %d / 2" % g.rotor_passes,goal)
	elif g.scanned: topbar("04   /   进站","抓住 05 扶手准备入槽" if g.next_ids()[0]==14 else "从左上方绕过隔板",goal)
	elif g.next_ids()[0]==12: topbar("03   /   缓冲检查","抓住 03 扶手检查货箱",goal)
	elif g.route=="A": topbar("02 A   /   直穿货架","看准空隙，留意横移",goal)
	elif g.route=="B": topbar("02 B   /   贴壁绕行","跟随扶手上下换位",goal)
	else:
		topbar("02   /   分流区","选择直穿或贴壁绕行",goal)
	instruments()
	if toss:
		marker(g.CHUTE,"传递窗   /   投送",GOLD,g.on_course())
	elif collect:
		marker(g.CATCH,"接收架",GOLD,true)
	elif g.taken and not g.carrying and not transfer:
		marker(g.crate.position,"货箱   %.1f m" % g.pos.distance_to(g.crate.position),GOLD)
	elif g.taken:
		for i in g.next_ids():
			var dist = g.pos.distance_to(g.POINTS[i])
			if i==g.anchored or i==g.near_id: continue
			var name_tag = g.Bay.NAMES[i]+"   %.1f m" % dist
			if g.next_ids().size()>1:
				name_tag = "A   窄道直穿" if i==3 else "B   舱壁绕行"
			if dist>2.4: marker(g.POINTS[i],name_tag,GOLD if i in [3,4,5] else ICE,g.target==i)
		if g.near_id>=0:
			marker(g.POINTS[g.near_id],"E   抓握  "+g.Bay.NAMES[g.near_id],ICE,true)
	for d in [-1,1]:
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			draw_line(CENTER+axis*7*d,CENTER+axis*15*d,INK,4,true)
			draw_line(CENTER+axis*7*d,CENTER+axis*15*d,WHITE,1.75,true)
	draw_circle(CENTER,3,INK)
	draw_circle(CENTER,1.6,WHITE)
	if g.grab_flash>0:
		draw_arc(CENTER,26+(0.46-g.grab_flash)*119,0,TAU,48,Color(ICE,g.grab_flash*1.6),2,true)
	if g.danger>0:
		draw_texture_rect(edge,Rect2(0,0,1600,900),false,Color(RED,g.danger))
		draw_rect(Rect2(4,4,1592,892),Color(RED,g.danger),false,9)
	if toss:
		prompt("F","推送货箱" if g.on_course() else "对准橙色小窗","标记变实心后按 F 松手，再从右侧绕过去接货",GOLD)
	elif collect:
		prompt("F","取回货箱","接好后，转向左上方的 P5 扶手",GOLD)
	elif not g.carrying and not transfer:
		if g.pos.distance_to(g.crate.position)<3.9:
			prompt("F","取出货箱" if not g.taken else "抓回货箱","移动鼠标观察四周" if not g.taken else "靠近后再次按 F 携带",GOLD)
		else: prompt("R","人货一起救回","返回上个扶手并保留配送进度",GOLD)
	elif g.anchored>=0:
		if g.hp<3 and not transfer:
			prompt("B","更换缓冲层","货箱受损后更容易破碎，请先缓冲",GOLD)
		elif g.anchored in [3,4,5,20,22] and g.target>=0:
			var slow_clear = g.clearance(2.75)
			var fast_clear = g.clearance(6.5)
			panel(597,581,406,71,GLASS,9)
			label("穿越预估",620,623,19,WHITE,big)
			for i in range(2):
				var ok = [slow_clear,fast_clear][i]
				var c = ICE if ok else GOLD
				var x = 737+128*i
				draw_circle(Vector2(x,616),5,c)
				label(["常速","高速"][i]+("  可过" if ok else "  风险"),x+13,623,18,c,big)
			prompt("SPACE","瞄准  "+g.Bay.NAMES[g.target]+"  借力","看准空隙再出发   /   Shift + 空格  高速借力")
		elif g.target<0:
			prompt("AIM","瞄准菱形标记","左边较短，注意漂浮货架  /  右边沿舱壁，更安全" if g.anchored==2 else "移动鼠标，标记变实心后按空格借力")
		else:
			var note = "Shift + 空格  高速借力    /    F  放开箱子"
			if transfer: note = "箱子会停在接收架，沿青色标记到 P4"
			elif not g.safe: note = "接近青色扶手后按 E 制动"
			elif g.anchored==2: note = "橙色直穿，注意横移货架    /    青色绕行，更安全"
			prompt("SPACE","借力前往  "+g.Bay.NAMES[g.target],note)
	elif g.near_id>=0:
		prompt("E","抓住扶手制动","抓稳后按 B 更换缓冲层" if g.hp<3 else "现在可抓握   /   "+g.Bay.NAMES[g.near_id])
	elif g.vel.length()<0.35:
		prompt("WASD","微调漂移方向","鼠标转向，按住 W 靠近扶手   /   R 救回")
	else:
		prompt("E","靠近后抓握","WASD  微调    /    鼠标右键  刹车    /    F  释放货箱")

func alignment():
	var g = game
	var seating = g.mode==g.Mode.SEATING
	var col = ICE if g.tuned else GOLD
	topbar("05   /   收件卡槽","机械锁已闭合" if g.locked else ("磁吸送入中" if seating else "平移并转正货箱"),"PORT   /   05")
	if seating: return
	var center = g.cam.unproject_position(g.Bay.SOCKET+Vector3(0,0,1.3))
	if g.timer>0.48:
		corners(center,458,346,col,24)
		for i in [-1,1]:
			line(780,450+i*173,820,450+i*173,col,2.5)
			line(800,450+i*179,800,450+i*163,col,2.5)
	panel(52,303,312,290,GLASS,14)
	label("姿态校准",78,350,24,WHITE,big)
	label("TRIM",334,349,19,FADE,mono,2)
	line(79,369,337,369,Color("46616a"))
	var values = [g.offset.x*100,g.offset.y*100,g.roll]
	for i in 3:
		var n = values[i]
		var ok = absf(n)<=(g.TOL_ANGLE if i==2 else g.TOL_XY*100)
		var tint = ICE if ok else GOLD
		var key = ["A","S","E"][i] if n>0 else ["D","W","Q"][i]
		var op = ["向左","向下","右旋"][i] if n>0 else ["向右","向上","左旋"][i]
		var y = 389+59*i
		keycap("OK" if ok else key,79,y,46,tint)
		label("对齐" if ok else op,145,y+25,21,WHITE,big)
		label("%02d" % roundi(absf(n))+(" °" if i==2 else " cm"),334,y+25,22,tint,mono,2)
	if g.tuned: prompt("F","送入卡槽","位置与角度符合要求，按 F 确认")
	else: prompt("WASD","平移对准边框","按 Q 左旋  /  E 右旋    ·    短按微调",GOLD)

func failure():
	rect(0,0,1600,900,Color("210e10ad"))
	panel(415,231,770,438,GLASS,25)
	rect(415,231,770,6,RED)
	label("IMPACT   /   0%  BUFFER",473,305,21,RED,mono)
	label("缓冲层破裂",467,393,59,WHITE,big)
	label("货箱已停止配送。可在上个扶手重新装箱，保留进度。",471,458,22,FADE)
	keycap("R",474,560,51,ICE)
	label("就近重新装箱",545,587,24,WHITE,big)
	keycap("T",870,560,51,FADE)
	label("从头再来",940,587,24,WHITE,big)

func receipt():
	var g = game
	draw_texture_rect(shade,Rect2(0,0,762,900),false)
	panel(53,154,445,589,Color("071c2bf4"),27)
	rect(53,154,445,5,ICE)
	logo(91,198,0.77,ICE)
	label("DELIVERY   /   05",148,218,19,ICE,mono)
	label("签收成功",88,302,55,WHITE,big)
	label("货箱入槽，双侧锁扣已闭合。",92,349,21,FADE)
	line(92,384,456,384,Color("365365"))
	var path = "货架直穿" if g.route=="A" else "舱壁绕行"
	var all = [["配送用时",clock_text(g.elapsed)],["路线",g.route+"   "+path],["借力次数",str(g.launches)],["撞击  /  救回","%d   /   %d" % [g.hits,g.rescues]]]
	for i in 4:
		var y = 430+i*47
		label(all[i][0],92,y,20,FADE)
		label(all[i][1],455,y,23,WHITE,big,2)
	keycap("ENTER",91,648,85,ICE)
	label("再送一单",198,675,23,WHITE,big)
