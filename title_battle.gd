extends "res://display.gd"

# An isolated bot duel. The ledges frame the title artwork, but shots, craters
# and subsequent turns use the game's regular campaign and projectile physics.
const TANK_SCALE=[71,31]
var action=Node2D.new()
var dimmed=false
var intermission=0.

func _ready():
	defaults()
	muted=true
	add_child(music)
	add_child(action)
	action.draw.connect(draw_action)
	# Godot retains the landscape's draw commands between craters.
	sound.connect(func(kind,_amount):
		if kind in ["explode","dirt"]:queue_redraw())
	art(false)
	players.resize(2)
	for t in players:
		t.type="ai"
		t.difficulty="hard"
	players[0].color="ff4836"
	players[1].color="44beff"
	rules.merge({order="round-robin",windMode="none",computersBuy="off"},true)
	era.themes[0].merge({top="#10112e",mid="#b54758",bot="#ffb23e",stars=.85,sun="#ffb03b",hills=["#793249","#4f2441"],dirt=["#392037","#1b182d","#0e1021"],grass="#e68446"},true)
	restart()

func restart():
	queue_redraw()
	begin(players)
	sky=0
	var knots=[Vector2(0,560),Vector2(430,577),Vector2(595,475),Vector2(649,511),
		Vector2(728,511),Vector2(769,550),Vector2(820,659),Vector2(863,703),
		Vector2(968,621),Vector2(1070,564),Vector2(1130,456),Vector2(1180,438),
		Vector2(1370,438),Vector2(1450,391),Vector2(1536,402)]
	var k=0
	rng.seed=17
	for x in ground.size():
		if x>knots[k+1].x:k+=1
		var a=knots[k]
		var b=knots[k+1]
		var h=lerpf(a.y,b.y,inverse_lerp(a.x,b.x,x))
		if a.y!=b.y:
			h+=sin(x*.086)*5+sin(x*.38)*2.6+sin(x*.219)*3+rng.randf_range(-2,2)
		ground[x]=h
	tanks[0].merge({x=1281.,y=438.,a=125.},true)
	tanks[1].merge({x=686.,y=511.,a=45.},true)
	# Open mid-volley, with both shots leaving the enlarged barrels.
	phase="flight"
	for i in 2:
		var shell=shot(tanks[i],tanks[i].a,0.)
		shell.v=Vector2(-276,-385) if i==0 else Vector2(100,-138)
		shots.append(shell)

func muzzle(t,dir):
	var size=TANK_SCALE[t.id]
	return Vector2(t.x,t.y-0.95*size)+dir*size*1.46

func _physics_process(dt):
	if not visible:return
	elapsed+=dt
	step()
	if phase=="roundOver":
		intermission+=dt
		if intermission>=1.5:
			intermission=0.
			restart()

func _process(_dt):
	if visible:action.queue_redraw()

func glow(point,radius,tint,strength,canvas=self):
	for j in range(36,0,-1):
		canvas.draw_circle(point,radius*j/36.,Color(tint,strength*.05*(1-j/40.)))

func sunset():
	var sun=Vector2(1150,250)
	glow(sun,340,Color("ff861f"),.8)
	draw_circle(sun,83,Color("ffda79"),true,-1,true)
	for i in 7:
		var p=sun+Vector2(0,i*10+12)
		var w=sqrt(83*83-(p.y-sun.y)*(p.y-sun.y))
		draw_line(p-Vector2(w,0),p+Vector2(w,0),Color("ef884e",.42+i*.065),1+i,true)
	rng.seed=314
	for i in 44:
		var p=Vector2(rng.randf_range(400,1660),rng.randf_range(228,404))
		var w=rng.randf_range(28,250)
		draw_colored_polygon([p,p+Vector2(w,-2),p+Vector2(w*.35,rng.randf_range(1,9))],Color("fda365",rng.randf_range(.05,.32)))
	for j in 2:
		var points=PackedVector2Array([Vector2(0,864)])
		for x in range(0,1537,3):
			var y=355+88*j+47*sin(x*.009+j*3)+24*cos(x*.016+j)+10*cos(x*.066)+4*sin(x*.149)+rng.randf_range(-3,3)
			points.append(Vector2(x,y))
		points.append(Vector2(1536,864))
		draw_colored_polygon(points,Color("97394888" if j==0 else "56254a88"))

func draw_impact(b):
	var age=clampf(b.t/b.dur,0,1)
	var strength=sin(age*PI)
	var center=b.pos
	glow(center,256,Color("ff5709"),1.7*strength,action)
	rng.seed=314
	for i in 18:
		var p=center+Vector2(6*i+rng.randf_range(-18,18),-i*10)*age*1.6
		action.draw_circle(p,rng.randf_range(23,51),Color("38203b",.44*strength))
	for i in 40:
		var v=Vector2.UP.rotated(rng.randf_range(-1.39,1.39))
		var h=rng.randf_range(54,198)*strength
		var n=v.orthogonal()*rng.randf_range(2,13)*strength
		if h>1:action.draw_colored_polygon([center+n,center+v*h,center-n],Color("ff9f27" if i%3 else "ff4325",.8))
	for j in 3:
		for i in 20:
			var offset=Vector2(rng.randf_range(-66,74),rng.randf_range(-74,22))*(1-j*.26)
			action.draw_circle(center+offset*strength,rng.randf_range(7,36)*strength,Color(["fb461c","ff931a","ffed87"][j]))
	for i in 130:
		var d=Vector2.UP.rotated(rng.randf_range(-1.8,1.8))*rng.randf_range(45,272)*age*2
		var p=center+d+Vector2.DOWN*age*age*90
		action.draw_line(p,p+d*rng.randf_range(.005,.072),Color(["ffc94f","ee491d","ffed8c","25182a"][i%4],strength),rng.randf_range(1,4),true)

func draw_shell(shell):
	var trail=shell.trail
	for i in range(1,trail.size()):
		var t=float(i)/trail.size()
		action.draw_line(trail[i-1],trail[i],Color("ff7325",.09+t*.1),4+t*13,true)
		action.draw_line(trail[i-1],trail[i],Color("ffb638",.45+t*.5),1+t*6,true)
		action.draw_line(trail[i-1],trail[i],Color("fff6bf",.35+t*.65),.5+t*3,true)
	glow(shell.pos,70,Color("ffac21"),1.2,action)
	action.draw_circle(shell.pos,10,Color("ff9410"))
	action.draw_circle(shell.pos,7,Color("fff5bd"))

func _draw():
	var theme=era.themes[sky]
	draw_sky(theme)
	sunset()
	draw_ground(theme)

func draw_action():
	for t in tanks:
		var size=TANK_SCALE[t.id]
		model("tank",Vector2(t.x,t.y-size*.11),size,-deg_to_rad(t.a),Color(t.color if t.alive else "434248"),action)
	for b in blasts:draw_impact(b)
	for shell in shots:draw_shell(shell)
	rng.seed=123
	for i in 235:
		var at=Vector2(rng.randf_range(430,1536),420+fposmod(rng.randf()*444-elapsed*16,444))
		action.draw_line(at,at+Vector2(2,-4)*rng.randf_range(.1,1.8),Color("ffa64c",rng.randf_range(.1,.8)),rng.randf_range(.7,2.9),true)
	if dimmed:action.draw_rect(Rect2(0,0,1536,864),Color("01020bc4"))
