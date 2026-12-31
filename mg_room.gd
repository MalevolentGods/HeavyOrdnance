extends "res://campaign.gd"
# A separate campaign is the single authority for an MG Connect match.
# Peer IDs come from signaling. Player IDs survive a change of connection.
const Link=preload("res://mg_link.gd")
const HOST="local"
const WINDOW=120000
signal outbound(peer_id,data)
var peers={}
var members={}
var tickets={}
var reservations={}
var bots=[]
var chat=[]
var serial=0
var invite=""
var stage="lobby"
var roster=[]
var owners={}
var bought=[]
var deadlines={}
var ends=0
var events=[]
var last_frame=0
var terrain_hash=0
var sequence={}
var match_id=0
var chat_time={}
var walked_at={}
var next_shot_id=0

func _init():
	defaults()
	rules.turnTime=45
	sound.connect(func(kind,amount):
		if events.size()<64:events.append({type=kind,r=amount}))

func create(code,commander):
	invite=code
	admit(HOST,commander,"")

func broadcast(msg):
	for p in peers.keys():outbound.emit(p,msg)

func reject(p,reason):
	outbound.emit(p,{t="reject",msg=reason})

func admit(p,commander,ticket):
	if peers.has(p):return
	var now=Time.get_ticks_msec()
	var id=tickets.get(ticket,-1)
	if id!=-1 and reservations.get(id,0)>now:
		reservations.erase(id)
		tickets.erase(ticket)
		var tank=tanks[owners[id]]
		tank.type="human"
		tank.plan=null
		tank.walk=0
		tank.serial+=1
		members[id].conn=true
	else:
		if members.size()>=8:
			reject(p,"Room full. A player may be reconnecting.")
			return
		serial+=1
		id=serial
		var title=commander.strip_edges().replace("\n"," ").replace("\r"," ").left(16)
		if title.is_empty():title="Guest "+str(id)
		if members.values().any(func(m):return m.name.to_lower()==title.to_lower()):title=title.left(11)+" "+str(id)
		members[id]={id=id,name=title,team=members.size()%2,color=free_color(),vote=false,conn=true,spectator=stage!="lobby"}
	peers[p]=id
	sequence[p]=0
	var secret=Crypto.new().generate_random_bytes(24).hex_encode()
	tickets[secret]=id
	outbound.emit(p,{t="welcome",protocol=Link.PROTOCOL,id=id,token=secret})
	publish_room()
	if stage!="lobby":
		introduce(p)
		outbound.emit(p,frame(true))
		if stage=="shop":outbound.emit(p,{t="shop",done=bought})
		elif stage=="roundOver":outbound.emit(p,{t="roundOver"})

func free_color():
	for c in db.TEAM_COLORS:
		if not (members.values()+bots).any(func(m):return m.color==c.hex):return c.hex
	return db.TEAM_COLORS[0].hex

func release(id):
	members.erase(id)
	reservations.erase(id)
	chat_time.erase(id)
	var key=tickets.find_key(id)
	if key!=null:tickets.erase(key)

func leave(p,deliberate=false):
	if not peers.has(p):return
	var id=peers[p]
	peers.erase(p)
	sequence.erase(p)
	if stage!="lobby" and owners.has(id):
		var t=tanks[owners[id]]
		t.type="ai"
		t.persona="medium"
		t.difficulty="medium"
		t.plan=null
		t.timer=0.
		t.serial+=1
		if not deliberate:
			members[id].conn=false
			reservations[id]=Time.get_ticks_msec()+WINDOW
	if not reservations.has(id):release(id)
	publish_room()

func publish_room(reset=false):
	var i=0
	for m in members.values():
		if reset:m.vote=false
		if stage=="lobby":m.spectator=i+bots.size()>=10
		i+=1
	broadcast({t="room",name="MG Connect",code=invite,hostId=1,stage=stage,settings=rules,members=members.values(),bots=bots,chat=chat})

func update_rules(changes):
	if not changes is Dictionary:return
	for k in changes:
		if not (k is String or k is StringName):continue
		var v=changes[k]
		if k=="turnTime":
			if v in [0,15,30,45,60,90]:rules.turnTime=int(v)
		elif db.RULES.has(k):
			var spec=db.RULES[k]
			if spec.has("choices"):
				if spec.choices.has(v):rules[k]=v
			elif numeric(v) and v>=spec.min and v<=spec.max:rules[k]=int(v)

func numeric(v):
	return (v is float or v is int) and is_finite(v)

func command(p,m):
	if not peers.has(p):
		if m.t!="hello" or m.get("protocol")!=Link.PROTOCOL:
			reject(p,"Incompatible multiplayer versions. Host: v%s. Update the older game."%ProjectSettings.get_setting("application/config/version","dev"))
		elif m.get("name") is String and m.get("token","") is String:
			admit(p,m.name,m.get("token",""))
		return
	var id=peers[p]
	var player=members[id]
	if not numeric(m.get("seq")) or m.seq!=sequence[p]+1:return
	sequence[p]=m.seq
	if m.t=="leaveRoom":
		leave(p,true)
		return
	if m.t=="chat":
		var now=Time.get_ticks_msec()
		if not m.get("text") is String or now-chat_time.get(id,-500)<400:return
		var text=m.text.strip_edges().replace("\n"," ").replace("\r"," ").left(200)
		if not text:return
		chat_time[id]=now
		var line={t="chat",from=player.name,text=text}
		chat.append(line)
		if chat.size()>60:chat.pop_front()
		broadcast(line)
		return
	if stage!="lobby":
		if owners.has(id) and m.get("matchId")==match_id and m.get("round")==number:
			action(id,tanks[owners[id]],m)
		return
	if m.t=="vote" and not player.spectator and m.get("on") is bool:
		player.vote=m.on
		publish_room()
		var active=members.values().filter(func(u):return not u.spectator)
		if active.size()+bots.size()<2 or not active.all(func(u):return u.vote):return
		if rules.teams!="none" and (active+bots).all(func(u):return u.team==active[0].team):
			broadcast({t="error",msg="Assign tanks to at least two teams."})
			return
		start_match(active)
		return
	if m.t=="color":
		var old=player.color
		player.color=""
		var choices=db.TEAM_COLORS.filter(func(c):return c.hex!=old and not (members.values()+bots).any(func(u):return u.color==c.hex))
		player.color=old if choices.is_empty() else choices.pick_random().hex
	elif m.t=="rename" and m.get("name") is String and m.name.strip_edges():
		var title=m.name.strip_edges().left(16)
		if members.values().any(func(u):return u.id!=id and u.name.to_lower()==title.to_lower()):
			outbound.emit(p,{t="error",msg="Name already in use."})
			return
		player.name=title
	elif p==HOST:
		match m.t:
			"settings":update_rules(m.get("settings"))
			"team":
				if numeric(m.get("team")) and m.team>=0 and m.team<10:
					for u in members.values()+bots:
						if u.id==m.get("id"):u.team=int(m.team)
			"addBot":
				if members.size()+bots.size()>=10 or not m.get("difficulty") in db.DIFFICULTY.keys()+db.PERSONAS+["unknown"]:return
				serial+=1
				bots.append({name="Bot "+str(serial),type="ai",difficulty=m.difficulty,team=(members.size()+bots.size())%2,id=serial,color=free_color()})
			"removeBot":bots=bots.filter(func(bot):return bot.id!=m.get("id"))
			_:return
	else:return
	publish_room(true)

func start_match(active):
	match_id+=1
	owners.clear()
	roster=[]
	for m in active:
		owners[m.id]=roster.size()
		roster.append({name=m.name,team=m.team,color=m.color,type="human",difficulty="medium"})
	for b in bots:
		var bot=b.duplicate()
		bot.erase("id")
		roster.append(bot)
	events.clear()
	deadlines.clear()
	walked_at.clear()
	begin(roster)
	stage="starting"
	publish_room(true)
	for p in peers:introduce(p)
	enter_round()

func introduce(p):
	outbound.emit(p,{t="gameStart",matchId=match_id,settings=rules,tanks=roster,yourTank=owners.get(peers[p])})

func enter_round():
	bought.clear()
	deadlines.clear()
	stage="shop" if phase=="shop" else "battle"
	ends=Time.get_ticks_msec()+45000
	publish_room()
	broadcast(frame(true))
	if stage=="shop":broadcast({t="shop",done=bought})

func valid_equipment(t,k,v):
	match k:
		"shield","guidance":
			if k=="shield" and stage!="shop" and rules.format=="simultaneous":return false
			return v is String and (v=="" or (gear.has(v) and t.bag.get(v,0)>0 and gear[v].family==("Shields" if k=="shield" else "Guidance")))
		"parachute","trigger","battery":return v is bool
		"target":return v==null or (numeric(v) and v==int(v) and v>=0 and v<tanks.size() and v!=t.id)
		"threshold","energy":return numeric(v) and int(v)==v and v>=0 and v<=(100 if k=="threshold" else 9)
	return false

func action(id,t,m):
	var k=m.get("id")
	var v=m.get("value")
	if stage=="shop":
		if id in bought:return
		if m.t=="shopDone":bought.append(id)
		elif m.t in ["buy","sell"] and k is String and catalog.has(k):trade(t,k,m.t=="buy")
		elif m.t=="equip" and k in ["shield","threshold","parachute"] and t.bag.get("autodefense",0)>0 and valid_equipment(t,k,v):equip(t,k,v)
		else:return
		broadcast(frame())
		return
	if stage!="battle" or not eligible(t) or m.get("serial")!=t.serial:return
	match m.t:
		"aim","fire":
			if not numeric(m.get("a")) or not numeric(m.get("p")) or not m.get("w") is String:return
			if not guns.has(m.w) or t.bag.get(m.w,0)<=0:return
			t.a=clamp(m.a,0.,180.)
			t.p=clamp(m.p,0.,1000.)
			t.weapon=m.w
			if m.t=="fire":fire(t)
		"move":
			var now=Time.get_ticks_msec()
			if rules.format!="simultaneous" and m.get("d") in [-1,1] and now-walked_at.get(id,-50)>=40:
				walked_at[id]=now
				drive(t,m.d)
		"equip":
			if valid_equipment(t,k,v):equip(t,k,v)

func eligible(t):
	if rules.format=="volley":return phase=="aim" and t.alive and not t.locked and not t.fall
	return super.eligible(t)

func fire(t):
	if not eligible(t):return
	deadlines.erase(str(t.id))
	t.serial+=1
	super.fire(t)

func tick():
	var now=Time.get_ticks_msec()
	for id in reservations.keys():
		if now>=reservations[id]:
			release(id)
			publish_room()
	if stage=="lobby":return
	if stage=="roundOver":
		if now>=ends:
			shop()
			enter_round()
		return
	if stage=="shop":
		if now>=ends or not peers.values().any(func(id):return owners.has(id) and not id in bought):
			start_round()
			enter_round()
		return
	for t in tanks:
		var k=str(t.id)
		if not rules.turnTime or not eligible(t):deadlines.erase(k)
		elif not deadlines.has(k):deadlines[k]=now+rules.turnTime*1000
		elif now>=deadlines[k]:fire(t)
	step()
	if phase=="roundOver":
		broadcast(frame())
		if number>=rules.rounds:
			broadcast({t="gameOver"})
			stage="lobby"
			for id in reservations.keys():release(id)
			owners.clear()
			publish_room(true)
		else:
			broadcast({t="roundOver"})
			stage="roundOver"
			ends=now+5000
	elif now-last_frame>=48:
		last_frame=now
		broadcast(frame())

# Use the same snapshot fields as the existing custom-server renderer.
func frame(full=false):
	var state={t="snap",round=number,phase=phase,theme=sky,turn=turn,wind=wind,wall=wall,betrayal=betrayed,
		fields=fields,marketPrices=market,ts=Time.get_ticks_msec(),deadlines=deadlines,turnEnds=deadlines.get(str(turn)),
		tanks=[],proj=[],marks=[],blasts=[],ev=events}
	if not full:events=[]
	for t in tanks:
		state.tanks.append({id=t.id,x=t.x,y=t.y,a=t.a,p=t.p,w=t.weapon,h=t.health,sh=t.shield,alive=t.alive,
			falling=t.fall,chute=t.chute,score=t.score,money=t.money,kills=t.kills,wins=t.wins,inv=t.bag,items={},freeCasts=t.free_casts,mirror=t.get("mirror",false),
			team=t.team,committed=t.locked,busy=not eligible(t),serial=t.serial,shieldType=t.kind,energy=t.energy,
			threshold=t.threshold,parachuteOn=t.chute_on,guidance=t.guide,contact=t.contact,targetId=t.target,
			defense=t.auto_shield,auto=t.type=="ai",voice=t.voice,speech=t.get("speech","")})
	if phase=="shop":return state
	var signature=hash([ground,gaps])
	if full or signature!=terrain_hash:
		state.surface=Marshalls.raw_to_base64(ground.to_byte_array())
		state.holes=gaps
		if not full:terrain_hash=signature
	for p in shots:
		if not p.has("net_id"):
			next_shot_id+=1
			p.net_id=next_shot_id
		state.proj.append({id=p.net_id,x=p.pos.x,y=p.pos.y,vx=p.v.x,vy=p.v.y,w=p.id})
	for b in blasts:
		state.blasts.append({x=b.pos.x,y=b.pos.y,t=b.t,r=b.r,dur=b.dur,color=b.color})
	for mark_data in marks:
		var points=[]
		for point in mark_data.points:
			points.append(point.x)
			points.append(point.y)
		state.marks.append({points=points,color=mark_data.color})
	return state
