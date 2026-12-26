extends SceneTree
# Run via tests/mg_multiplayer.sh with disposable local service credentials.
class Client extends "res://main.gd":
	var saves={}
	func new_session():
		var s=Session.new()
		s.link.origin=OS.get_environment("TEST_SERVICE")
		s.link.relay_only=OS.has_environment("TEST_RELAY")
		return s
	func write_save(path,v):saves[path]=v.duplicate(true) if v is Array or v is Dictionary else v
	func read_save(path,fallback):return saves.get(path,fallback)


var clients=[]
var host
var guest
var authority
var errors=0

func _initialize():
	call_deferred("run")

func client(commander):
	var g=Client.new()
	root.add_child(g)
	g.nickname=commander
	g.muted=true
	g.music_enabled=false
	g.update_music()
	g.music.volume_db=-80
	g.visible=clients.is_empty()
	clients.append(g)
	return g

func wait_for(condition,what,timeout=10):
	var end=Time.get_ticks_msec()+timeout*1000
	while not condition.call():
		if Time.get_ticks_msec()>end:
			printerr("TIMEOUT ",what," ",clients.map(func(g):return [g.screen,g.network_status,g.phase]))
			quit(1)
			await create_timer(10).timeout
		await process_frame
	print("PASS ",what)

func capture(file):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.build/"+file+".png")

func check(ok,what):
	if not ok:
		errors+=1
		printerr("FAILED ",what)
	else:print("PASS ",what)

func join(g):
	g.mg_code=host.room.code
	g.start_mg(false)

func run():
	host=client("Atlas")
	host.mg_menu()
	await capture("mg-join")
	OS.set_environment("MG_CONNECT_URL",host.Session.Link.ORIGIN)
	OS.set_environment("MG_CONNECT_GRANT",OS.get_environment("TEST_HOST_GRANT"))
	OS.unset_environment("TEST_HOST_GRANT")
	host.mg_launch()
	check(not OS.has_environment("MG_CONNECT_GRANT") and not OS.has_environment("MG_CONNECT_URL"),"launcher grant consumed")
	await wait_for(func():return host.screen=="room","private lobby")
	authority=host.mg.authority
	OS.set_environment("MG_CONNECT_URL",host.Session.Link.ORIGIN)
	guest=client("Vega")
	check(guest.screen=="online" and not guest.mg and not guest.mg_grant,"guest launcher opens invite screen")
	join(guest)
	await wait_for(func():return guest.screen=="room" and host.room.members.size()==2,"guest invite")
	host.send({t="settings",settings={rounds=1,startingCash=50000,order="round-robin",terrain="flat",windMode="none"}})
	guest.send({t="chat",text="Ready when you are."})
	await wait_for(func():return guest.room.settings.startingCash==50000 and host.chat_log.text.contains("Ready when"),"settings and chat")
	host.settings_menu()
	await capture("mg-settings")
	host.room_menu()
	await capture("mg-room")
	if OS.has_environment("TEST_FULL"):
		await full_room()
		return
	for format in ["sequential","volley","simultaneous"]:
		if host.room.settings.format!=format:host.send({t="settings",settings={format=format}})
		await wait_for(func():return guest.room.settings.format==format,"configured "+format)
		guest.send({t="vote",on=true})
		await wait_for(func():return host.room.members[1].vote,"vote")
		host.send({t="vote",on=true})
		await wait_for(func():return guest.screen=="shop" and host.screen=="shop","dealer")
		for g in [host,guest]:g.trade(g.tanks[g.mine],"nuke",true)
		await wait_for(func():return guest.tanks[guest.mine].bag.has("nuke") and host.tanks[0].bag.has("nuke"),"purchase")
		for g in [host,guest]:g.send({t="shopDone"})
		await wait_for(func():return guest.screen=="battle" and host.screen=="battle" and guest.deadline>0,"battle and timers")
		host.equip(host.tanks[0],"energy",4)
		await wait_for(func():return guest.tanks[0].energy==4,"equipment")
		if format=="sequential":
			await capture("mg-battle")
			var watcher=client("Watcher")
			join(watcher)
			await wait_for(func():return watcher.screen=="battle" and watcher.mine==-1,"spectate")
			watcher.send({t="fire",a=90,p=1,w="baby",serial=0})
			guest.mg.finish("Test interruption")
			await wait_for(func():return authority.tanks[1].type=="ai","autopilot")
			join(guest)
			await wait_for(func():return guest.screen=="battle" and guest.mine==1 and authority.tanks[1].type=="human","reclaim")
			watcher.mg.leave()
			await wait_for(func():return authority.members.size()==2 and not watcher.mg,"spectator leaving")
		var stop=Time.get_ticks_msec()+35000
		while authority.stage!="lobby" and Time.get_ticks_msec()<stop:
			for g in [host,guest]:
				if g.screen!="battle":continue
				var tank=g.tanks[g.mine]
				if g.eligible(tank):
					tank.a=90
					tank.p=1
					tank.weapon="nuke" if tank.bag.get("nuke",0)>0 else "baby"
					g.fire(tank)
			await create_timer(.08).timeout
		await wait_for(func():return guest.screen=="score" and host.screen=="score" and guest.room.stage=="lobby","standings "+format)
		check(guest.tanks[0].score==host.tanks[0].score and guest.ground==host.ground,"identical results and terrain")
		check(guest.mg_leaders.size()==2 and guest.leaders.is_empty(),"separate scores")
		for g in [host,guest]:g.return_lobby()
	print("Transport bytes ",host.mg.link.bytes_sent," max queue ",host.mg.link.max_queue)
	var invite=host.room.code
	host.mg.link.socket.close()
	await wait_for(func():return host.mg.link.retry>0,"signaling interrupted")
	guest.send({t="chat",text="Still connected"})
	await wait_for(func():return host.chat_log.text.contains("Still connected"),"chat without signaling")
	await wait_for(func():return host.network_status=="Invites online" and host.room.code==invite,"same invite restored")
	for g in [host,guest]:g.send({t="vote",on=true})
	await wait_for(func():return guest.screen=="shop" and host.screen=="shop","new campaign")
	var previous=guest.my_id
	guest.mg.leave()
	await wait_for(func():return not guest.mg and not authority.members.has(previous),"deliberate leave releases seat")
	check(not authority.reservations.has(previous) and authority.tanks[1].type=="ai","AI keeps abandoned tank")
	join(guest)
	await wait_for(func():return guest.screen=="waiting" and guest.mine==-1,"old ticket cannot reclaim after leaving")
	host.mg.finish("Simulated host loss")
	await wait_for(func():return not guest.mg and not host.mg,"host loss ends session")
	quit(1 if errors else 0)

func full_room():
	for i in 6:
		var g=client("Player "+str(i+3))
		join(g)
		await wait_for(func():return g.screen=="room","guest "+str(i+3),30)
	var extra=client("Overflow")
	join(extra)
	await wait_for(func():return not extra.mg and extra.network_status.contains("full"),"ninth person rejected")
	clients.pop_back()
	extra.queue_free()
	host.send({t="settings",settings={format="simultaneous",rounds=2,teams="standard",computersBuy="off"}})
	for i in 3:host.send({t="addBot",difficulty="medium"})
	await wait_for(func():return clients.all(func(g):return g.room.bots.size()==2),"ten tanks")
	for g in clients:g.send({t="vote",on=true})
	var initial=host.mg.link.bytes_sent
	var started=Time.get_ticks_msec()
	for n in [1,2]:
		await wait_for(func():return clients.all(func(g):return g.screen=="shop"),"full dealer",20)
		for g in clients:g.trade(g.tanks[g.mine],"nuke",true)
		await wait_for(func():return clients.all(func(g):return g.tanks[g.mine].bag.get("nuke",0)>0),"all purchases")
		for g in clients:g.send({t="shopDone"})
		await wait_for(func():return clients.all(func(g):return g.screen=="battle" and g.number==n),"all in battle")
		var stop=Time.get_ticks_msec()+65000
		while authority.stage=="battle" and Time.get_ticks_msec()<stop:
			for g in clients:
				var tank=g.tanks[g.mine]
				if g.eligible(tank):
					tank.a=90
					tank.p=1
					tank.weapon="nuke" if tank.bag.get("nuke",0)>0 else "baby"
					g.fire(tank)
			await create_timer(.1).timeout
		await wait_for(func():return clients.all(func(g):return g.screen=="score"),"all scores")
		check(clients.all(func(g):return g.ground==host.ground and g.tanks.map(func(t):return t.score)==host.tanks.map(func(t):return t.score)),"all terrain and scores")
	var elapsed=(Time.get_ticks_msec()-started)*.001
	print("Seconds ",elapsed," bytes per guest per second ",(host.mg.link.bytes_sent-initial)/elapsed/7," peak queue ",host.mg.link.max_queue)
	host.mg.leave()
	await wait_for(func():return clients.all(func(g):return not g.mg),"full room closed")
	quit(1 if errors else 0)
