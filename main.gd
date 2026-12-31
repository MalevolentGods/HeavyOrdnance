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
	demo=preload("res://campaign.gd").new()
	demo.defaults()
	demo.rules.rounds=999
	demo.rules.terrain="mountains"
	for i in 4:
		demo.players[i].type="ai"
		demo.players[i].difficulty=["hard","expert","medium","hard"][i]
		demo.players[i].name=db.DEFAULT_NAMES[i]
	demo.begin(demo.players)
	demo.sky=1
	demo.rules.terrain="random"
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
	if demo:demo.free()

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
		if rebind>=0:
			if k!=KEY_ESCAPE:
				var idx=keys.find(k)
				if idx>=0:keys[idx]=keys[rebind]
				keys[rebind]=k
			key_menu()
			return
		if k==KEY_ESCAPE:
			if screen=="pause":battle()
			elif moving:moving=false
			elif screen=="battle":pause_menu()
			elif screen=="equipment":
				if phase=="shop":dealer_menu()
				else:battle()
			elif screen=="settings" and room.size():room_menu()
			elif screen=="online" and mg:mg_end("")
			elif screen in ["settings","keys","online"]:menu()
			return
		if screen!="battle":return
		if online and is_instance_valid(chat_line) and chat_line.has_focus():return
		if online and k==KEY_T:
			chat_line.grab_focus()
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
	elif screen=="battle" and not moving:
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
			dragging=false
			mouse_down=e.position if e.pressed and e.position.y>105 else null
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
	if screen!="battle":return
	if not online and rules.format=="simultaneous":
		for i in humans.size():
			var u=humans[i]
			if controllable(u):
				var j=i*6
				u.a=clamp(u.a+axis(keys[j],keys[j+1])*50*D,0,180)
				u.p=clamp(u.p+axis(keys[j+2],keys[j+3])*320*D,0,1000)
		return
	var t=tanks[turn]
	if not controllable(t):return
	repeat_delay=max(0.,repeat_delay-D)
	var hold=pressed_hold if not repeat_delay else Vector2.ZERO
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
	if screen in ["menu","settings","keys"]:
		demo.step()
		if demo.phase=="roundOver":
			demo_age+=D
			if demo_age>=2.5:
				demo_age=0.
				demo.shop()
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
	if screen=="battle":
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
	update_hud()
	if mg:
		mg.poll()
		if deadline and screen=="battle":
			status_labels.round.text="R%d  ·  %ds"%[number,max(0,ceil(deadline-Time.get_unix_time_from_system()))]
	if peer:poll_net()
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
		start_button.pressed.emit()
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
	if screen=="battle" and status_labels.size() and hud_drawn:
		tested_hud=tested_hud or (
			status_labels.name.text==tanks[turn].name and status_labels.hp.text.contains("HP")
			and widgets.rows.size()==tanks.size() and status_labels.ammo.text.contains("casts" if era.unit=="siege" else "ammo")
			and status_labels.round.text.contains("Round") and status_labels.score.text.contains("pts"))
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

func verify_all():
	muted=true
	seed(1488)
	music_enabled=true
	menu()
	var era_ok=preload("res://era_checks.gd").run(self)
	var order_ok=verify_turn_order()
	seed(1488)
	var connect_ok=verify_connect()
	var music_ok=music.playing and music.stream.loop and music.stream.get_length()>0
	var playback=music.get_stream_playback().get_instance_id()
	settings_menu()
	music_ok=music_ok and widgets.music.selected==1 and playback==music.get_stream_playback().get_instance_id()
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
	equipment(buyer,true)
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
	var states=[]
	for t in tanks:
		states.append({id=t.id,x=150+t.id*300,y=300,h=100,sh=0,alive=true,falling=false,chute=false,score=0,money=200,kills=0,wins=0,inv={baby=-1},items={},team=0,committed=false,busy=false,serial=0,shieldType=null,energy=1,threshold=5,parachuteOn=true,guidance=null,contact=false,targetId=null,defense=null,auto=false,a=55,p=500,w="baby"})
	var frame={t="snap",phase="aim",round=1,theme=1,wind=0,turn=0,wall="open",betrayal=false,marketPrices={},deadlines={},turnEnds=null,tanks=states,proj=[],blasts=[],ev=[],terrain={runs=[{start=0,heights=[3200],holes=[]}]}}
	receive(JSON.parse_string(JSON.stringify(frame)))
	print("Snapshot ",screen," surface ",ground[0])
	# Let the audio mixer release stopped streams before the single-frame suite exits.
	await get_tree().create_timer(0.15).timeout
	get_tree().quit(0 if era_ok and order_ok and connect_ok and music_ok and checks and resolved==33 and purchased==47 and losses>0 and screen=="battle" and ground[0]==400 else 1)
