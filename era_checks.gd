extends RefCounted
# Run inside the packaged suite. Use isolated sessions so these checks never
# write to the player's save file or depend on frame timing.
static func run(game):
	var sim=preload("res://campaign.gd").new()
	sim.defaults()
	sim.rules.merge({era="Fantasy",rounds=100,order="round-robin",terrain="flat",windMode="none",scoring="greedy"},true)
	sim.players.resize(2)
	sim.players[1].type="human"
	sim.begin(sim.players)
	var t=sim.tanks[0]
	var ok=sim.phase=="aim" and t.bag.size()==5 and t.bag.fork==2 and t.bag.mirror==1 and t.bag.wall==1 and t.bag.frost==1
	ok=ok and sim.guns.size()==33 and sim.gear.size()==15 and sim.worth(t)==0 and not sim.available("nuke")
	for theme in sim.era.themes:
		var bg=load("res://scenery/"+theme.art+".png")
		ok=ok and bg!=null and bg.get_width()>=1280
	sim.trade(t,"fork",false)
	ok=ok and t.money==0 and t.bag.fork==2
	t.money=30000
	for level in 5:
		sim.rules.arms=level
		for id in sim.catalog:
			ok=ok and sim.available(id)==(id!="bolt" and sim.catalog[id].level<=level)
	sim.trade(t,"fork",true)
	sim.trade(t,"fork",true)
	var before=sim.worth(t)
	t.weapon="fork"
	for i in 3:
		sim.launch(t)
		if i<2:ok=ok and sim.worth(t)==before
	ok=ok and sim.paid(t,"fork")==1 and t.free_casts.fork==0 and sim.worth(t)==before-480
	sim.start_round()
	ok=ok and t.bag.fork==3 and sim.paid(t,"fork")==1
	var saved=bytes_to_var(var_to_bytes([sim.rules,sim.tanks,1,0,sim.market,sim.demand,sim.keys]))
	var old_rules=game.rules
	game.restore_campaign(saved)
	ok=ok and game.era.basic=="bolt" and game.paid(game.tanks[0],"fork")==1
	game.start_round()
	ok=ok and game.tanks[0].bag.fork==3
	var legacy=old_rules.duplicate()
	legacy.erase("era")
	sim.rules=legacy
	sim.rules.startingCash=5000
	sim.begin(sim.players)
	for u in sim.tanks:u.erase("free_casts")
	game.restore_campaign([legacy,sim.tanks,0,0,{}, {},game.keys])
	ok=ok and game.rules.era=="Modern" and game.tanks[0].bag.has("baby") and not game.catalog.has("bolt")
	game.rules=old_rules
	game.menu()
	print("Era opening, tiers, paid stock, Greedy, save and legacy load ",ok)
	sim.rules=old_rules.duplicate()
	sim.rules.merge({era="Fantasy",startingCash=1000000,rounds=100,order="round-robin",terrain="flat",windMode="none"},true)
	sim.players.resize(2)
	sim.begin(sim.players)
	var coverage=exercise_catalog(sim)
	var mechanics=check_effects(sim)
	sim.free()
	return ok and coverage and mechanics

static func exercise_catalog(sim):
	var t=sim.tanks[0]
	var count=0
	for id in sim.catalog:
		if not sim.available(id):continue
		var before=t.money
		sim.trade(t,id,true)
		if t.money!=before-sim.price(id) or sim.paid(t,id)!=sim.quantity(id):return false
		sim.trade(t,id,false)
		if sim.paid(t,id)!=0:return false
		sim.trade(t,id,true)
		count+=1
	var stock=t.bag.duplicate()
	var resolved=0
	for format in ["sequential","volley","simultaneous"]:
		sim.rules.format=format
		for id in sim.guns:
			t.bag=stock.duplicate()
			t.free_casts={}
			sim.start_round()
			sim.ground.fill(520)
			t.x=480
			t.y=520
			t.a=35
			t.p=300
			t.weapon=id
			var target=sim.tanks[1]
			target.x=680
			target.y=520
			sim.fire(t)
			if format=="volley":
				target.a=60
				target.p=100
				sim.fire(target)
			for tick in 4200:
				sim.step()
				if sim.phase in ["aim","roundOver"] and sim.shots.is_empty() and sim.pending.is_empty():break
			if sim.shots.is_empty() and sim.pending.is_empty() and sim.phase in ["aim","roundOver"]:resolved+=1
			else:printerr("Unresolved spell ",id," in ",format)
	sim.rules.format="sequential"
	t.bag=stock
	t.free_casts={}
	print("Fantasy purchased and sold ",count," resolved across three formats ",resolved)
	return count==47 and resolved==99 and check_equipment(sim)

static func check_equipment(sim):
	var t=sim.tanks[0]
	var ok=true
	sim.start_round()
	for id in sim.gear:
		var item=sim.gear[id]
		var before=t.bag[id]
		match item.family:
			"Shields":
				sim.equip(t,"shield",id)
				ok=ok and t.shield==item.strength and t.bag[id]==before-1
			"Guidance":
				sim.equip(t,"target",1)
				sim.equip(t,"guidance",id)
				sim.launch(t)
				ok=ok and sim.shots.back().guide==id and t.bag[id]==before-1
	sim.phase="shop"
	sim.equip(t,"shield","shield")
	sim.start_round()
	ok=ok and t.shield==sim.gear.shield.strength
	t.health=85
	sim.equip(t,"battery",true)
	ok=ok and t.health==95
	sim.equip(t,"trigger",true)
	sim.launch(t)
	ok=ok and sim.shots.back().contact
	sim.shots.clear()
	sim.ground.fill(520)
	t.y=520
	ok=ok and sim.drive(t,1) and t.bag.fuel==99
	t.y-=80
	sim.phase="settle"
	sim.step()
	ok=ok and t.chute and t.bag.parachute==sim.quantity("parachute")-1
	t.auto_shield=""
	print("Fantasy equipment, guidance, movement and fall protection ",ok)
	return ok

static func check_effects(sim):
	sim.start_round()
	sim.ground.fill(520)
	var t=sim.tanks[0]
	var u=sim.tanks[1]
	t.x=480
	t.y=520
	u.x=680
	u.y=520
	t.weapon="wall"
	sim.impact(sim.shot(t,0,400),"ground")
	var ok=sim.ground[480]==520 and sim.ground[520]<520
	sim.ground.fill(520)
	t.weapon="fork"
	sim.impact(sim.shot(t,45,400),"split")
	ok=ok and sim.shots.size()==3
	sim.shots.clear()
	t.weapon="frost"
	var snow=sim.shot(t,45,400)
	snow.pos=Vector2(580,520)
	sim.impact(snow,"ground")
	ok=ok and sim.field_velocity(Vector2(580,500),Vector2(200,0)).x<200
	u.weapon="mirror"
	sim.launch(u)
	t.weapon="bolt"
	for i in 2:
		var p=sim.shot(t,0,400)
		p.pos=sim.pos(u)-Vector2(27,0)
		sim.advance(p)
		ok=ok and (p.v.x<0 if i==0 else p.v.x>0) and not u.mirror
	sim.rules.format="simultaneous"
	sim.start_round()
	t.weapon="mirror"
	sim.fire(t)
	ok=ok and t.mirror and not sim.eligible(t) and sim.fields.is_empty()
	for i in 90:sim.step()
	ok=ok and sim.eligible(t)
	print("Wall clearance, split, frost, one reflection, recovery and reset ",ok)
	return ok
