extends Node2D
var db=JSON.parse_string(FileAccess.get_file_as_string("res://tables.json"))
var eras=preload("res://eras.gd").definitions(db)
var era=eras.Modern
var guns=era.guns
var gear=era.gear
var catalog=guns.merged(gear)
var rules={}
var fields=[]

var tanks=[]
var ground=PackedFloat32Array()
var gaps={}
var shots=[]
var blasts=[]
var marks=[]
var pending=[]
var wind=0
var wall="open"
var sky=1
var phase="menu"
var turn=0
var number=0
var market={}
var demand={}
var betrayed=false
var order=[]
var count=0
var hazard="clear"
var clock=0.0
var settle=0.0
var resume=false
var muted=false
var rng=RandomNumberGenerator.new()
signal sound(kind,amount)
signal finished
const D=1.0/120

func select_era():
	var key=rules.get("era","Modern")
	era=eras.get(key,eras.Modern)
	guns=era.guns
	gear=era.gear
	catalog=guns.merged(gear)
	# A new merchant can open before the first terrain is generated.
	sky=0
	shots.clear()
	blasts.clear()
	pending.clear()
	marks.clear()
	fields.clear()

# bag stores usable stock. free_casts is the renewable subset and never
# contributes to a sale or to wealth. Missing on pre-era Modern saves.
func paid(t,id):
	return t.bag.get(id,0)-t.get("free_casts",{}).get(id,0)

func refill(t):
	for id in era.starter:
		t.bag[id]=paid(t,id)+era.starter[id]
		t.free_casts[id]=era.starter[id]

func terrain(style):
	gaps.clear()
	ground.resize(1536)
	if style=="random":
		var roll=randf()
		style="hills" if roll<0.5 else ("mountains" if roll<0.9 else "flat")
	var p=db.TERRAIN_PROFILES[style]
	var base=randf_range(.55,.7)*864
	var waves=[]
	for i in int(p.waves):
		waves.append(Vector3(randf_range(.65,1.55)*(i+1)*TAU/1536,randf()*TAU,864*p.amplitude/pow(i+1,1.02)))
	var folds=[]
	for i in int(p.ridges):
		folds.append(Vector3(randf_range(2.2,4.2)*(i+1)*TAU/1536,randf()*TAU,864*p.amplitude*p.ridgeAmplitude/pow(i+1,.8)))
	var rough=0.0
	for x in 1536:
		var h=base
		for a in waves: h-=sin(x*a.x+a.y)*a.z
		for a in folds: h-=(1-2*abs(sin(x*a.x+a.y)))*a.z
		rough=(rough+randf_range(-1,1)*p.roughness)*.968
		ground[x]=clamp(h+rough,172.8,828)
	var old=ground.duplicate()
	for x in range(1,1535): ground[x]=(old[x-1]+old[x]*2+old[x+1])/4

func height(x:float)->float:
	x=clampf(x,0,1535)
	return lerpf(ground[int(x)],ground[mini(int(x)+1,1535)],x-int(x))

func support(x,y):
	for g in gaps.get(int(x),[]):
		if y>=g[0] and y<=g[1]+.5:return g[1]
	return height(x)

func rest(x,y):
	return min(support(x-9,y),support(x,y),support(x+9,y))

func solid(p:Vector2)->bool:
	if p.x<0 or p.x>=1536 or p.y<height(p.x):return false
	if gaps.has(int(p.x)):
		for g in gaps[int(p.x)]:
			if p.y>=g[0] and p.y<g[1]:return false
	return true

func collapse():
	for x in gaps:
		for g in gaps[x]:ground[x]+=g[1]-g[0]
	gaps.clear()

func disc(pos,r,hang=false,add=false):
	for x in range(max(0,floori(pos.x-r)),min(1536,ceili(pos.x+r)+1)):
		var h=sqrt(max(0,r*r-(x-pos.x)**2))
		var a=max(0,pos.y-h)
		var b=min(864,pos.y+h)
		var parts=[]
		if add:
			if not hang:
				ground[x]=max(8,ground[x]-1.7*h)
				continue
			if b<a:continue
			if b<ground[x]:parts.append([b,ground[x]])
			for g in gaps.get(x,[]):
				if g[0]<a:parts.append([g[0],min(g[1],a)])
				if g[1]>b:parts.append([max(g[0],b),g[1]])
			ground[x]=min(ground[x],a)
		else:
			a=max(a,ground[x])
			if b<=a:continue
			for g in gaps.get(x,[]):
				if g[1]<a or g[0]>b:parts.append(g)
				else:
					a=min(a,g[0])
					b=max(b,g[1])
			if a<=ground[x]:ground[x]=b
			else:parts.append([a,b])
			if not hang:
				for g in parts:ground[x]+=g[1]-g[0]
				parts.clear()
		if parts.is_empty():gaps.erase(x)
		else:gaps[x]=parts

func pool(p):
	var dirt=p.id=="liquiddirt"
	var w=guns[p.id]
	var width=75 if dirt else int(w.radius)
	var water=ground.duplicate()
	var cx=clampi(roundi(p.pos.x),0,1535)
	for i in (3300 if dirt else width*9):
		var x=cx
		while x>max(cx-width,0) and water[x-1]>water[x]:x-=1
		while x<min(cx+width,1535) and water[x+1]>water[x]:x+=1
		water[x]-=1
	if dirt:
		ground=water
		return
	for t in live():
		var heat=0
		for x in range(max(0,int(t.x)-19),min(1536,int(t.x)+20)):
			if t.y>=water[x]-16 and t.y<=ground[x]+22:heat+=ground[x]-water[x]
		if heat:
			var cap=w.damage*2
			if w.has("school") and p.child:cap=w.damage
			damage(t,min(cap,ceil(heat/5.0)),p.src)
	for x in 1536:
		if water[x]!=ground[x]:mark([Vector2(x,water[x]),Vector2(x,ground[x])],"ff782d",1.4)

func live():
	return tanks.filter(func(t):return t.alive)

func allied(t,u):
	return rules.teams!="none" and not betrayed and t.team==u.team

func pos(t):
	return Vector2(t.x,t.y-9)

func award(t,n):
	t.score+=n
	t.rp+=n

func damage(t,n,src):
	if not t.alive:return
	var block=min(t.shield,n) if src!=t else 0
	t.shield-=block
	var loss=min(n-block,t.health)
	t.health-=loss
	var enemy=src!=null and src!=t and not allied(src,t)
	if enemy:t.attacker=src.id
	if src and rules.scoring!="basic":award(src,loss+block if enemy else -ceil((loss+block)*.5))
	sound.emit("hit",1)
	if t.health<=0:
		t.alive=false
		if enemy:
			src.kills+=1
			award(src,200 if rules.scoring=="basic" else 100)
		elif src:award(src,-100)
		pending.append([.35,pos(t)+Vector2(0,3),era.explosion,src,.9,2.0])
		talk(t,true)

func talk(t,dead=false):
	if rules.taunts=="off" or (rules.taunts=="computers" and t.type=="human") or randf()*100>rules.talkChance:return
	t.speech=["That was my good tread.","Keep the change.","I liked that hill."].pick_random() if dead else ["Mind the paintwork.","I measured this one.","A little more elevation…"].pick_random()
	if era.unit=="siege":
		t.speech=["My best crystal!","Ashes to ashes.","The wards have fallen."].pick_random() if dead else ["Mind the runes.","By spark and stone!","Watch the skies."].pick_random()
	t.voice=1.5

func area(at,r,power,src,spare=false,drain=false):
	for t in live():
		if spare and t==src:continue
		var d=max(0,pos(t).distance_to(at)-8)
		if d>=r:continue
		var before=t.health
		damage(t,round(power*pow(1-d/r,.75)),src)
		if drain and src and src.alive and src!=t and not allied(src,t):
			src.health=min(100,src.health+floor((before-t.health)*.5))

func blast(at,id,src,k=1.0,hang=false,radius_multiplier=1.0):
	var w=guns[id]
	var r=w.radius*k*radius_multiplier
	if w.has("school") and w.has("dirt"):
		raise_wall(at,r)
	else:disc(at,r,hang,w.has("dirt"))
	blasts.append({pos=at,r=r,t=0.0,dur=1.6 if w.has("nuke") else (.6 if w.has("dirt") else .8),color=db.TEAM_COLORS.pick_random().hex if id=="funky" else w.get("color","d8a479" if w.has("dirt") else "ff8138")})
	sound.emit("dirt" if w.has("dirt") else "explode",r)
	if w.damage:area(at,r,w.damage*k,src,false,w.get("drain",false))

# A wall is connected to the surface and tapers near occupied columns.
func raise_wall(at,r):
	var engines=live()
	var center=clampf(at.x,0,1535)
	for x in range(maxi(0,int(center-r)),mini(1536,int(center+r)+1)):
		var h=1.85*sqrt(maxf(0,r*r-(x-center)**2))
		for u in engines:h=minf(h,maxf(0,absf(u.x-x)-22)*3)
		ground[x]=maxf(8,ground[x]-h)

# Also used by bot trajectory search. Field time advances in flight or live play.
func field_velocity(point:Vector2,v:Vector2,after:float=0.)->Vector2:
	for f in fields:
		if f.life<=after:continue
		var delta=Vector2(f.x,f.y)-point
		if delta.length_squared()>f.r*f.r:continue
		match f.kind:
			"frost":v*=.989
			"east":v.x+=850*D
			"west":v.x-=850*D
			"lift":v.y-=1150*D
			"well":v+=delta.normalized()*1700*D
	return v

func spell_impact(p,w):
	var at=p.pos
	var effect=w.get("effect","")
	if effect=="dispel":
		fields=fields.filter(func(f):return at.distance_to(Vector2(f.x,f.y))>f.r+64)
		for u in live():
			if pos(u).distance_to(at)<90:
				u.mirror=false
				u.shield=0
	elif effect=="quake":
		collapse()
		for offset in range(-120,121,40):
			var x=clampi(int(at.x)+offset,0,1535)
			disc(Vector2(x,ground[x]),25)
	elif effect=="echo":pending.append([.55,at,p.id,p.src,.9,1.])
	elif effect=="shower":
		var delay=.1
		for i in [-2,2,-1,1]:
			var x=clampi(int(at.x)+i*52,0,1535)
			var dest=Vector2(x,ground[x])
			mark([dest-Vector2(125,600),dest],w.color,.75)
			pending.append([delay,dest,p.id,p.src,.92,1.])
			delay+=.12
	if w.has("field"):
		var r=w.radius if not w.damage and not w.has("dirt") else 125
		fields.append({x=at.x,y=at.y-35,r=r,kind=w.field,life=14.,color=w.color})
		if not w.damage and not w.has("dirt"):return
	blast(at,p.id,p.src,1.,p.hang)
	if effect=="storm":
		for u in live():
			if pos(u).distance_to(at)>180:continue
			mark([pos(u),pos(u)-Vector2(24,84),Vector2(u.x,40)],w.color,.55)
			damage(u,32,p.src)
	if w.has("chain"):
		var struck=[]
		for hop in int(w.chain):
			var nearest=null
			var distance=170.
			for u in live():
				if u==p.src or allied(p.src,u) or u.id in struck:continue
				var d=at.distance_to(pos(u))
				if d<distance:
					distance=d
					nearest=u
			if nearest==null:break
			struck.append(nearest.id)
			var target=pos(nearest)
			mark([at,at.lerp(target,.5)+Vector2(0,-22),target],w.color,.7)
			damage(nearest,round(w.damage*.45),p.src)
			at=target

func mark(points,tint,life):
	marks.append({points=PackedVector2Array(points),color=tint,life=life})

func drive(t,d,preview=false):
	if not d or solid(Vector2(t.x,t.y-13)):return false
	var x=t.x+d
	if x<17 or x>1519:return false
	var y=rest(x,t.y)
	var rise=max(0,rest(t.x,t.y)-y)
	var steep=abs(support(x+9,t.y)-support(x-9,t.y))>18
	if (rise>.01 and steep) or t.bag.get("fuel",0)+.000001<1+rise:return false
	for u in live():
		if u.id!=t.id and Vector2(x,y-9).distance_to(pos(u))<34:return false
	var falling=y-t.y>.5 and (steep or y-t.y>1)
	if preview and falling:return false
	t.bag.fuel=max(0,t.bag.fuel-1-rise)
	t.x=x
	if falling:
		resume=true
		phase="settle"
		settle=0
	else:t.y=y
	return true

func direction(a):
	return Vector2.RIGHT.rotated(-deg_to_rad(a))

func muzzle(t,dir):
	return Vector2(t.x,t.y-13)+dir*23

func shot(t,a,power):
	var v=direction(a)
	return {src=t,pos=muzzle(t,v),v=v*power*.9,id=t.weapon,age=0.0,wall=wall,hang=false,contact=false,rolling=false,dig=0,child=false,hops=0,trail=[],guide="",straight=false,goal=null,bank=false,depth=-1.0}

func launch(t):
	if t.bag.get(t.weapon,0)<=0:t.weapon=era.basic
	var id=t.weapon
	if id!=era.basic:
		t.bag[id]-=1
		if t.get("free_casts",{}).get(id,0)>0:t.free_casts[id]-=1
	t.plan=null
	t.timer=0
	if rules.walls=="erratic":wall=db.RULES.walls.choices.slice(0,6).pick_random()
	var p=shot(t,t.a,t.p)
	var w=guns[id]
	if w.has("school") and not t.bag[id]:t.weapon=era.basic
	talk(t)
	sound.emit("fire",1)
	if w.get("effect","") in ["mirror","mend"]:
		if w.effect=="mirror":t.mirror=true
		else:t.health=min(100,t.health+32)
		t.recovery=.7
		blasts.append({pos=pos(t),r=31,t=0.,dur=.65,color=w.color})
		return
	if t.guide and t.bag.get(t.guide,0)>0 and not w.has("split") and not w.has("wedge") and id!="plasma" and not (w.has("school") and w.family=="Energy"):
		if t.target!=null:p.goal=tanks[t.target]
		if t.guide=="heat" or (p.goal and p.goal.alive):
			p.guide=t.guide
			t.bag[t.guide]-=1
			t.guide=""
			if p.guide=="ballistic":p.v=direction(t.a)*solve(t,p.goal,"ballistic").y*.9
	if t.contact and t.bag.get("trigger",0)>0 and not (w.has("digger") or w.has("hogs") or w.has("wedge") or w.family in ["Energy","Rollers","Tracers"]):
		p.contact=true
		t.bag.trigger-=1
	p.hang=randf()*100<rules.suspend
	if not p.hang:collapse()
	if w.has("wedge"):
		for d in range(4,int(w.radius)+1,4):
			var r=3+d*(.42 if id=="riotblast" else .28)
			disc(Vector2(t.x,t.y-13)+direction(t.a)*d,r*.4 if w.has("dirt") else r,p.hang,w.has("dirt"))
	elif w.family=="Energy":
		var cells=min(t.energy,t.bag.get("battery",0))
		if cells:t.bag.battery-=cells
		if id=="plasma":
			var r=20+12*cells
			disc(Vector2(t.x,t.y),r,p.hang)
			area(pos(t),r,25+13*cells,t,true)
			blasts.append({pos=pos(t),r=r,t=0.,dur=.6,color="c38cff"})
		else:
			var at=p.pos
			var hit=[]
			for d in range(0,180+200*cells,6):
				at+=direction(t.a)*6
				if not Rect2(0,0,1536,864).has_point(at):break
				disc(at,4+cells,p.hang)
				for u in live():
					if u!=t and not hit.has(u.id) and at.distance_to(pos(u))<=18:
						hit.append(u.id)
						if u.kind!="supermag" or not u.shield:damage(u,25+15*cells,t)
			mark([p.pos,at],"ff6262",.45)
	else:shots.append(p)

func advance(p):
	var previous=p.pos
	var w=guns[p.id]
	var before=p.v.y
	if p.rolling:
		var x=p.pos.x
		var d=1 if height(x+2)>height(x-2) else -1
		var nx=x+d*100*D
		if nx<0 or nx>=1536 or height(nx)<=height(x)+.0001:return "rest"
		p.pos=Vector2(nx,height(nx)-2)
		p.v=Vector2(d*100,0)
	else:
		if not p.dig and not p.straight:p.v=p.v*(1-rules.drag*.08*D)+Vector2(wind*7,rules.gravity*4)*D
		if p.guide:
			var goal=p.goal
			if p.guide=="heat":
				goal=null
				for t in tanks:
					if t.alive and t!=p.src and pos(t).distance_to(p.pos)<85:
						goal=t
						break
			if goal:
				var delta=pos(goal)-p.pos
				var speed=max(180,p.v.length())
				if p.guide=="horizontal" and abs(delta.y)<speed*D+2:p.v=Vector2(sign(delta.x)*speed,0)
				elif p.guide=="vertical" and abs(delta.x)<speed*D+2:p.v=Vector2(0,sign(delta.y)*speed)
				elif p.guide in ["heat","lazy"]:p.v=delta.normalized()*speed
				else:speed=0
				if speed:p.straight=true
		if not fields.is_empty():p.v=field_velocity(p.pos,p.v)
		p.pos+=p.v*D
	p.age+=D
	var side=p.pos.x<0 or p.pos.x>=1536
	var top=p.pos.y<0 and p.wall in ["concrete","bounce","spring","padded"]
	if side or top:
		if p.wall=="wrap":p.pos.x=fposmod(p.pos.x,1536)
		elif p.wall=="concrete":
			p.pos.y=max(0,p.pos.y)
			return "wall"
		elif p.wall in ["padded","bounce","spring"]:
			var factor=1.22 if p.wall=="spring" else (.65 if p.wall=="padded" else 1)
			if side:
				p.pos.x=clamp(p.pos.x,0,1535)
				p.v.x*=-factor
			if top:
				p.pos.y=0
				p.v.y=abs(p.v.y)*factor
			p.bank=true
		elif p.pos.x< -60 or p.pos.x>1596:return "lost"
	for t in tanks:
		if not t.alive or (t==p.src and p.age<.3):continue
		var dx=p.pos-pos(t)
		var r=dx.length()
		# Reserve a single reflection immediately, even in a simultaneous volley.
		if t!=p.src and t.get("mirror",false) and r<=29 and dx.dot(p.v)<0:
			t.mirror=false
			p.v=p.v.bounce(dx.normalized())
			p.pos=pos(t)+dx.normalized()*32
			p.rolling=false
			p.dig=0
			p.guide=""
			sound.emit("split",1)
			return ""
		if t!=p.src and t.shield and not p.dig:
			if r<70 and t.kind in ["mag","supermag"]:p.v.y-=1200*D
			if r<=27 and dx.dot(p.v)<0:
				p.hit=t
				return "shield"
		if r<17:return "tank"
	if p.dig:return "dig"
	if not p.rolling and solid(p.pos):
		if not p.contact and rules.tunneling=="on" and not w.has("digger") and not w.has("hogs") and (not w.has("split") or p.child) and not w.has("bounces") and not w.family in ["Rollers","Tracers"]:
			if p.depth<0:p.depth=min(24,p.v.length()/35)
			p.depth-=previous.distance_to(p.pos)
			p.v*=.88
			if p.depth>.1 and p.v.length()>8:return ""
		return "ground"
	if p.pos.y>884 or p.age>25:return "lost"
	if before<0 and p.v.y>=0 and w.has("split") and not p.child:return "split"
	return ""

func impact(p,event):
	var w=guns[p.id]
	var at=p.pos
	if event=="split":
		for i in int(w.split):
			var child=p.duplicate()
			child.child=true
			child.v.x+=(i-(w.split-1)/2)*75
			child.age=1
			child.trail=[]
			shots.append(child)
		sound.emit("split",1)
		return
	if event=="lost":
		if p.dig and not p.hang:collapse()
		return
	if event!="dig":p.src.impact=at.x
	if event=="shield":
		var t=p.hit
		if w.get("effect","")=="dispel":
			spell_impact(p,w)
			return
		if t.kind in ["force","supermag"] or w.family=="Rollers":
			var n=(at-pos(t)).normalized()
			p.v=p.v.bounce(n)
			p.pos=pos(t)+n*29
			p.rolling=false
			shots.append(p)
		# Magical shields spend charge in proportion to the spell they stop.
		var cost=max(16,w.damage) if w.has("school") else 4
		damage(t,min(cost,t.shield),p.src)
	elif event=="dig":
		disc(at,w.radius if w.has("digger") else 5,true)
		p.dig-=p.v.length()*D
		if p.dig>0 and at.y<864:shots.append(p)
		else:
			if w.has("hogs"):blast(at,p.id,p.src,1,p.hang)
			if not p.hang:collapse()
	elif w.has("hogs") or w.has("digger"):
		if event=="ground":
			var n=int(w.get("hogs",1))
			for i in n:
				var child=p.duplicate()
				child.v=p.v.normalized().rotated((i-(n-1)*.5)*.55)*140
				child.dig=w.get("digger",78)
				child.trail=[]
				shots.append(child)
		elif w.has("hogs"):blast(at,p.id,p.src,1,p.hang)
		if p.dig and not p.hang:collapse()
	elif w.family=="Tracers":
		if p.id=="smoke":mark(p.trail,p.src.color,INF)
	elif w.family=="Rollers" and event=="ground":
		p.rolling=true
		p.pos.y=height(at.x)-2
		shots.append(p)
	elif w.family=="Fire" or p.id=="liquiddirt":pool(p)
	elif p.id=="disrupter":collapse()
	elif p.id=="funky":
		for i in 6:pending.append([i*.14,at+Vector2(randf_range(-70,70),randf_range(-35,30)),p.id,p.src,.85,1.0])
	elif w.has("field") or w.has("chain") or w.has("effect"):
		spell_impact(p,w)
	elif not w.has("split") or p.child or w.has("school"):
		blast(at,p.id,p.src,1+p.hops*.25,p.hang)
		if p.hops<w.get("bounces",0) and event=="ground":
			p.hops+=1
			p.v=Vector2(p.v.x*.8,-abs(p.v.y)*.6-120)
			p.pos.y=height(at.x)-4
			sound.emit("bounce",1)
			shots.append(p)

func solve(_t,_u,_style):
	return Vector2.ZERO
