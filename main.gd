extends "res://menus.gd"
var shot_path=""
var test_path=""
var frames=0
var ticks=0
var start_x=0.
var traveled=0.
var flew=0.
var fired=false
var tested_hud=false
var aimed=false
var mouse_down=null
var dragging=false
var sent_aim=""
var capturing=false
var stress=false
var suite=false

func _enter_tree():
	var args=OS.get_cmdline_args()+OS.get_cmdline_user_args()
	for i in range(args.size()-1):
		if args[i]=="--screenshot":shot_path=args[i+1]
		if args[i]=="--self-test":test_path=args[i+1]
	suite=args.has("--suite")
	stress=args.has("--stress")
	if shot_path or test_path or stress:
		get_window().unfocusable=true
		if OS.has_feature("windows") and shot_path and DisplayServer.get_name()!="headless":
			var handle=DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)
			var command="""Add-Type -Namespace Heavy -Name Window -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr w,IntPtr after,int x,int y,int cx,int cy,uint flags);'; [Heavy.Window]::SetWindowPos([IntPtr]%d,[IntPtr]1,0,0,0,0,19)"""%handle
			OS.execute("powershell.exe",["-NoProfile","-NonInteractive","-Command",command])
		OS.low_processor_usage_mode=false
		Engine.max_fps=60

func _ready():
	defaults()
	if not suite and "--fantasy" in OS.get_cmdline_args()+OS.get_cmdline_user_args():rules.era="Fantasy"
	art()
	seed(187)
	terrain("mountains")
	add_child(demo)
	randomize()
	add_child(ui)
	ui.size=Vector2(1536,864)
	ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	dealer.connect(dealer_menu)
	hud_change.connect(battle)
	finished.connect(score_menu)
	music.stream=preload("res://menu.mp3")
	music.volume_db=-80 if suite or stress or test_path or shot_path else -9
	add_child(music)
	music_enabled=DisplayServer.get_name()!="headless" and read_save(MUSIC_SAVE,true)
	leaders=read_save(BOARD,[])
	mg_leaders=read_save(MG_BOARD,[])
	menu()
	if not (suite or stress or test_path or shot_path):mg_launch()
	if suite:call_deferred("verify_all")
	if stress:
		seed(631)
		for t in players:t.type="ai";t.difficulty="expert"
		rules.rounds=4
		rules.startingCash=50000
		rules.terrain="flat"
		begin(players)

func _exit_tree():
	music.stop()
	if mg:mg.close()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		held.clear()
		pressed_hold=Vector2.ZERO
		mouse_down=null

func _input(e):
	if e is InputEventKey:
		var k=e.keycode
		if not e.pressed:
			held.erase(k)
			return
		if e.echo:return
		if screen=="room" or widgets.has("waiting"):
			var chat_view=widgets.lobby if screen=="room" else widgets.waiting
			if chat_view.room_chat_shortcut(k):get_viewport().set_input_as_handled()
			return
		if screen=="keys":
			if widgets.bindings.shortcut(k):get_viewport().set_input_as_handled()
			return
		if screen=="boards":
			if widgets.boards.shortcut(k):get_viewport().set_input_as_handled()
			return
		if screen=="score":
			if widgets.results.shortcut(k):get_viewport().set_input_as_handled()
			return
		if screen=="equipment":
			if widgets.equipment.shortcut(k):get_viewport().set_input_as_handled()
			return
		if k==KEY_ESCAPE:
			if screen=="battle":
				widgets.hud.cancel()
				get_viewport().set_input_as_handled()
			elif widgets.has("dealer"):
				widgets.dealer.cancel()
				get_viewport().set_input_as_handled()
			elif screen=="settings":
				widgets.settings.cancel()
				get_viewport().set_input_as_handled()
			elif screen=="online" and widgets.has("multiplayer_menu"):
				widgets.multiplayer_menu.cancel()
				get_viewport().set_input_as_handled()
			elif screen=="setup":
				widgets.setup.cancel()
				get_viewport().set_input_as_handled()
			elif widgets.has("browser"):
				widgets.browser.cancel()
				get_viewport().set_input_as_handled()
			return
		if screen!="battle":return
		if widgets.hud.overlay:return
		if online and k==KEY_T:
			widgets.hud.open_chat()
			get_viewport().set_input_as_handled()
			return
		held[k]=true
		var t=tanks[turn]
		if not online and rules.format=="simultaneous":
			var idx=keys.find(k)
			if idx<0 or idx>=humans.size()*6:return
			t=humans[int(idx/6)]
			if not controllable(t):return
			turn=t.id
			if idx%6==4:cycle(t,1)
			if idx%6==5:fire(t)
			return
		if not controllable(t):return
		if k==KEY_F:drive_mode()
		if moving:return
		match k:
			KEY_SPACE,KEY_ENTER:fire(t)
			KEY_E,KEY_TAB:cycle(t,-1 if e.shift_pressed else 1)
			KEY_Q:cycle(t,-1)
			KEY_R:equip(t,"battery",true)
	elif screen=="battle" and not moving and not widgets.hud.overlay:
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
			dragging=false
			mouse_down=e.position if e.pressed and not widgets.hud.blocks_aim(e.position) else null
		if e is InputEventMouseMotion and mouse_down!=null and (dragging or get_viewport().get_screen_transform().basis_xform(e.position-mouse_down).length()>=8):
			dragging=true
			var t=tanks[turn]
			if controllable(t):
				var d=e.position-Vector2(t.x,t.y-13)
				t.a=clamp(rad_to_deg(atan2(max(-d.y,-5),d.x)),0,180)
				t.p=clamp(d.length()*2.2,0,1000)

func axis(a,b):
	return int(held.has(a))-int(held.has(b))

func input_step():
	if screen!="battle" or widgets.hud.overlay:return
	repeat_delay=max(0.,repeat_delay-D)
	var hold=pressed_hold if not repeat_delay else Vector2.ZERO
	if not online and rules.format=="simultaneous":
		for i in humans.size():
			var u=humans[i]
			if controllable(u):
				var j=i*6
				var delta=hold if u.id==turn else Vector2.ZERO
				u.a=clamp(u.a+(axis(keys[j],keys[j+1])+delta.x)*50*D,0,180)
				u.p=clamp(u.p+(axis(keys[j+2],keys[j+3])+delta.y)*320*D,0,1000)
		return
	var t=tanks[turn]
	if not controllable(t):return
	var d=axis(KEY_LEFT,KEY_RIGHT)+hold.x
	var fine=held.has(KEY_SHIFT)
	if moving:
		if not d:drive_clock=0.
		else:drive_clock+=D*20
		if drive_clock>=1:
			drive_clock-=1
			if online:send({t="move",d=-sign(d)})
			elif not drive(t,-sign(d)):
				moving=false
				say("BLOCKED OR OUT OF WIND" if era.unit=="siege" else "BLOCKED OR OUT OF FUEL")
			elif phase=="settle":moving=false
	else:
		t.a=clamp(t.a+d*D*(8 if fine else 50),0,180)
		t.p=clamp(t.p+(axis(KEY_UP,KEY_DOWN)+hold.y)*D*(60 if fine else 320),0,1000)
	if online:
		last_aim+=D
		var aim_key="%.1f|%d|%s"%[t.a,round(t.p),t.weapon]
		if last_aim>.08 and aim_key!=sent_aim:
			sent_aim=aim_key
			send({t="aim",a=t.a,p=t.p,w=t.weapon})
			last_aim=0

func _physics_process(_dt):
	if mg and mg.authority and not mg.closing:mg.authority.tick()
	if test_path:test_run()
	if stress:
		for i in 80:
			if phase=="roundOver":
				print("finished ",rules.format," ",number," turns ",count," survivors ",live().size())
				if number==3:
					get_tree().quit()
					return
				rules.format="volley" if number==1 else "simultaneous"
				shop()
			step()
		return
	if screen=="battle" and not widgets.hud.overlay:
		input_step()
		for i in speed:
			if not online:step()
			if screen!="battle":break

func _process(dt):
	frames+=1
	elapsed+=dt
	lifetime-=dt
	flash=max(0.,flash-dt)
	for a in particles:
		a[0]+=a[1]*dt
		a[1].y+=400*dt
		a[2]-=dt
	particles=particles.filter(func(a):return a[2]>0)
	if mg:mg.poll()
	if peer:poll_net()
	update_hud()
	queue_redraw()
	if shot_path and frames>=120 and not capturing:
		capturing=true
		await RenderingServer.frame_post_draw
		var img=get_viewport().get_texture().get_image()
		var err=img.save_png(shot_path)
		if err:push_error("Screenshot failed "+str(err))
		if not test_path:get_tree().quit(err)

func press(k,down=true):
	var e=InputEventKey.new()
	e.keycode=k
	e.pressed=down
	_input(e)

func test_run():
	ticks+=1
	if ticks==1:
		seed(400)
		rules.startingCash=10000
		rules.terrain="flat"
		rules.windMode="none"
		rules.order="round-robin"
		widgets.title_screen.get_node("Custom Game").pressed.emit()
		widgets.start_button.pressed.emit()
		trade(tanks[0],"fuel",true)
		start_round()
		if era.unit=="siege":cycle(tanks[0],1)
		start_x=tanks[0].x
		press(KEY_F)
		press(KEY_RIGHT)
	if ticks==32:
		press(KEY_RIGHT,false)
		press(KEY_F)
		traveled=tanks[0].x-start_x
		press(KEY_DOWN)
		press(KEY_RIGHT)
	if ticks==68:
		press(KEY_RIGHT,false)
		press(KEY_DOWN,false)
		aimed=tanks[0].p<500
		press(KEY_SPACE)
		fired=shots.size()==1 and (era.unit!="siege" or (shots[0].id=="fork" and tanks[0].free_casts.fork==1))
	if shots.size():flew=max(flew,shots[0].age)
	if screen=="battle" and hud_drawn:
		var hud=widgets.hud
		var labels=hud.labels
		tested_hud=tested_hud or (
			labels.player.text==tanks[turn].name.to_upper() and labels.hp.text.contains("HP")
			and hud.tags.size()==tanks.size() and labels.ammo.text.contains("cast" if era.unit=="siege" else "ammo")
			and labels.round.text=="%d / %d"%[number,rules.rounds] and labels.score.text.contains("pts"))
	if ticks==460:
		var steps=[{step="move",passed=traveled>0,detail="Moved %.1f pixels using %s"%[traveled,gear.fuel.name]},{step="act",passed=aimed and fired and flew>.05,detail="Adjusted power and fired. Tracked %.2f seconds of flight"%flew},{step="hud",passed=tested_hud,detail="Checked HP, ammunition, round and points in battle labels"}]
		var f=FileAccess.open(test_path,FileAccess.WRITE)
		f.store_string(JSON.stringify({version=1,era=rules.era,steps=steps}))
		f.close()
		get_tree().quit(0 if steps.all(func(s):return s.passed) else 1)

func verify_connect():
	var host=Session.Room.new()
	host.create("MG-1234-5678-9ABC-DEF0-1234","Host")
	var outdated=Session.new()
	outdated.waiting["host"]=10000
	outdated._received("host",{t="welcome",protocol=1,id=1.,token="test"})
	var ok=outdated.closed and Session.Link.clean_code(host.invite)=="123456789ABCDEF01234" and Session.Link.clean_code("ABCD")==""
	host.command("old",{t="hello",protocol=1,name="Old"})
	ok=ok and not host.peers.has("old")
	host.command("guest",{t="hello",protocol=Session.Link.PROTOCOL,name="Guest"})
	var ticket=host.tickets.find_key(2)
	host.command("guest",{t="settings",seq=1,settings={rounds=999}})
	ok=ok and host.rules.rounds!=999
	host.command("local",{t="settings",seq=1,settings={format="volley",startingCash=50000}})
	host.command("local",{t="vote",seq=2,on=true})
	host.command("guest",{t="vote",seq=2,on=true})
	var buy={t="buy",id="nuke",seq=3,matchId=1,round=0}
	host.command("guest",buy)
	var cash_left=host.tanks[1].money
	host.command("guest",buy)
	ok=ok and cash_left<50000 and host.tanks[1].money==cash_left
	host.command("local",{t="shopDone",seq=3,matchId=1,round=0})
	host.command("guest",{t="shopDone",seq=4,matchId=1,round=0})
	host.tick()
	var shot={t="fire",seq=5,matchId=1,round=1,serial=0,a=90,p=100,w="baby"}
	host.command("guest",shot)
	ok=ok and host.tanks[1].locked and host.shots.is_empty()
	host.leave("guest")
	ok=ok and host.tanks[1].type=="ai" and host.reservations.has(2)
	host.admit("viewer","Guest","")
	ok=ok and not host.owners.has(host.peers.viewer)
	host.admit("back","Guest",ticket)
	ok=ok and host.peers.back==2 and host.tanks[1].type=="human" and not host.tickets.has(ticket)
	host.leave("back")
	host.reservations[2]=Time.get_ticks_msec()-1
	host.tick()
	ok=ok and not host.members.has(2) and host.tanks[1].type=="ai"
	shot.seq=4
	host.command("local",shot)
	ok=ok and host.shots.size()==2
	host.free()
	print("MG Connect protocol, permissions, inventory, volley and reconnect ",ok)
	return ok

func verify_turn_order():
	var sim=preload("res://campaign.gd").new()
	sim.defaults()
	sim.rules.merge({format="sequential",order="round-robin",startingCash=0,windMode="none"},true)
	sim.begin(sim.players)
	var ok=true
	for round_index in 2:
		if round_index:sim.start_round()
		for i in 8:
			if i:sim.next()
			ok=ok and sim.turn==(round_index+i)%4
	for mode in ["random","round-robin","winners-first","losers-first"]:
		sim.rules.order=mode
		sim.start_round()
		# Eliminate the opener and a player still waiting in the queue.
		sim.tanks[sim.turn].alive=false
		sim.tanks[sim.order[1]].alive=false
		for i in 20:
			var previous=sim.turn
			sim.tanks[previous].score=(-1 if mode=="losers-first" else 1)*(i+1)
			sim.next()
			ok=ok and sim.tanks[sim.turn].alive and sim.turn!=previous
	sim.free()
	print("Sequential turn order and two-player alternation ",ok)
	return ok

func verify_title_menu():
	# Supply both states in memory. The suite must never replace the player's save.
	var prior_rules=rules
	var prior_players=players
	rules=rules.duplicate()
	players=players.slice(0,2,true)
	players[1].type="human"
	rules.merge({era="Fantasy",terrain="flat",rounds=9,startingCash=5000,format="simultaneous"},true)
	show_title([])
	var ok=not widgets.title_screen.has_node("Continue")
	var quick_position=widgets.title_screen.get_node("Quick Play").position
	widgets.title_screen.get_node("Quick Play").pressed.emit()
	ok=ok and screen=="battle" and phase=="aim" and number==1 and not demo.visible
	ok=ok and rules.era=="Modern" and rules.rounds==5 and rules.terrain=="random"
	ok=ok and rules.format=="sequential" and rules.startingCash==0 and humans.size()==1
	ok=ok and tanks.slice(1).map(func(t):return t.difficulty)==["easy","medium","hard"]
	var save=bytes_to_var(var_to_bytes([rules,tanks,2,0,market,demand,keys]))
	press(KEY_ESCAPE)
	ok=ok and widgets.hud.popup_kind=="pause"
	menu()
	show_title(save)
	ok=ok and widgets.title_screen.get_node("Quick Play").position==quick_position
	var resume_button=widgets.title_screen.get_node("Continue")
	ok=ok and resume_button.progress=="ROUND 3 / 5"
	resume_button.pressed.emit()
	ok=ok and screen=="shop" and number==2 and players.size()==4
	menu()
	widgets.title_screen.get_node("Custom Game").pressed.emit()
	ok=ok and screen=="setup" and rules.era=="Fantasy" and rules.rounds==9 and rules.startingCash==5000
	ok=ok and players.size()==2 and players[1].type=="human" and rules.format=="simultaneous"
	settings_menu()
	press(KEY_ESCAPE)
	ok=ok and screen=="setup"
	key_menu()
	press(KEY_ESCAPE)
	ok=ok and screen=="setup"
	press(KEY_ESCAPE)
	var routes={"Leaderboards":"boards","Settings":"settings","Multiplayer":"online"}
	for route in routes:
		widgets.title_screen.get_node(route).pressed.emit()
		ok=ok and screen==routes[route]
		press(KEY_ESCAPE)
		ok=ok and screen=="menu" and demo.visible
	players=prior_players
	rules=prior_rules
	menu()
	print("Main menu, Quick Play, Continue, setup isolation and Back routes ",ok)
	return ok

func verify_custom_game():
	var prior_rules=rules
	var prior_players=players
	rules=default_rules()
	players=[]
	for i in 4:add_player()
	custom_game()
	var setup=widgets.setup
	var ok=setup.rounds.text=="5" and not setup.assign.visible
	setup.show_controls()
	ok=ok and setup.overlay!=null
	press(KEY_ESCAPE)
	setup.rounds.text="9999"
	setup.commit_rounds()
	ok=ok and rules.rounds==1000
	setup.rounds.text="0"
	setup.commit_rounds()
	ok=ok and rules.rounds==1
	for i in 7:setup.add_player()
	ok=ok and players.size()==10 and not setup.add.visible
	var original=players[0].color
	var swap=players[1].color
	setup.rows.get_child(0).get_node("Color").pressed.emit()
	var choices=setup.overlay.get_child(0)
	choices.get_node(db.TEAM_COLORS[1].name).pressed.emit()
	ok=ok and players[0].color==swap and players[1].color==original
	for i in 9:setup.remove_player(0)
	ok=ok and players.size()==2 and not setup.rows.get_child(0).has_node("Remove")
	rules.merge({teams="standard",format="simultaneous",terrain="flat"},true)
	players[1].team=players[0].team
	setup.era_buttons.Fantasy.pressed.emit()
	ok=ok and setup.assign.visible and setup.warning.visible and setup.start.disabled
	setup.start.pressed.emit()
	ok=ok and screen=="setup"
	setup.rows.get_child(1).get_node("Team").pressed.emit()
	setup.overlay.get_child(0).get_node("B").pressed.emit()
	ok=ok and not setup.warning.visible and not setup.start.disabled
	setup.get_node("Controls").pressed.emit()
	ok=ok and screen=="keys" and widgets.bindings.fantasy
	press(KEY_ESCAPE)
	setup=widgets.setup
	ok=ok and screen=="setup" and not setup.overlay
	players[0].type="human"
	players[0].name="  "
	setup.start.pressed.emit()
	ok=ok and screen=="battle" and era.unit=="siege" and tanks.size()==2
	ok=ok and tanks[0].name==db.DEFAULT_NAMES[0] and tanks[1].team==1
	players=prior_players
	rules=prior_rules
	menu()
	print("Custom Game limits, colors, team validation, shortcuts and launch ",ok)
	return ok

func verify_settings():
	var previous=rules
	rules=default_rules()
	rules.era="Fantasy"
	custom_game()
	settings_menu()
	var view=widgets.settings
	var ok=view.fantasy and not view.fields.has("turnTime")
	view.fields.format.input.pressed.emit()
	view.overlay.get_child(0).get_node("Simultaneous").pressed.emit()
	ok=ok and not view.fields.order.control.visible
	view.show_section(1)
	ok=ok and not view.fields.hostile.control.visible
	view.apply_changes({environment="lightning"})
	view.fields.hostile.input.pressed.emit()
	ok=ok and view.fields.hostile.control.visible and rules.hostile=="off"
	view.confirm_reset()
	press(KEY_ESCAPE)
	ok=ok and screen=="settings" and rules.environment=="lightning"
	view.confirm_reset()
	view.reset_section()
	ok=ok and rules.environment=="clear" and rules.hostile=="on" and rules.format=="simultaneous"
	view.show_section(2)
	view.adjust(-1,"gravity")
	ok=ok and rules.gravity==95 and view.fields.tunneling.label.text=="Spell penetration"
	view.show_section(3)
	var cash_field=view.fields.startingCash.input
	cash_field.text="123456"
	view.commit_number("startingCash",cash_field)
	ok=ok and cash_field.text=="$123,456" and rules.startingCash==123456
	view.show_section(4)
	ok=ok and not view.fields.talkChance.control.visible
	view.get_node("Done").pressed.emit()
	ok=ok and screen=="setup" and widgets.setup.assign.visible
	menu()

	# Run the host command queue with an in-memory guest, without signaling.
	var original_id=my_id
	var original_name=nickname
	mg=new_session()
	mg.message.connect(mg_message)
	mg.authority=Session.Room.new()
	var guest=[]
	mg.authority.outbound.connect(func(id,data):
		if id==Session.Room.HOST:mg._outbound(id,data)
		elif data.t=="room":guest.append(data.settings.duplicate()))
	mg.authority.create("MG-1234-5678-9ABC-DEF0-1234","Host")
	var lobby=widgets.lobby
	ok=ok and lobby.vote.disabled and lobby.empty_chat.visible
	mg.authority.admit("guest","Guest","")
	chat_line.text="Draft"
	press(KEY_T)
	ok=ok and chat_line.has_focus() and not lobby.room_chat_shortcut(KEY_T)
	press(KEY_ESCAPE)
	lobby.add_bot.pressed.emit()
	lobby.overlay.get_child(0).get_node("Medium").pressed.emit()
	mg.poll()
	ok=ok and room.bots.size()==1 and lobby.voters==2 and not lobby.vote.disabled
	lobby.vote.pressed.emit()
	mg.poll()
	ok=ok and ready_vote and lobby.ready_count==1 and chat_line.text=="Draft"
	lobby.era_button.pressed.emit()
	lobby.overlay.get_child(0).get_node("Fantasy").pressed.emit()
	mg.poll()
	ok=ok and not ready_vote and lobby.fantasy
	lobby.leave()
	press(KEY_T)
	ok=ok and not chat_line.has_focus() and lobby.overlay.get_child(0).get_node("Cancel").has_focus()
	press(KEY_ESCAPE)
	ok=ok and not lobby.overlay and screen=="room"
	send({t="settings",settings={era="Modern"}})
	mg.poll()
	settings_menu()
	view=widgets.settings
	ok=ok and view.timer_available and not view.fantasy
	view.fields.turnTime.input.pressed.emit()
	view.overlay.get_child(0).get_node("60 seconds").pressed.emit()
	view.adjust(1,"rounds")
	mg.poll()
	ok=ok and guest.back().turnTime==60 and room.settings.rounds==6 and rules.rounds==5
	view.confirm_reset()
	view.reset_section()
	mg.poll()
	ok=ok and guest.back().turnTime==45 and guest.back().rounds==5
	view.leave()
	ok=ok and screen=="room"
	mg.close()
	mg=null
	my_id=original_id
	nickname=original_name
	rules=previous
	menu()
	print("Advanced settings, lobby bots, chat drafts, voting, eras and rule isolation ",ok)
	return ok

func verify_multiplayer_menu():
	var previous_address=address
	var previous_code=mg_code
	mg_menu()
	var view=widgets.multiplayer_menu
	view.set_invite("MG-1234")
	view.join_button.pressed.emit()
	var ok=not mg and view.hint.text.contains("five groups")
	view.saved_code="123456789ABCDEF01234"
	view.set_invite("mg-1234-5678-9abc-def0-1234")
	ok=ok and view.rejoining and view.clear_button.visible
	view.clear_button.pressed.emit()
	ok=ok and not view.rejoining and mg_code.is_empty()
	view.custom.pressed.emit()
	view.server_address.text_changed.emit("missing-scheme")
	connect_game()
	ok=ok and not peer and widgets.net.text.contains("ws://")
	press(KEY_ESCAPE)
	ok=ok and screen=="online" and not view.overlay and not widgets.has("net")
	press(KEY_ESCAPE)
	address=previous_address
	mg_code=previous_code
	ok=ok and screen=="menu"
	print("Multiplayer invite validation, rejoin, clear and custom server dialog ",ok)
	return ok

func verify_server_browser():
	var original_name=nickname
	var original_address=address
	joined=true
	online_menu()
	var view=widgets.browser
	var ok=not view.next_page.visible and view.listing.find_children("*","Button",true,false).is_empty()
	var sample=[]
	for i in 5:
		sample.append({name="Test room",code="TEST",stage="battle" if i==1 else "lobby",players=10 if i>=2 else 3,seats=10,humans=16 if i==3 else 3})
	receive({t="rooms",rooms=sample})
	ok=ok and view.listing.find_children("Join","Button",true,false).size()==1
	ok=ok and view.listing.find_children("Watch","Button",true,false).size()==2
	view.code_input.text="ABC"
	view.join_code()
	ok=ok and view.hint.text.contains("four-letter")
	view.next_page.pressed.emit()
	ok=ok and view.page==1 and view.next_page.disabled
	view.settings.pressed.emit()
	view.commander.text="Draft"
	view.address.text="invalid"
	view.reconnect()
	ok=ok and view.status.text.contains("ws://") and joined
	receive({t="rooms",rooms=[]})
	ok=ok and view.page==0 and view.code_input.text=="ABC" and view.commander.text=="Draft"
	press(KEY_ESCAPE)
	ok=ok and not view.overlay and address==original_address and nickname==original_name
	press(KEY_ESCAPE)
	ok=ok and screen=="menu" and not joined
	print("Custom server browser, seats, paging, drafts and settings ",ok)
	return ok

func verify_dealer():
	var prior_rules=rules
	var prior_players=players
	rules=default_rules()
	rules.startingCash=25000
	players=players.slice(0,2,true)
	players[1].type="human"
	begin(players)
	var shop_view=widgets.dealer
	var ok=shop_view.selected=="missile" and not shop_view.rows.has("baby")
	shop_view.buy.pressed.emit()
	ok=ok and shop_view.balance.text=="$23,125" and shop_view.owned.text=="5"
	shop_view.sell.pressed.emit()
	ok=ok and shop_view.sell.disabled and tanks[0].money==24625
	shop_view.filter_button.pressed.emit()
	shop_view.overlay.get_child(0).get_node("Supplies").pressed.emit()
	ok=ok and shop_view.selected=="parachute" and not shop_view.rows.nuke.button.visible
	shop_view.rows.autodefense.button.pressed.emit()
	shop_view.buy.pressed.emit()
	ok=ok and shop_view.prepare.visible and shop_view.buy.disabled
	shop_view.prepare.pressed.emit()
	shop_view.defense_panel.get_node("More").pressed.emit()
	press(KEY_ESCAPE)
	ok=ok and tanks[0].threshold==6 and not shop_view.overlay and shop_view.selected=="autodefense"
	shop_view.ready_button.pressed.emit()
	ok=ok and shopper==1 and widgets.dealer.player==tanks[1] and not widgets.dealer.prepare.visible
	rules.era="Fantasy"
	rules.format="simultaneous"
	begin(players)
	shop_view=widgets.dealer
	refill(tanks[0])
	shop_view.refresh()
	ok=ok and shop_view.selected=="fork" and not shop_view.rows.has("fuel")
	ok=ok and shop_view.sell.disabled and shop_view.owned.text=="0"
	shop_view.buy.pressed.emit()
	ok=ok and shop_view.owned.text=="1" and tanks[0].bag.fork==3
	shop_view.sell.pressed.emit()
	ok=ok and shop_view.sell.disabled and tanks[0].bag.fork==2
	rules=prior_rules
	players=prior_players
	menu()
	print("Dealer trades, filters, defense, hot seat and free casts ",ok)
	return ok

func verify_battle_hud():
	var prior_rules=rules
	rules=default_rules()
	rules.order="round-robin"
	rules.startingCash=0
	var roster=players.slice(0,2,true)
	roster[0].type="human"
	roster[1].type="ai"
	begin(roster)
	var t=tanks[0]
	t.bag.merge({missile=3,battery=2,parachute=1,fuel=10},true)
	t.health=85
	t.y=780
	tanks[1].y=450
	wind=-4
	var hud=widgets.hud
	update_hud()
	var ok=hud.dock.position.y==148 and hud.labels.wind.text=="4" and hud.tags.size()==2
	var point=(hud.dock.position+Vector2(300,52))*hud.scale
	ok=ok and hud.blocks_aim(point) and not hud.blocks_aim(Vector2(450,500))
	hud.weapon.pressed.emit()
	press(KEY_SPACE)
	ok=ok and phase=="aim" and hud.popup_kind=="weapons"
	hud.overlay.find_child("missile",true,false).pressed.emit()
	update_hud()
	ok=ok and not hud.overlay and t.weapon=="missile" and hud.labels.ammo.text=="3 ammo"
	hud.open_equipment()
	hud.overlay.find_child("Repair",true,false).pressed.emit()
	hud.overlay.find_child("Toggle",true,false).pressed.emit()
	press(KEY_ESCAPE)
	ok=ok and t.health==95 and t.bag.battery==1 and not t.chute_on
	press(KEY_F)
	update_hud()
	ok=ok and hud.steering.visible and not hud.aim.visible
	hud.fire.pressed.emit()
	ok=ok and not moving and phase=="aim"
	hud.open_standings()
	ok=ok and hud.ranks.size()==2
	press(KEY_ESCAPE)
	hud.fire.pressed.emit()
	update_hud()
	ok=ok and hud.mode=="flight" and not hud.dock.visible and shots.size()==1
	rules.format="simultaneous"
	begin(roster)
	hud=widgets.hud
	ok=ok and hud.rows.size()==2 and not hud.kit_key.visible
	hud.open_pause()
	hud.overlay.get_child(0).get_node("Controls").pressed.emit()
	press(KEY_ESCAPE)
	ok=ok and hud.popup_kind=="pause"
	press(KEY_ESCAPE)
	hud.open_controls()
	press(KEY_ESCAPE)
	ok=ok and not hud.overlay
	rules=prior_rules
	menu()
	print("Battle HUD, terrain clearance, inventory, repair, driving and simultaneous controls ",ok)
	return ok

func verify_equipment_menu():
	var prior_rules=rules
	rules=default_rules()
	rules.order="round-robin"
	rules.startingCash=0
	var roster=players.slice(0,2,true)
	roster[0].type="human"
	var ok=true
	for era_name in ["Modern","Fantasy"]:
		rules.era=era_name
		begin(roster)
		var t=tanks[0]
		var hud=widgets.hud
		hud.draft="Keep this draft"
		t.health=84
		t.bag.merge({battery=2,parachute=1,force=1,ballistic=2,trigger=1},true)
		hud.open_equipment()
		hud.overlay.find_child("All equipment",true,false).pressed.emit()
		var view=widgets.equipment
		ok=ok and screen=="equipment" and not hud.visible and view.fantasy==(era_name=="Fantasy")
		view.fields.shield.button.pressed.emit()
		view.overlay.get_child(0).get_node("force").pressed.emit()
		press(KEY_ESCAPE)
		ok=ok and not view.overlay and t.shield==0 and t.bag.force==1
		view.open_shields()
		view.overlay.get_child(0).get_node("force").pressed.emit()
		view.confirm.pressed.emit()
		ok=ok and t.shield==gear.force.strength and t.bag.force==0
		view.fields.guidance.button.pressed.emit()
		view.overlay.get_child(0).get_node("ballistic").pressed.emit()
		ok=ok and t.guide=="ballistic" and view.labels.target.text=="Target required"
		view.fields.target.button.pressed.emit()
		view.overlay.get_child(0).get_node("Target1").pressed.emit()
		view.fields.trigger.button.pressed.emit()
		view.fields.parachute.button.pressed.emit()
		ok=ok and t.target==1 and t.contact and not t.chute_on and not view.fields.threshold.button.visible
		view.fields.parachute.button.pressed.emit()
		t.threshold=99
		for i in 2:view.fields.threshold.button.get_node("More").pressed.emit()
		for i in 10:view.fields.energy.button.get_node("More").pressed.emit()
		ok=ok and t.threshold==100 and t.energy==9
		press(KEY_R)
		ok=ok and t.health==94 and view.labels.repair.text.contains("+6 HP")
		view.fields.battery.pressed.emit()
		press(KEY_R)
		ok=ok and t.health==100 and t.bag.battery==0 and view.fields.battery.disabled and not view.fields.energy.button.visible
		press(KEY_ESCAPE)
		ok=ok and screen=="battle" and widgets.hud==hud and hud.visible and hud.labels.stock.text=="0" and hud.draft=="Keep this draft"
	rules.format="simultaneous"
	begin(roster)
	equipment(tanks[0])
	var fields=widgets.equipment.fields
	ok=ok and not fields.shield.button.visible and not fields.guidance.button.visible and not fields.trigger.button.visible
	press(KEY_ESCAPE)
	rules=prior_rules
	menu()
	print("Equipment confirmation, targeting, repairs, limits, both eras and return to battle ",ok)
	return ok

func verify_results():
	var prior_rules=rules
	rules=default_rules()
	rules.startingCash=0
	rules.rounds=5
	var roster=players.slice(0,4,true)
	roster[0].type="human"
	var ok=true
	for era_name in ["Modern","Fantasy"]:
		rules.era=era_name
		rules.teams="standard" if era_name=="Fantasy" else "none"
		rules.scoring="greedy" if era_name=="Fantasy" else "standard"
		begin(roster)
		for i in tanks.size():
			tanks[i].score=[100,100,75,25][i]
			tanks[i].money=50000 if i==3 else 0
			tanks[i].alive=i==1
		score_menu()
		var view=widgets.results
		var ranks_shown=view.find_children("Rank","Label",true,false).map(func(l):return l.text)
		if era_name=="Fantasy":
			ok=ok and ranks_shown==["1","2","2","4"]
			ok=ok and view.find_child("Commander",true,false).text==tanks[3].name
		else:ok=ok and ranks_shown==["1","1","3","4"]
		view.help_button.pressed.emit()
		ok=ok and view.overlay!=null
		press(KEY_ESCAPE)
		ok=ok and not view.overlay and screen=="score"
		view.primary.pressed.emit()
		ok=ok and screen=="shop" and number==1
	rules=prior_rules
	menu()
	print("Round results, ties, worth, ranking help and both merchants ",ok)
	return ok

func verify_leaderboards():
	var saved=[leaders,mg_leaders,remote,board_index]
	leaders=[]
	for i in 11:leaders.append({name="Player "+str(i),score=12000-i,kills=10-i})
	mg_leaders=[{name="Vega",score=1500,kills=3}]
	remote=null
	board_index=0
	leaderboards()
	var view=widgets.boards
	var ok=view.records.find_children("Commander","Label",true,false).size()==10
	press(KEY_DOWN)
	ok=ok and board_index==1 and view.records.find_child("Commander",true,false).text=="Vega"
	view.help_button.pressed.emit()
	ok=ok and view.overlay!=null
	press(KEY_ESCAPE)
	ok=ok and screen=="boards" and not view.overlay
	view.sources[2].pressed.emit()
	view.records.get_node("Open server").pressed.emit()
	ok=ok and screen=="online" and widgets.multiplayer_menu.overlay!=null
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	remote=[]
	leaderboards()
	ok=ok and board_index==2 and not widgets.boards.records.has_node("Open server")
	press(KEY_DOWN)
	ok=ok and board_index==0
	press(KEY_ESCAPE)
	leaders=saved[0]
	mg_leaders=saved[1]
	remote=saved[2]
	board_index=saved[3]
	ok=ok and screen=="menu"
	print("Leaderboards, top ten, source navigation, help and server states ",ok)
	return ok

func verify_assign_keys():
	var saved=[players,rules,keys]
	players=[]
	for i in 10:add_player()
	keys=keys.duplicate()
	rules=default_rules()
	rules.format="simultaneous"
	rules.startingCash=0
	players[2].type="human"
	custom_game()
	widgets.setup.assign.pressed.emit()
	var view=widgets.bindings
	var ok=screen=="keys" and view.buttons.size()==12 and view.target(6).begins_with(players[2].name)
	var first=keys[5]
	var second=keys[11]
	view.buttons[5].pressed.emit()
	press(KEY_ESCAPE)
	ok=ok and not view.overlay and keys==saved[2]
	view.buttons[5].pressed.emit()
	press(second)
	ok=ok and keys[11]==first and keys[5]==second and view.captions[11].text==view.key_name(first)
	view.buttons[6].pressed.emit()
	press(KEY_F9)
	view.get_node("Done").pressed.emit()
	ok=ok and screen=="setup" and keys[6]==KEY_F9
	widgets.setup.start.pressed.emit()
	var angle=tanks[2].a
	press(KEY_F9)
	input_step()
	press(KEY_F9,false)
	ok=ok and screen=="battle" and tanks[2].a>angle
	rules.era="Fantasy"
	for t in players:t.type="human"
	custom_game()
	widgets.setup.assign.pressed.emit()
	view=widgets.bindings
	ok=ok and view.buttons.size()==60 and view.target(59).ends_with("Cast")
	view.buttons[59].pressed.emit()
	press(KEY_ENTER)
	ok=ok and keys[59]==KEY_ENTER and not view.overlay
	press(KEY_ESCAPE)
	for t in players:t.type="ai"
	key_menu()
	ok=ok and widgets.bindings.buttons.is_empty()
	press(KEY_ESCAPE)
	players=saved[0]
	rules=saved[1]
	keys=saved[2]
	menu()
	print("Assign keys, swaps, cancel, mixed roster input, ten players and bots ",ok)
	return ok

func verify_all():
	muted=true
	seed(1488)
	music_enabled=true
	menu()
	var title_ok=verify_title_menu()
	var setup_ok=verify_custom_game()
	var bindings_ok=verify_assign_keys()
	var settings_ok=verify_settings()
	var multiplayer_ok=verify_multiplayer_menu()
	var browser_ok=verify_server_browser()
	var dealer_ok=verify_dealer()
	var hud_ok=verify_battle_hud()
	var equipment_ok=verify_equipment_menu()
	var results_ok=verify_results()
	var boards_ok=verify_leaderboards()
	var era_ok=preload("res://era_checks.gd").run(self)
	var order_ok=verify_turn_order()
	seed(1488)
	var connect_ok=verify_connect()
	var music_ok=music.playing and music.stream.loop and music.stream.get_length()>0
	var playback=music.get_stream_playback().get_instance_id()
	settings_menu()
	music_ok=music_ok and widgets.settings.values.music=="on" and playback==music.get_stream_playback().get_instance_id()
	music_enabled=false
	update_music()
	key_menu()
	music_ok=music_ok and not music.playing
	music_enabled=true
	menu()
	music_ok=music_ok and music.playing
	rules.startingCash=1000000
	rules.rounds=100
	rules.order="round-robin"
	rules.suspend=10
	rules.windMode="none"
	rules.terrain="flat"
	players.resize(2)
	begin(players)
	music_ok=music_ok and not music.playing
	print("Menu music checks ",music_ok)
	var buyer=tanks[0]
	var purchased=0
	for id in catalog:
		if id=="baby":continue
		var old=buyer.money
		trade(buyer,id,true)
		if buyer.money==old-price(id):purchased+=1
		trade(buyer,id,false)
		trade(buyer,id,true)
	var resolved=0
	var losses=0
	for id in guns:
		start_round()
		ground.fill(520.)
		var t=tanks[0]
		var u=tanks[1]
		t.x=480
		t.y=520
		u.x=680
		u.y=520
		t.a=45
		t.p=300
		t.weapon=id
		t.bag[id]=10
		t.bag.battery=10
		t.energy=2
		if id=="baby":equipment(t);battle()
		fire(t)
		for i in 3900:
			step()
			if phase in ["aim","roundOver"]:break
		if shots.is_empty() and pending.is_empty():resolved+=1
		else:print("Unsettled ",id)
		losses+=100-u.health
	print("Purchased ",purchased," resolved ",resolved," damage ",losses)
	start_round()
	var shooter=tanks[0]
	turn=0
	var target=tanks[1]
	ground.fill(520.)
	shooter.x=480
	shooter.y=520
	target.x=580
	target.y=520
	shooter.bag.fuel=100
	var direct=test_arc(shooter,target,0.,1000.,"")
	target.shield=110
	target.kind="force"
	var reflected=test_arc(shooter,target,0.,1000.,"")
	var checks=direct==0 and reflected>0 and target.shield==110
	ground[471]=550
	ground[472]=550
	ground[481]=550
	ground[490]=550
	checks=checks and not drive(shooter,1,true) and shooter.x==480 and shooter.bag.fuel==100
	var before=shooter.a
	speed=4
	press(KEY_LEFT)
	for tick in 12:input_step()
	press(KEY_LEFT,false)
	checks=checks and abs(shooter.a-before-5)<.001
	var before_points=shooter.score
	target.shield=10
	area(pos(target),22,35,shooter)
	checks=checks and target.health==75 and target.shield==0 and shooter.score==before_points+35
	print("Shield preview, ledge, aim and damage checks ",checks," ",[direct,reflected,shooter.x,shooter.a-before,target.health,shooter.score-before_points])
	# A tank 50 units away is inside the enlarged blast, with normal damage falloff.
	ground.fill(520.)
	shooter.x=530
	damage(target,target.health,shooter)
	for tick in 41:step()
	checks=checks and blasts.is_empty()
	for tick in 2:step()
	print("Tank destruction radius ",blasts[0].r if blasts.size() else 0," nearby health ",shooter.health)
	checks=checks and blasts.size()==1 and is_equal_approx(blasts[0].r,61.2) and shooter.health==79
	room={name="Test",code="ABCD",hostId=1,stage="lobby",settings=rules,members=[{id=1,name="Tester",spectator=false,vote=false,color="#fff"}],bots=[],chat=[]}
	my_id=1
	room_menu()
	settings_menu()
	receive({t="gameStart",settings=rules,yourTank=0,tanks=players})
	# Opening shop updates arrive before the server creates a battlefield.
	receive({t="shop",done=[]})
	var purchase={id=0,money=38000,score=0,inv={baby=-1,nuke=1},items={battery=2},defense=null,threshold=5,parachuteOn=true}
	receive({t="snap",phase="shop",round=0,marketPrices={},tanks=[purchase]})
	var shop_ok=screen=="shop" and tanks[0].money==38000 and tanks[0].bag.get("nuke")==1 and tanks[0].bag.get("battery")==2
	print("Opening shop inventory ",shop_ok)
	checks=checks and shop_ok
	room.members.append_array([{id=2,spectator=false,conn=true},{id=3,spectator=true,conn=true},{id=4,spectator=false,conn=false}])
	var ends=Time.get_unix_time_from_system()*1000+30000
	receive({t="shop",done=[1],ends=ends})
	var waiting=widgets.waiting
	var waiting_ok=waiting.status.text=="1 of 2 commanders ready" and waiting.countdown!=null and waiting.empty_chat.visible
	chat_line.text="Draft"
	receive({t="shop",done=[1,2],ends=ends})
	waiting_ok=waiting_ok and widgets.waiting==waiting and waiting.status.text=="2 of 2 commanders ready" and chat_line.text=="Draft"
	print("Custom server waiting room ",waiting_ok)
	checks=checks and waiting_ok
	var states=[]
	for t in tanks:
		states.append({id=t.id,x=150+t.id*300,y=300,h=100,sh=0,alive=true,falling=false,chute=false,score=0,money=200,kills=0,wins=0,inv={baby=-1},items={},team=0,committed=false,busy=false,serial=0,shieldType=null,energy=1,threshold=5,parachuteOn=true,guidance=null,contact=false,targetId=null,defense=null,auto=false,a=55,p=500,w="baby"})
	var frame={t="snap",phase="aim",round=1,theme=1,wind=0,turn=0,wall="open",betrayal=false,marketPrices={},deadlines={},turnEnds=null,tanks=states,proj=[],blasts=[],ev=[],terrain={runs=[{start=0,heights=[3200],holes=[]}]}}
	receive(JSON.parse_string(JSON.stringify(frame)))
	print("Snapshot ",screen," surface ",ground[0])
	var battle_view=widgets.hud
	press(KEY_ESCAPE)
	battle_view.overlay.get_child(0).get_node("Leave match").pressed.emit()
	var prompt=battle_view.overlay.get_child(0)
	var exit_ok=battle_view.popup_kind=="leave" and prompt.get_node("Cancel").has_focus()
	prompt.get_node("Close").pressed.emit()
	exit_ok=exit_ok and battle_view.popup_kind=="pause" and online
	press(KEY_ESCAPE)
	checks=checks and exit_ok and not battle_view.overlay
	print("Custom server exit confirmation and resume ",exit_ok)
	# Let the audio mixer release stopped streams before the single-frame suite exits.
	await get_tree().create_timer(0.15).timeout
	get_tree().quit(0 if title_ok and setup_ok and bindings_ok and settings_ok and multiplayer_ok and browser_ok and dealer_ok and hud_ok and equipment_ok and results_ok and boards_ok and era_ok and order_ok and connect_ok and music_ok and checks and resolved==33 and purchased==47 and losses>0 and screen=="battle" and ground[0]==400 else 1)
