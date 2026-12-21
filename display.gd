extends "res://campaign.gd"
var display=SystemFont.new()
var body=SystemFont.new()
var elapsed=0.
var flash=0.
var particles=[]
var hud_drawn=false
var screen="menu"
var skytex=GradientTexture2D.new()
var prior=-1
var mesh={}
var demo
var demo_age=0.
var noise
var sounds={}
var music=AudioStreamPlayer.new()
var music_enabled=true
var notice=""
var lifetime=0.
const GOLD="ffc23d"
const WHITE="f1ece4"
const MUTED="b3aba6"

func art():
	display.font_names=PackedStringArray(["DIN Condensed","Bahnschrift","Impact","Arial Narrow"])
	display.font_weight=700
	body.font_names=PackedStringArray(["Segoe UI","Arial"])
	skytex.width=2
	skytex.height=864
	skytex.fill_to=Vector2.DOWN
	for id in db.models:
		mesh[id]=[]
		for f in db.models[id]:
			var tri=PackedVector2Array()
			for i in [0,2,4]:tri.append(Vector2(f[4][i],f[4][i+1]))
			if abs((tri[1]-tri[0]).cross(tri[2]-tri[0]))>.000001:mesh[id].append([f[1],f[2],f[3],tri])
	var img=Image.create(512,512,false,Image.FORMAT_RGBA8)
	rng.seed=17
	for y in 512:
		for x in 512:
			img.set_pixel(x,y,Color(0,0,0,rng.randf()*.14))
	noise=ImageTexture.create_from_image(img)
	sound.connect(play_sound)

func update_music():
	if music_enabled and screen in ["menu","settings","keys","online","room"]:
		if not music.playing:music.play()
	else:
		music.stop()

func play_sound(kind,amount):
	if kind=="explode":
		flash=min(.26,amount/450.)
		if blasts.size():
			for i in 30:
				particles.append([blasts.back().pos,Vector2(randf_range(-1,1),randf_range(-1.6,-.2))*sqrt(amount)*26,randf_range(.3,1.1)])
	if muted or DisplayServer.get_name()=="headless":return
	var big=min(1,amount/115.)
	var key=kind+str(int(big*10))
	if not sounds.has(key):
		var spec={"fire":[140,40,.35,2400],"explode":[90-big*40,25,.6+big*2.2,1400-big*600],"dirt":[0,0,.5,600],"hit":[420,180,.12,0],"turn":[520,780,.12,0],"buy":[660,990,.17,0],"bounce":[300,600,.15,0],"win":[523,1046,.68,0],"land":[0,0,.25,500],"split":[1200,600,.24,0]}.get(kind,[900,700,.05,0])
		var data=PackedByteArray()
		var length=int(22050*spec[2])
		data.resize(length*2)
		var osc=0.
		var low=0.
		for i in length:
			var f=float(i)/length
			var hz=spec[0]*pow(float(spec[1])/max(1,spec[0]),f)
			if kind=="win":hz=[523,659,784,1046][int(f*4)]
			osc+=hz*TAU/22050
			low+=(rng.randf_range(-1,1)-low)*spec[3]*pow(.05,f)*TAU/22050
			var sample=sin(osc)*(.32 if spec[3] else .13)+low*.85
			data.encode_s16(2*i,int(clamp(sample,-1,1)*30000*exp(-5*(fposmod(f*4,1) if kind=="win" else f))))
		var stream=AudioStreamWAV.new()
		stream.format=AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate=22050
		stream.data=data
		sounds[key]=stream
	var player=AudioStreamPlayer.new()
	add_child(player)
	player.stream=sounds[key]
	player.finished.connect(player.queue_free)
	player.play()

func say(s):
	notice=s
	lifetime=2.4

func model(id,at,size,rotation_angle,tint):
	var colors={body=tint,bodyDark=tint*.68,metal=Color("97a2b6"),accent=Color("ffcd64"),track=Color("28262d"),gunmetal=Color("4f5662"),warhead=Color("ee4530"),glow=Color("fff592")}
	for f in mesh[id]:
		var pts=f[3].duplicate()
		for i in 3:
			var v=pts[i]
			if f[0]:v=v.rotated(rotation_angle)+Vector2(0,-.84)
			elif id!="tank":v=v.rotated(rotation_angle)
			pts[i]=at+v*size
		var c=colors[f[1]]*f[2]
		c.a=1
		draw_primitive(pts,PackedColorArray([c]),PackedVector2Array())

func word(s,x,y,size=16,col=WHITE,center=false,bold=false):
	var font=display if bold else body
	var v=Vector2(x,y)
	if center:v.x-=font.get_string_size(str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*.5
	draw_string(font,v+Vector2(1,2),str(s),0,-1,size,Color("000000b0"))
	draw_string(font,v,str(s),0,-1,size,Color(col))

func bar(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),Color(c))

func landscape():
	var theme=db.SKY_THEMES[sky]
	if prior!=sky:
		prior=sky
		var grad=Gradient.new()
		grad.colors=PackedColorArray([Color(theme.top),Color(theme.mid),Color(theme.bot)])
		grad.offsets=PackedFloat32Array([0,.54,1])
		skytex.gradient=grad
	draw_texture_rect(skytex,Rect2(0,0,1536,864),false)
	rng.seed=876
	for i in int(theme.stars*310):
		var at=Vector2(rng.randf()*1536,rng.randf()*580)
		draw_circle(at,rng.randf_range(.45,1.45),Color(1,1,1,.38+.25*sin(i+elapsed)))
	var sun=Vector2(1150,250)
	for i in 48:draw_circle(sun,38+4*i,Color(theme.sun,.012))
	draw_circle(sun,34,Color(theme.sun))
	for i in 9:
		var c=Vector2(fposmod(i*313+elapsed*6,1750)-100,130+sin(i*1.7)*125)
		draw_set_transform(c,0,Vector2(1,.39))
		for j in 6:draw_circle(Vector2(rng.randf_range(-54,54),rng.randf_range(-21,21)),rng.randf_range(31,60),Color(1,1,1,.045))
	draw_set_transform(Vector2.ZERO)
	for j in 2:
		var pts=PackedVector2Array([Vector2(0,864)])
		for x in range(0,1537,4):pts.append(Vector2(x,465+75*j+64*sin(x*.005+j*4)+23*cos(x*.018+j)+14*sin(x*.026)))
		pts.append(Vector2(1536,864))
		draw_colored_polygon(pts,Color(theme.hills[j]))
	var edge=PackedVector2Array()
	for x in 1536:
		var h=ground[x]
		edge.append(Vector2(x,h))
		var y=h
		for g in gaps.get(x,[])+[[864,864]]:
			if g[0]>y:
				var c=Color(theme.dirt[0])
				var d=Color(theme.dirt[2])
				draw_primitive(PackedVector2Array([Vector2(x,y),Vector2(x+1.1,y),Vector2(x+1.1,g[0]),Vector2(x,g[0])]),PackedColorArray([c,c,d,d]),PackedVector2Array())
			y=g[1]
	draw_texture_rect(noise,Rect2(0,0,1536,864),true)
	for i in 4400:
		var x=rng.randi_range(0,1535)
		var y=rng.randf()*864
		if y>ground[x]+8 and not gaps.has(x):draw_circle(Vector2(x,y),rng.randf_range(.5,3.4),Color(0,0,0,.18))
	draw_polyline(edge,Color("27151566"),9,true)
	draw_polyline(edge,Color(theme.grass),4,true)

func draw_tank(t):
	var c=Color(t.color) if t.alive else Color("434248")
	var at=Vector2(t.x,t.y)
	if not t.fall:draw_line(at-Vector2(21,0),at+Vector2(21,0),Color("00000088"),5)
	model("tank",at,16,-deg_to_rad(t.a),c)
	if t.voice>0:word(t.speech,t.x,t.y-75,18,GOLD,true)
	if not t.alive:return
	if t.shield:
		draw_circle(pos(t),27,Color("6bbcff33"))
		draw_arc(pos(t),27,0,TAU,50,Color("88ddff"),2,true)
	if t.chute:
		draw_arc(at+Vector2(0,-50),28,PI,TAU,30,c,6,true)
		for d in [-1,1]:draw_line(at+Vector2(d*28,-50),pos(t),Color.WHITE)
	word(t.name,t.x,t.y-46,14,WHITE,true)
	bar(t.x-18,t.y-40,36,4,"241c25")
	bar(t.x-18,t.y-40,.36*t.health,4,"58df7e")
	if t.id==turn and screen=="battle":
		draw_colored_polygon([at+Vector2(-8,-66),at+Vector2(8,-66),at+Vector2(0,-58)],c)

func _draw():
	if demo and screen in ["menu","settings","keys"]:
		var old_ground=ground
		var old_sky=sky
		var old_gaps=gaps
		sky=demo.sky
		ground=demo.ground
		gaps=demo.gaps
		landscape()
		for actor in demo.tanks:draw_tank(actor)
		for shell in demo.shots:
			if shell.trail.size()>1:draw_polyline(PackedVector2Array(shell.trail),Color("ffeeaa"),2.)
			draw_circle(shell.pos,6,Color("ffaf36"))
		for impact_display in demo.blasts:draw_circle(impact_display.pos,impact_display.r,Color("ffad49",1-impact_display.t/impact_display.dur))
		ground=old_ground
		gaps=old_gaps
		sky=old_sky
	else:landscape()
	if not tanks.size() or screen in ["menu","settings","online","room","keys"]:
		bar(0,0,1536,864,"01020bc4")
		return
	for m in marks:
		if m.points.size()>1:draw_polyline(m.points,Color(m.color),2,true)
	for t in tanks:draw_tank(t)
	for p in shots:
		if p.trail.size()>1:draw_polyline(PackedVector2Array(p.trail),Color("fff0bf9a"),2,true)
		if p.pos.y<0:word("▼",p.pos.x,135,18,GOLD,true)
		draw_circle(p.pos,12,Color("ffad4733"))
		var large=guns[p.id].radius>=50
		model("nuke" if large else "missile",p.pos,14 if large else 10,p.v.angle(),Color.WHITE)
	for b in blasts:
		var f=b.t/b.dur
		var r=b.r*min(1.,f*5)
		draw_circle(b.pos,r*1.25,Color(b.color,(1-f)*.24))
		draw_arc(b.pos,r*(1+f*.5),0,TAU,64,Color("ffb34d",1-f),3,true)
		for i in 12:draw_circle(b.pos,r*(1-i/13.),Color(Color(b.color).lerp(Color("fffac3"),i/11.),(1-f)*.56))
	for a in particles:draw_circle(a[0],2.4,Color("ffd583",min(1,a[2]*2)))
	if flash>0:draw_rect(Rect2(0,0,1536,864),Color(1,.75,.3,flash))
	if screen!="battle":
		bar(0,0,1536,864,"03040bbb")
		return
	var t=tanks[turn]
	var sim=rules.format=="simultaneous"
	var left=1185 if sim else 1280
	var board=tanks.duplicate()
	board.sort_custom(func(a,b):return a.score>b.score)
	bar(left,849-tanks.size()*35,1524-left,tanks.size()*35+5,"080810c5")
	for i in board.size():
		var u=board[i]
		var y=871-(tanks.size()-i)*35
		bar(left+12,y-12,12,12,u.color)
		var team=" · T%d"%(u.team+1) if rules.teams!="none" else ""
		word(u.name.left(12)+team,left+32,y,15,WHITE if u.alive else MUTED)
		var value="%d · %s"%[round(u.p),guns[u.weapon].name] if sim else ("Ready" if u.locked else str(int(u.score)))
		word(value,left+174,y,14,GOLD if u.id==turn else WHITE)
		bar(left+32,y+5,(1480-left)*u.health/100.,3,"5bde7a" if u.health>60 else ("f2c94c" if u.health>30 else "ff5e57"))
	if t.bag.get("parachute",0) or t.bag.get("battery",0):
		bar(12,108,280,32,"0e0b17cb")
		word("Chutes ×%d     Battery ×%d  [R]"%[t.bag.get("parachute",0),t.bag.get("battery",0)],23,130,17)
	if lifetime>0:word(notice,768,170,40,GOLD,true,true)
	if moving:word("DRIVE   ◀  ▶     F TO AIM",768,220,26,GOLD,true,true)
	if phase=="aim" and t.type=="ai":word(t.name+" is aiming…",768,828,19,WHITE,true)
	hud_drawn=true
