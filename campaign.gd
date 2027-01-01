extends "res://world.gd"
var players=[]
var shopper=0
var keys=[KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_SLASH,KEY_SPACE]
var online=false
var mine=-1
var peer
var mg
var moving=false
var speed=1
var held={}
var drive_clock=0.
var last_aim=0.
var humans=[]
signal dealer
signal hud_change

func default_rules():
	var preset={}
	for k in db.RULES:
		var d=db.RULES[k]
		preset[k]=d.value if d.has("value") else d.choices[0]
	return preset

func defaults():
	db.RULES.era={label="Era",choices=eras.keys()}
	rules=default_rules()
	for c in "ADWSQEJLIKOUZXCVBNRTYFGHMP1234567890,.;'[]\\-=`":keys.append(c.unicode_at(0))
	keys.append_array([KEY_ENTER,KEY_SHIFT,KEY_CTRL,KEY_KP_0,KEY_KP_1,KEY_KP_2,KEY_KP_3,KEY_KP_4,KEY_KP_5,KEY_KP_6,KEY_KP_7,KEY_KP_8,KEY_KP_9])
	for i in 4:add_player()

func add_player():
	var i=players.size()
	var colors=db.TEAM_COLORS.filter(func(c):return not players.any(func(p):return p.color==c.hex))
	players.append({name="You" if i==0 else db.DEFAULT_NAMES[i],color=colors[0].hex,type="human" if not i else "ai",difficulty=["medium","easy","medium","hard"][min(i,3)],team=i%2})

func begin(roster):
	select_era()
	speed=1
	number=0
	market={}
	demand={}
	tanks=[]
	for player in roster:
		var t=player.duplicate()
		t.merge({id=tanks.size(),score=0,kills=0,wins=0,money=rules.startingCash,bag={},free_casts={},auto_shield="",threshold=5,chute_on=true,alive=true,x=0,y=0,a=60,p=500,weapon=era.basic,shield=0,health=100,voice=0,fall=false,chute=false,rp=0,plan=null,serial=0,busy=false,locked=false,guide="",target=null,kind="",energy=1,contact=false})
		t.bag[era.basic]=999999
		t.persona=db.PERSONAS.pick_random() if t.get("difficulty")=="unknown" else t.get("difficulty")
		tanks.append(t)
	humans=tanks.filter(func(t):return t.type=="human")
	if not online:shop()

func price(id):
	return round(catalog[id].price*market.get(id,100)/100.)*((rules.rounds-number) if id=="autodefense" else 1)

func quantity(id):
	return 100 if id=="fuel" else catalog[id].bundle

func available(id):
	if id==era.basic or not catalog.has(id) or catalog[id].level>rules.arms:return false
	if (id=="trigger" and rules.tunneling=="off") or (id=="disrupter" and not rules.suspend):return false
	return rules.format!="simultaneous" or (catalog[id].family!="Guidance" and not id in ["trigger","fuel"])

func cash(t,n):
	t.money=max(0,t.money+n)
	if rules.teams=="corporate":
		for u in tanks:
			if u.team==t.team:u.money=t.money

func trade(t,id,buy):
	if not available(id):return
	if online:
		send({t="buy" if buy else "sell",id=id})
		return
	var qty=quantity(id)
	var own=t.bag.get(id,0)
	if buy and (price(id)>t.money or (id=="autodefense" and own)):return
	if not buy and paid(t,id)<qty:return
	cash(t,-price(id) if buy else floor(price(id)*.8))
	t.bag[id]=own+(qty if buy else -qty)
	demand[id]=demand.get(id,0)+(1 if buy else -1)
	if t.type=="human":sound.emit("buy",1)

func worth(t):
	var v=t.money
	for id in t.bag:
		if id!=era.basic and catalog.has(id):v+=floor(paid(t,id)*price(id)*.8/quantity(id))
	return v

func ranks():
	var list=tanks.duplicate()
	list.sort_custom(func(a,b):
		if rules.scoring=="greedy" and worth(a)!=worth(b):return worth(a)>worth(b)
		return a.score>b.score if a.score!=b.score else a.kills>b.kills)
	return list

func shop():
	shopper=0
	phase="shop"
	if rules.computersBuy=="on":
		for t in tanks:
			if t.type=="human":continue
			var pref=era.preferences.get(t.difficulty,era.preferences.normal)
			for id in pref+era.extras.pick_random()+era.supplies:trade(t,id,true)
			if era.unit=="siege" and rules.format=="simultaneous" and t.bag.get("autodefense",0):
				for id in ["force","shield","mag"]:
					if t.bag.get(id,0):
						equip(t,"shield",id)
						break
	if humans.is_empty() or (number==0 and rules.startingCash==0):start_round()
	else:dealer.emit()

func equip(t,id,v):
	if online:
		send({t="equip",id=id,value=v})
		return
	match id:
		"shield":
			if phase=="shop":t.auto_shield=v
			elif v and t.bag.get(v,0)>0:
				t.kind=v
				t.shield=gear[v].strength
				t.bag[v]-=1
			elif not v:
				t.shield=0
				t.kind=""
		"parachute":t.chute_on=v
		"threshold":t.threshold=v
		"energy":t.energy=v
		"trigger":t.contact=v
		"target":t.target=v
		"guidance":t.guide=v
		"battery":
			if t.health<100 and t.bag.get("battery",0)>0:
				t.health=min(100,t.health+10)
				t.bag.battery-=1

func start_round():
	if rules.market=="on" and (number or rules.startingCash):
		for id in catalog:
			var n=demand.get(id,-1)
			market[id]=clamp(market.get(id,100)+(n if n else -1)*3,50,250)
	demand={}
	number+=1
	betrayed=false
	count=0
	clock=0.
	shots=[]
	blasts=[]
	pending=[]
	marks=[]
	hazard=["clear","lightning","meteors"].pick_random() if rules.environment=="random" else rules.environment
	wall=db.RULES.walls.choices.slice(0,6).pick_random() if rules.walls in ["random","erratic"] else rules.walls
	terrain(rules.terrain)
	sky=randi_range(0,era.themes.size()-1)
	fields.clear()
	wind=0 if rules.windMode=="none" else roundi(randf_range(-10,10))
	var places=range(tanks.size())
	places.shuffle()
	var span=1368./tanks.size()
	phase="aim"
	for t in tanks:
		var x=roundi(84+span*(places.pop_back()+.5+randf_range(-.25,.25)))
		var h=0.
		for i in range(x-16,x+17):h+=ground[i]/33.
		for i in range(x-26,x+27):ground[i]=lerp(h,float(ground[i]),max(0.,(abs(x-i)-16)/11.))
		refill(t)
		t.merge({x=x,y=h,mirror=false,recovery=0.,health=100,shield=0,kind="",alive=true,fall=false,chute=false,weapon=era.basic,rp=0,a=55. if x<768 else 125.,p=500.,energy=1,target=null,impact=null,locked=false,contact=false,guide="",plan=null,timer=0.,attacker=-1,focus=1.,enemy=-1,voice=0.,walk=0,walked=false,bracket=null},true)
		if t.bag.get("autodefense",0) and t.bag.get(t.auto_shield,0):equip(t,"shield",t.auto_shield)
	order=[]
	next(true)
	hud_change.emit()

func next(open=false):
	moving=false
	resume=false
	if not open:
		count+=1
		if rules.windMode=="changing":wind=clamp(wind+randi_range(-2,2),-10,10)
	order=order.filter(func(i):return tanks[i].alive)
	if order.is_empty() or rules.format=="volley":
		if rules.order=="round-robin":
			order=[]
			var first=number-1 if open else turn+1
			for offset in tanks.size():
				var id=(first+offset)%tanks.size()
				if tanks[id].alive:order.append(id)
		else:
			order=ranks().filter(func(t):return t.alive).map(func(t):return t.id)
			if rules.order=="random":order.shuffle()
			if rules.order=="losers-first":order.reverse()
			# A shuffle or score change can put the last shooter first again.
			if not open and rules.format=="sequential" and order.size()>1 and order[0]==turn:
				var other=randi_range(1,order.size()-1) if rules.order=="random" else 1
				order[0]=order[other]
				order[other]=turn
	if order.is_empty():return
	turn=order.pop_front()
	if rules.format=="simultaneous" and humans.size():turn=humans[0].id
	for t in tanks:
		t.locked=false
		t.walked=false
		if not t.bag.get(t.weapon,0):t.weapon=era.basic
	phase="aim"
	sound.emit("turn",1)

func done():
	var living=live()
	if living.size()<=1 or count>=30*tanks.size():return true
	if rules.teams!="none" and not betrayed and living.all(func(t):return t.team==living[0].team):
		if rules.teams!="vicious":return true
		betrayed=true
		for t in living:t.plan=null
	return false

func end():
	var credited=[]
	var living=live()
	for t in tanks:
		if t.alive and (living.size()==1 or (rules.teams!="none" and not betrayed and living.all(func(u):return u.team==t.team))):
			t.wins+=1
			award(t,150)
		if rules.teams!="corporate" or not credited.has(t.team):
			cash(t,floor(t.money*rules.interest/100.))
			credited.append(t.team)
		t.plan=null
	for t in tanks:cash(t,1500+max(0,t.rp)*15)
	phase="roundOver"
	sound.emit("win",1)
	finished.emit()

func eligible(t):
	if phase!="aim" or not t.alive or t.locked or t.fall:return false
	if online:return t.id==mine and not t.busy and (rules.format!="sequential" or turn==mine)
	if rules.format!="simultaneous":return turn==t.id
	return t.get("recovery",0)<=0 and not shots.any(func(p):return p.src==t) and not pending.any(func(p):return p[3]==t)

func fire(t):
	if not eligible(t) or (not online and rules.format=="simultaneous" and done()):return
	if online:
		send({t="fire",serial=t.serial,round=number,a=t.a,p=t.p,w=t.weapon})
		t.busy=true
		return
	moving=false
	resume=false
	if rules.format=="volley":
		t.locked=true
		for u in live():
			if not u.locked:
				turn=u.id
				return
		for u in live():launch(u)
		phase="flight"
	else:
		if rules.format=="simultaneous":count+=1
		else:phase="flight"
		launch(t)

func cycle(t,d):
	if not eligible(t):return
	var list=guns.keys().filter(func(k):return t.bag.get(k,0)>0)
	t.weapon=list[posmod(list.find(t.weapon)+d,list.size())]

func send(msg):
	if mg:
		msg.round=number
		if mine>=0 and mine<tanks.size():msg.serial=tanks[mine].serial
		mg.send(msg)
		return
	if peer and peer.get_ready_state()==WebSocketPeer.STATE_OPEN:peer.send_text(JSON.stringify(msg))

# Fast scalar integration for shot search. The live projectile handles secondary effects.
func test_arc(t,u,a:float,power:float,style:String)->float:
	var dir=direction(a)
	var origin=muzzle(t,dir)
	var x:float=origin.x
	var y:float=origin.y
	var vx:float=dir.x*power*.9
	var vy:float=dir.y*power*.9
	var drag:float=1-rules.drag*.08*D
	var grav:float=rules.gravity*4*D
	var push:float=0 if t.type=="ai" and t.difficulty=="easy" else wind*7*D
	var tx:float=u.x
	var ballistic=style=="ballistic"
	var ty:float=u.y if ballistic else u.y-9
	var bounced=false
	var depth=-1.
	var tunnel=rules.tunneling=="on"
	var others=PackedVector2Array()
	var shields=[]
	var spent={}
	var hit=false
	var target_hit=false
	for actor in tanks:
		if actor.alive and actor.id!=t.id and actor.shield>0:shields.append(actor)
		if actor.alive and actor.id!=u.id and actor.id!=t.id:others.append(pos(actor))
	var factor:float={"spring":1.22,"padded":.65,"bounce":1.}.get(wall,0.)
	for i in 1440:
		vx=vx*drag+push
		vy=vy*drag+grav
		if not fields.is_empty():
			var velocity=field_velocity(Vector2(x,y),Vector2(vx,vy),i*D)
			vx=velocity.x
			vy=velocity.y
		var last_x=x
		var last_y=y
		x+=vx*D
		y+=vy*D
		if x<0 or x>=1536 or y<0:
			if factor:
				if x<0 or x>=1536:
					x=clampf(x,0,1535)
					vx*=-factor
				if y<0:
					y=0
					vy=absf(vy)*factor
				bounced=true
			elif wall=="concrete":
				y=maxf(0,y)
				hit=true
				break
			elif wall=="wrap":x=fposmod(x,1536)
			elif x< -60 or x>1596:break
		var reflected=false
		for actor in shields:
			if absf(actor.x-x)>=70 or actor.shield<=spent.get(actor.id,0):continue
			var dx:float=x-actor.x
			var dy:float=y-actor.y+9
			var r2=dx*dx+dy*dy
			if r2<4900 and actor.kind in ["mag","supermag"]:vy-=1200*D
			var dot=dx*vx+dy*vy
			if r2<=729 and dot<0:
				if actor.kind in ["force","supermag"]:
					var divisor=maxf(1,r2)
					vx-=2*dot*dx/divisor
					vy-=2*dot*dy/divisor
					x=actor.x+29*dx/sqrt(divisor)
					y=actor.y-9+29*dy/sqrt(divisor)
					spent[actor.id]=spent.get(actor.id,0)+4
					reflected=true
				else:
					hit=true
					target_hit=actor.id==u.id
				break
		if reflected:continue
		if hit:break
		if absf(x-tx)<17 and (x-tx)**2+(y-u.y+9)**2<289:
			hit=true
			target_hit=true
			break
		for point in others:
			if absf(point.x-x)<17 and Vector2(x,y).distance_squared_to(point)<289:
				hit=true
				break
		if i>=35 and absf(x-t.x)<17 and Vector2(x,y).distance_squared_to(pos(t))<289:hit=true
		if hit:break
		if x>=0 and x<1536 and y>=ground[int(x)] and solid(Vector2(x,y)):
			if not tunnel:
				hit=true
				break
			var speed_now=sqrt(vx*vx+vy*vy)
			if depth<0:depth=min(24,speed_now/35)
			depth-=sqrt((x-last_x)**2+(y-last_y)**2)
			vx*=.88
			vy*=.88
			if depth<=.1 or speed_now*.88<=8:
				hit=true
				break
		if y>884:break
	var distance=sqrt((x-tx)**2+(y-ty)**2)
	if ballistic:return distance
	if not hit:return 1e6
	if style=="bank" and not bounced:return 1e5
	if target_hit:return 0.
	if style!="coarse" and (x-t.x)**2+(y-t.y)**2<2025:distance+=2000
	return distance

func solve(t,u,style):
	var best=Vector3(45,600,INF)
	var right=u.x>t.x
	var angles=[]
	if style=="ballistic":angles=[t.a]
	elif style=="direct":
		for j in 9:angles.append(clamp(rad_to_deg(atan2(t.y-u.y,abs(u.x-t.x)))+2*j,0,90))
	else:
		for j in 22:angles.append(12+3.5*j)
		for j in 11:angles.append(86-7*j)
		if style=="bank":angles=angles.map(func(a):return 180-a)+angles
	for ang in angles:
		var a=ang if right or style=="ballistic" else 180-ang
		for power in (range(0,1001,5) if style=="ballistic" else range(120,1001,30)):
			var err=test_arc(t,u,a,power,style)
			if err<best.z:best=Vector3(a,power,err)
			if err==0:return best
	if style!="ballistic":
		var initial=best
		for da in range(-6,7):
			for dp in range(-30,31,4):
				var a=initial.x+da*.5
				var power=clamp(initial.y+dp,50,1000)
				var err=test_arc(t,u,a,power,style)
				if err<best.z:best=Vector3(a,power,err)
				if err==0:return best
	return best

func plan_drive(t,u,foes):
	var nearest=INF
	for e in foes:nearest=min(nearest,abs(e.x-t.x))
	var choice=0
	var best=INF
	var base=INF
	for d in [0,-1,1]:
		var probe=t.duplicate(true)
		var steps=0
		for i in (20 if d else 0):
			if not drive(probe,d,true):break
			steps+=1
		var err=INF
		if nearest<150:
			var clearance=INF
			for e in foes:clearance=min(clearance,pos(probe).distance_to(pos(e)))
			err=-clearance
		else:
			for a in range(15,166,15):
				for power in range(150,1001,100):
					err=min(err,test_arc(probe,u,a,power,"coarse"))
					if not err:break
				if not err:break
		if d==0:base=err
		if err<best:
			best=err
			choice=steps*d
	return 0 if nearest>=150 and base-best<10 else choice

func priority(t,u):
	return (150 if u.id==t.attacker else 0)+100-u.health+min(100,u.score/10.)

func bot(t):
	var profile=db.DIFFICULTY.get(t.difficulty,db.DIFFICULTY.medium)
	if t.plan==null:
		var foes=live().filter(func(u):return u!=t and not allied(t,u))
		if foes.is_empty():return
		var u=tanks[t.enemy] if t.enemy>=0 and foes.has(tanks[t.enemy]) else foes.pick_random()
		var ai=t.persona
		if ai=="cyborg":
			for e in foes:
				if priority(t,e)>priority(t,u):u=e
		if not t.walked:
			t.walked=true
			if t.bag.get("fuel",0)>0:
				t.enemy=u.id
				t.walk=plan_drive(t,u,foes)
		if t.walk:
			t.timer+=D
			if t.timer>=.05:
				t.timer=0.
				if drive(t,sign(t.walk)):t.walk-=sign(t.walk)
				else:t.walk=0
			return
		if t.health<=90:equip(t,"battery",true)
		if not t.shield and rules.format!="simultaneous":
			for id in ["supermag","heavy","force","shield","mag"]:
				if t.bag.get(id,0):
					equip(t,"shield",id)
					break
		var bank=wall in ["bounce","spring","padded"]
		var sol
		if ai=="moron":sol=Vector3(randf()*180,randf_range(50,1000),80)
		elif ai=="tosser":
			var d=sign(u.x-t.x)
			if t.bracket==null or t.bracket.id!=u.id:
				sol=Vector3(50 if d>0 else 130,randf_range(240,840),55)
			else:
				var miss=(u.x-t.impact)*d if t.impact!=null else 0.
				sol=Vector3(t.bracket.angle,clamp(t.bracket.power+miss*.38,50,1000),abs(miss))
			t.bracket={id=u.id,angle=sol.x,power=sol.y}
		elif ai in ["shooter","poolshark","chooser"]:
			sol=solve(t,u,"bank" if ai=="poolshark" and bank else "direct")
			if ai=="chooser" and sol.z>=17:
				sol=solve(t,u,"")
				if bank and sol.z>=17:
					var other=solve(t,u,"bank")
					if other.z<sol.z:sol=other
		else:sol=solve(t,u,"")
		t.focus=max(.15,t.focus*(1-profile.learn)) if t.enemy==u.id else 1.
		t.enemy=u.id
		var spread=t.focus*(.04 if ai in ["cyborg","spoiler"] else 1)
		t.plan=Vector3(clamp(sol.x+randfn(0,1)*profile.aimErr*spread,0,180),clamp(sol.y*(1+randfn(0,1)*profile.powErr*spread),50,1000),profile.think*randf_range(.7,1.3))
		t.weapon=era.basic
		var owned=guns.keys().filter(func(k):return guns[k].damage and t.bag.get(k,0)>0)
		var safe=owned.filter(func(k):return abs(t.x-u.x)>guns[k].radius+30)
		if t.difficulty=="easy":
			if randf()<.4:t.weapon=owned.pick_random()
		elif not profile.smartWeapons:
			if safe.size() and randf()<.6:t.weapon=safe.back()
		else:
			var best=-INF
			for id in safe:
				var w=guns[id]
				if abs(t.x-u.x)<w.radius+35:continue
				var need=u.health+u.shield
				var dmg=min(w.damage*(1.6 if w.has("split") else 1),need)
				var value=dmg*10-w.price/400.+(200 if dmg>=need else 0)
				if value>best:
					best=value
					t.weapon=id
			if sol.z>25 and t.bag.get("babynuke",0) and abs(t.x-u.x)>120:t.weapon="babynuke"
		if era.unit=="siege":siege_tactics(t,u,sol)
		if solid(Vector2(t.x,t.y-13)):
			for id in era.excavate:
				if t.bag.get(id,0):
					t.weapon=id
					break
	t.timer+=D
	t.a=move_toward(t.a,t.plan.x,70*D)
	t.p=move_toward(t.p,t.plan.y,500*D)
	if t.timer>=t.plan.z and abs(t.a-t.plan.x)<.01 and abs(t.p-t.plan.y)<.5:fire(t)

func siege_tactics(t,u,sol):
	if u.shield and t.bag.get("unravel",0) and not u.mirror:
		t.weapon="unravel"
	elif t.health<48 and t.bag.get("mend",0):
		t.weapon="mend"
	elif not t.mirror and t.bag.get("mirror",0) and (t.health<65 or sol.z>50):
		t.weapon="mirror"
	elif t.health<55 and t.bag.get("wall",0) and abs(t.x-u.x)>190:
		t.weapon="wall"
		t.plan.x=62 if t.x<u.x else 118
		t.plan.y=clamp(sqrt(rules.gravity*4*78)/.9,80,650)
	elif not fields.size() and sol.z>30 and t.bag.get("frost",0):
		t.weapon="frost"
	elif u.mirror:
		t.weapon=era.basic

func step():
	if not phase in ["aim","flight","settle"]:return
	var sim=rules.format=="simultaneous"
	if sim or phase=="flight":
		for f in fields:f.life-=D
		while fields.size() and fields[0].life<=0:fields.pop_front()
	if sim:
		for t in tanks:t.recovery=maxf(0,t.recovery-D)
	clock+=D
	for t in tanks:t.voice-=D
	for b in blasts:b.t+=D
	blasts=blasts.filter(func(b):return b.t<b.dur)
	for m in marks:m.life-=D
	marks=marks.filter(func(m):return m.life>0)
	for p in pending.duplicate():
		p[0]-=D
		if p[0]<=0:
			pending.erase(p)
			blast(p[1],p[2],p[3],p[4],false,p[5])
	if hazard!="clear" and clock>=8:
		clock=0.
		var x=randi_range(0,1535)
		var meteor=hazard=="meteors"
		var at=Vector2(x,height(x))
		mark([Vector2(x+(-100 if meteor else 12),0),Vector2(x-8,at.y/2),at],"ff9966" if meteor else "bbddff",.6)
		if rules.hostile=="on":
			blast(at,era.explosion if meteor else era.basic,null)
			if phase=="aim" and not sim:
				resume=true
				phase="settle"
				settle=0.
	if phase=="aim":
		if done():
			if not sim:
				phase="settle"
				settle=0.
		else:
			for t in tanks:
				if eligible(t):
					if sim:
						while t.health<=90 and t.bag.get("battery",0)>0:equip(t,"battery",true)
					if t.type=="ai":bot(t)
					if not sim:break
	if phase=="flight" or sim:
		var hits=[]
		for p in shots:
			var event=advance(p)
			if roundi(p.age*120)%2==0:
				p.trail.append(p.pos)
				if p.trail.size()>120 and p.id!="smoke":p.trail.pop_front()
			if event:hits.append([p,event])
		for pair in hits:
			shots.erase(pair[0])
			impact(pair[0],pair[1])
		if shots.is_empty() and not sim:
			phase="settle"
			settle=0.
	if phase!="settle" and not sim:return
	settle+=D
	var busy=pending.size()>0 or blasts.any(func(b):return b.t<b.dur*.7)
	for t in tanks:
		var y=rest(t.x,t.y)
		if y>t.y+.5:
			if not t.fall:
				t.fall=true
				t.start=t.y
				t.vy=0.
				if t.alive and t.chute_on and t.bag.get("parachute",0)>0 and (y-t.y-18)*.6>=t.threshold:
					t.bag.parachute-=1
					t.chute=true
			t.vy=70 if t.chute else t.vy+4*rules.gravity*D
			t.y=min(y,t.y+t.vy*D)
			busy=true
		elif t.fall:
			t.fall=false
			if not t.chute and t.y-t.start>18:damage(t,round((t.y-t.start-18)*.6),null)
			t.chute=false
			sound.emit("land",1)
		if t.alive and t.y>=862:damage(t,1000,null)
	if busy or pending.size() or shots.size() or (not sim and settle<=.45):return
	if done():end()
	elif not sim:
		if resume and tanks[turn].alive:
			resume=false
			phase="aim"
		else:next()
