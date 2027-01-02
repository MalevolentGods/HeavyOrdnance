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
	if not g.widgets.has("multiplayer_menu"):g.mg_menu()
	var view=g.widgets.multiplayer_menu
	view.set_invite(host.room.code)
	view.join_button.pressed.emit()

func open_exit(g,caption):
	var hud=g.widgets.hud
	g.press(KEY_ESCAPE)
	hud.overlay.get_child(0).get_node(caption).pressed.emit()
	var p=hud.overlay.get_child(0)
	check(hud.popup_kind=="leave" and p.get_node("Confirm").get_child(0).text==caption,caption+" confirmation")
	if g.visible:check(p.get_node("Cancel").has_focus(),"Cancel has initial focus")
	return p

# Run with TEST_EXIT=1 to end the first match through the pause menu.
func exit_match():
	var watcher=client("Watcher")
	join(watcher)
	await wait_for(func():return watcher.screen=="battle" and watcher.mine==-1,"watch match")
	for entry in [[guest,"Leave match","leave"],[host,"End session","end"],[watcher,"Stop watching","spectator"]]:
		var g=entry[0]
		for c in clients:c.visible=c==g
		var hud=g.widgets.hud
		var p=open_exit(g,entry[1])
		await capture("mg-exit-"+entry[2])
		g.press(KEY_SPACE)
		check(g.shots.is_empty() and hud.popup_kind=="leave","confirmation blocks firing")
		for button in ["Cancel","Close","Escape"]:
			if button=="Escape":g.press(KEY_ESCAPE)
			else:p.get_node(button).pressed.emit()
			check(hud.popup_kind=="pause" and not g.mg.closing,button+" returns to menu")
			hud.overlay.get_child(0).get_node("Resume").pressed.emit()
			check(not hud.overlay,"resume after cancel")
			if button!="Escape":p=open_exit(g,entry[1])
	var previous=guest.my_id
	open_exit(guest,"Leave match").get_node("Confirm").pressed.emit()
	await wait_for(func():return not guest.mg and not authority.members.has(previous),"commander leaves")
	check(not authority.reservations.has(previous) and authority.tanks[1].type=="ai","confirmed exit transfers control to AI")
	check(guest.screen=="online" and not guest.widgets.multiplayer_menu.rejoining,"no ticket after deliberate exit")
	open_exit(watcher,"Stop watching")
	open_exit(host,"End session").get_node("Confirm").pressed.emit()
	await wait_for(func():return not host.mg and not watcher.mg,"end session closes all clients")
	check(host.screen=="online" and watcher.screen=="online","session end clears spectator dialog")
	quit(1 if errors else 0)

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
	check(host.widgets.lobby.vote.disabled,"one commander waits for an opponent")
	OS.set_environment("MG_CONNECT_URL",host.Session.Link.ORIGIN)
	guest=client("Vega")
	check(guest.screen=="online" and not guest.mg and not guest.mg_grant,"guest launcher opens invite screen")
	join(guest)
	await wait_for(func():return guest.screen=="room" and host.room.members.size()==2,"guest invite")
	host.send({t="settings",settings={rounds=1,startingCash=50000,order="round-robin",terrain="flat",windMode="none"}})
	guest.chat_line.text="Ready when you are."
	guest.widgets.lobby.find_child("Send",true,false).pressed.emit()
	await wait_for(func():return guest.room.settings.startingCash==50000 and host.chat_log.get_parsed_text().contains("Ready when"),"settings and chat")
	var lobby=host.widgets.lobby
	check(lobby.host and not guest.widgets.lobby.add_bot,"host controls")
	lobby.add_bot.pressed.emit()
	lobby.overlay.get_child(0).get_node("Medium").pressed.emit()
	await wait_for(func():return guest.room.bots.size()==1,"add bot")
	host.chat_line.text="Unsent draft"
	guest.widgets.lobby.vote.pressed.emit()
	await wait_for(func():return lobby.ready_count==1 and guest.ready_vote,"guest ready")
	check(lobby.voters==2 and host.chat_line.text=="Unsent draft","bot excluded and draft preserved")
	guest.widgets.lobby.vote.pressed.emit()
	await wait_for(func():return lobby.ready_count==0,"withdraw vote")
	lobby.find_child("Remove *",true,false).pressed.emit()
	await wait_for(func():return guest.room.bots.is_empty(),"remove bot")
	lobby.find_child("Settings",true,false).pressed.emit()
	await capture("mg-settings")
	host.widgets.settings.leave()
	await capture("mg-room")
	if OS.has_environment("TEST_FULL"):
		await full_room()
		return
	for format in ["sequential","volley","simultaneous"]:
		if host.room.settings.format!=format:host.send({t="settings",settings={format=format}})
		await wait_for(func():return guest.room.settings.format==format,"configured "+format)
		guest.widgets.lobby.vote.pressed.emit()
		await wait_for(func():return host.room.members[1].vote,"vote")
		host.widgets.lobby.vote.pressed.emit()
		await wait_for(func():return guest.screen=="shop" and host.screen=="shop","dealer")
		for g in [host,guest]:
			g.widgets.dealer.rows.nuke.button.pressed.emit()
			g.widgets.dealer.buy.pressed.emit()
		await wait_for(func():return guest.tanks[guest.mine].bag.has("nuke") and host.tanks[0].bag.has("nuke"),"purchase")
		var store=guest.widgets.dealer
		check(store.selected=="nuke" and store.owned.text=="1" and store.balance.text=="$38,000","confirmed stock and balance")
		if format=="sequential":
			store.sell.pressed.emit()
			await wait_for(func():return store.sell.disabled and store.balance.text=="$47,600","sale")
			store.buy.pressed.emit()
			await wait_for(func():return store.owned.text=="1","repurchase")
			store.filter_button.pressed.emit()
			store.overlay.get_child(0).get_node("Supplies").pressed.emit()
			store.rows.autodefense.button.pressed.emit()
			store.buy.pressed.emit()
			await wait_for(func():return store.prepare.visible and store.buy.disabled,"unique Auto Defense")
			store.prepare.pressed.emit()
			store.defense_panel.get_node("More").pressed.emit()
			await wait_for(func():return store.defense_panel.get_node("Threshold").text=="6","remote defense setting")
			store.cancel()
		for id in ["battery","parachute"]:
			host.widgets.dealer.rows[id].button.pressed.emit()
			host.widgets.dealer.buy.pressed.emit()
			await wait_for(func():return host.tanks[0].bag.get(id,0)>0,"buy "+id)
		host.widgets.dealer.ready_button.pressed.emit()
		var waiting=host.widgets.waiting
		check(waiting.host and not waiting.watching and not waiting.countdown,"host waiting without a server clock")
		if format=="sequential":
			host.press(KEY_T)
			host.chat_line.text_submitted.emit("Good luck!")
			await wait_for(func():return guest.messages[-1].text=="Good luck!" and host.chat_log.get_parsed_text().contains("Good luck!"),"waiting room chat")
			await capture("mg-waiting")
			host.chat_line.text="Watch out"
			host.press(KEY_ESCAPE)
			host.press(KEY_ESCAPE)
			check(waiting.overlay!=null,"host confirmation after leaving chat")
			host.press(KEY_ESCAPE)
			check(not waiting.overlay and host.chat_line.text=="Watch out","cancel keeps draft")
		guest.widgets.dealer.ready_button.pressed.emit()
		await wait_for(func():return guest.screen=="battle" and host.screen=="battle" and guest.deadline>0,"battle and timers")
		if OS.has_environment("TEST_EXIT"):
			await exit_match()
			return
		var hud=host.widgets.hud
		if format=="sequential":check(hud.draft=="Watch out","waiting draft carried into battle")
		check(hud.timer.visible and hud.dock.visible and hud.simultaneous==(format=="simultaneous"),"HUD controls and timer "+format)
		hud.open_equipment()
		hud.overlay.find_child("All equipment",true,false).pressed.emit()
		var equipment=host.widgets.equipment
		check(equipment.labels.time.visible and equipment.labels.online.visible,"equipment deadline")
		for i in 3:equipment.fields.energy.button.get_node("More").pressed.emit()
		equipment.fields.threshold.button.get_node("More").pressed.emit()
		await wait_for(func():return guest.tanks[0].energy==4 and guest.tanks[0].threshold==6 and equipment.fields.energy.label.text=="4","replicated equipment")
		host.press(KEY_ESCAPE)
		check(host.screen=="battle" and hud==host.widgets.hud,"resume online HUD")
		if format=="sequential":
			# The preceding lobby message is subject to the same chat rate limit.
			await wait_for(func():return Time.get_ticks_msec()-authority.chat_time.get(int(guest.my_id),-500)>=400,"battle chat ready")
			guest.press(KEY_T)
			guest.chat_line.text_submitted.emit("Watch the wind!")
			await wait_for(func():return hud.unread.visible,"battle message indicator")
			host.press(KEY_T)
			check(not hud.unread.visible and host.chat_log.get_parsed_text().contains("Watch the wind!"),"battle chat")
			host.chat_line.text="Draft"
			host.press(KEY_SPACE)
			host.press(KEY_ESCAPE)
			host.press(KEY_T)
			check(host.chat_line.text=="Draft" and host.phase=="aim","chat keeps draft and blocks fire")
			for g in [guest,host]:g.press(KEY_ESCAPE)
			await capture("mg-battle")
			var watcher=client("Watcher")
			join(watcher)
			await wait_for(func():return watcher.screen=="battle" and watcher.mine==-1,"spectate")
			check(watcher.widgets.hud.mode=="watch" and not watcher.widgets.hud.dock.visible and watcher.widgets.hud.repair.disabled,"spectator HUD")
			watcher.send({t="fire",a=90,p=1,w="baby",serial=0})
			guest.mg.finish("Test interruption")
			await wait_for(func():return authority.tanks[1].type=="ai","autopilot")
			check(guest.widgets.multiplayer_menu.rejoining,"saved invite offers rejoin")
			join(guest)
			await wait_for(func():return guest.screen=="battle" and guest.mine==1 and authority.tanks[1].type=="human","reclaim")
			open_exit(watcher,"Stop watching").get_node("Confirm").pressed.emit()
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
					g.widgets.hud.fire.pressed.emit()
			await create_timer(.08).timeout
		await wait_for(func():return guest.screen=="score" and host.screen=="score" and guest.room.stage=="lobby","standings "+format)
		check(guest.tanks[0].score==host.tanks[0].score and guest.ground==host.ground,"identical results and terrain")
		check(guest.mg_leaders.size()==2 and guest.leaders.is_empty(),"separate scores")
		for g in [host,guest]:g.widgets.results.primary.pressed.emit()
	await fantasy()
	print("Transport bytes ",host.mg.link.bytes_sent," max queue ",host.mg.link.max_queue)
	var invite=host.room.code
	host.mg.link.socket.close()
	await wait_for(func():return host.mg.link.retry>0,"signaling interrupted")
	guest.send({t="chat",text="Still connected"})
	await wait_for(func():return host.chat_log.get_parsed_text().contains("Still connected"),"chat without signaling")
	await wait_for(func():return host.network_status=="Invites online" and host.room.code==invite,"same invite restored")
	for g in [host,guest]:g.send({t="vote",on=true})
	await wait_for(func():return guest.screen=="shop" and host.screen=="shop","new campaign")
	var previous=guest.my_id
	host.widgets.dealer.exit_button.pressed.emit()
	var prompt=host.widgets.dealer.overlay.get_child(0)
	check(prompt.get_node("Confirm").get_child(0).text=="End session","dealer host exit")
	prompt.get_node("Close").pressed.emit()
	guest.widgets.dealer.exit_button.pressed.emit()
	var guest_prompt=guest.widgets.dealer.overlay.get_child(0)
	check(guest_prompt.get_node("Confirm").get_child(0).text=="Leave match","dealer guest exit")
	guest_prompt.get_node("Confirm").pressed.emit()
	await wait_for(func():return not guest.mg and not authority.members.has(previous),"deliberate leave releases seat")
	check(not authority.reservations.has(previous) and authority.tanks[1].type=="ai","AI keeps abandoned tank")
	join(guest)
	await wait_for(func():return guest.widgets.has("waiting") and guest.widgets.waiting.watching and guest.mine==-1,"old ticket cannot reclaim after leaving")
	host.hide()
	guest.show()
	await capture("mg-waiting-spectator")
	guest.widgets.waiting.exit_button.pressed.emit()
	var spectator_prompt=guest.widgets.waiting.overlay.get_child(0)
	check(spectator_prompt.has_node("Close") and spectator_prompt.get_node("Confirm").get_child(0).text=="Stop watching","spectator leave confirmation")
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
	check(not host.widgets.lobby.add_bot and host.widgets.lobby.voters==8,"full roster counts eight human voters")
	for g in clients:g.send({t="vote",on=true})
	var initial=host.mg.link.bytes_sent
	var started=Time.get_ticks_msec()
	for n in [1,2]:
		await wait_for(func():return clients.all(func(g):return g.screen=="shop"),"full dealer",20)
		for g in clients:
			g.widgets.dealer.rows.nuke.button.pressed.emit()
			g.widgets.dealer.buy.pressed.emit()
		await wait_for(func():return clients.all(func(g):return g.tanks[g.mine].bag.get("nuke",0)>0),"all purchases")
		for g in clients:g.widgets.dealer.ready_button.pressed.emit()
		await wait_for(func():return clients.all(func(g):return g.screen=="battle" and g.number==n),"all in battle")
		var stop=Time.get_ticks_msec()+65000
		while authority.stage=="battle" and Time.get_ticks_msec()<stop:
			for g in clients:
				var tank=g.tanks[g.mine]
				if g.eligible(tank):
					tank.a=90
					tank.p=1
					tank.weapon="nuke" if tank.bag.get("nuke",0)>0 else "baby"
					g.widgets.hud.fire.pressed.emit()
			await create_timer(.1).timeout
		await wait_for(func():return clients.all(func(g):return g.screen=="score"),"all scores")
		check(clients.all(func(g):return g.ground==host.ground and g.tanks.map(func(t):return t.score)==host.tanks.map(func(t):return t.score)),"all terrain and scores")
	var elapsed=(Time.get_ticks_msec()-started)*.001
	print("Seconds ",elapsed," bytes per guest per second ",(host.mg.link.bytes_sent-initial)/elapsed/7," peak queue ",host.mg.link.max_queue)
	host.mg.leave()
	await wait_for(func():return clients.all(func(g):return not g.mg),"full room closed")
	quit(1 if errors else 0)

func fantasy():
	guest.send({t="vote",on=true})
	await wait_for(func():return host.room.members[1].vote,"guest ready before era change")
	host.widgets.lobby.era_button.pressed.emit()
	host.widgets.lobby.overlay.get_child(0).get_node("Fantasy").pressed.emit()
	await wait_for(func():return guest.room.settings.era=="Fantasy" and not guest.ready_vote,"host switches era and clears votes")
	await capture("mg-fantasy-lobby")
	host.send({t="settings",settings={rounds=2,format="sequential",startingCash=0,arms=2,terrain="flat",windMode="none",order="round-robin"}})
	await wait_for(func():return guest.room.settings.rounds==2 and guest.room.settings.startingCash==0,"fantasy rules")
	for g in [host,guest]:g.send({t="vote",on=true})
	await wait_for(func():return guest.screen=="battle" and host.screen=="battle","skip first merchant")
	await capture("mg-fantasy-opening")
	check(guest.sky==host.sky and guest.tanks[0].bag.fork==2 and not guest.tanks[0].bag.has("baby"),"shared theme and starter inventory")
	host.send({t="fire",w="nuke",a=90,p=10})
	host.send({t="fire",w="frost",a=80,p=120})
	await wait_for(func():return guest.fields.size()==1 and host.fields.size()==1,"host accepts only fantasy cast")
	var dx=abs(host.fields[0].x-guest.fields[0].x)
	var dy=abs(host.fields[0].y-guest.fields[0].y)
	print("Field coordinate difference ",dx,", ",dy)
	check(dx<.001 and dy<.001 and guest.fields[0].kind=="frost" and guest.tanks[0].bag.frost==0,"field and consumed cast replicated")
	await capture("mg-fantasy-frost")
	guest.mg.finish("Test interruption")
	await wait_for(func():return authority.tanks[1].type=="ai","fantasy bot takeover")
	join(guest)
	await wait_for(func():return guest.screen=="battle" and guest.mine==1 and guest.fields.size()==1,"rejoin with active field")
	check(guest.tanks[0].bag.frost==0 and guest.tanks[0].free_casts.frost==0,"rejoin does not refill")
	# End the duel deterministically after exercising real casts and reconnect.
	authority.damage(authority.tanks[1],100,authority.tanks[0])
	await wait_for(func():return guest.screen=="score" and host.screen=="score","intermission results")
	check(not guest.widgets.results.primary and not host.widgets.results.primary,"server controls intermission")
	await wait_for(func():return guest.screen=="shop" and host.screen=="shop","second round merchant",14)
	var before=host.tanks[0].money
	check(host.widgets.dealer.sell.disabled and host.widgets.dealer.owned.text=="0","free casts excluded from sale")
	host.send({t="sell",id="fork"})
	host.send({t="buy",id="meteor"})
	host.widgets.dealer.buy.pressed.emit()
	await wait_for(func():return guest.paid(guest.tanks[0],"fork")==1,"only legal purchases accepted")
	check(guest.tanks[0].money==before-600,"no cash from free stock")
	host.widgets.dealer.ready_button.pressed.emit()
	check(host.widgets.waiting.shown_round==2,"waiting for the second fantasy round")
	await capture("mg-waiting-fantasy")
	guest.widgets.dealer.ready_button.pressed.emit()
	await wait_for(func():return guest.screen=="battle" and host.screen=="battle" and guest.number==2,"round two")
	check(guest.tanks[0].bag.fork==3 and guest.tanks[0].bag.frost==1 and guest.fields.is_empty(),"paid stock plus one refill")
	authority.damage(authority.tanks[0],100,authority.tanks[1])
	await wait_for(func():return guest.screen=="score" and host.screen=="score" and guest.room.stage=="lobby","fantasy standings")
	check(guest.worth(guest.tanks[0])==host.worth(host.tanks[0]),"matching fantasy wealth")
	for g in [host,guest]:g.widgets.results.primary.pressed.emit()
	for format in ["volley","simultaneous"]:
		host.send({t="settings",settings={rounds=1,format=format,arms=4,startingCash=50000}})
		await wait_for(func():return guest.room.settings.format==format,"fantasy "+format)
		for g in [host,guest]:g.send({t="vote",on=true})
		await wait_for(func():return guest.screen=="shop" and host.screen=="shop","fantasy equipment")
		host.widgets.dealer.rows.battery.button.pressed.emit()
		host.widgets.dealer.buy.pressed.emit()
		await wait_for(func():return guest.tanks[0].bag.get("battery")==10,"life crystals")
		for g in [host,guest]:g.widgets.dealer.ready_button.pressed.emit()
		await wait_for(func():return guest.screen=="battle" and host.screen=="battle","fight "+format)
		host.equipment(host.tanks[host.mine])
		check(host.widgets.equipment.labels.units.text=="Crystals","fantasy equipment")
		host.send({t="fire",w="mirror",a=50,p=300})
		guest.send({t="fire",w="wall",a=60,p=210})
		await wait_for(func():return guest.tanks[0].mirror and host.tanks[1].bag.wall==0 and authority.shots.is_empty(),"simultaneous wards and terrain")
		check(host.screen=="battle" and not host.widgets.has("equipment"),"turn change dismisses equipment")
		authority.damage(authority.tanks[1],100,authority.tanks[0])
		await wait_for(func():return guest.screen=="score" and host.screen=="score" and guest.room.stage=="lobby","fantasy standings "+format)
		check(host.ground==guest.ground and host.tanks[0].score==guest.tanks[0].score,"fantasy terrain and score match")
		for g in [host,guest]:g.widgets.results.primary.pressed.emit()
	host.send({t="settings",settings={era="Modern",startingCash=50000,arms=4}})
	await wait_for(func():return guest.room.settings.era=="Modern","change era after campaign")
