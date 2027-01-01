extends "res://display.gd"
var ui=Control.new()
var rebind=-1
var leaders=[]
var remote=[]
var board_index=0
var mg_leaders=[]
var mg_code=""
var mg_grant=""
var mg_confirm
const MG_BOARD="user://mg_leaders.save"
const MG_REJOIN="user://mg_rejoin.save"
const Session=preload("res://mg_session.gd")
var widgets={}
var demo=preload("res://title_battle.gd").new()
var custom_setup={}
var settings_from_setup=false
var repeat_delay=0.0
var pressed_hold=Vector2.ZERO
var room={}
var rooms=[]
var my_id
var address="ws://localhost:8080/ws"
var nickname="You"
var messages=[]
var network_status=""
var joined=false
var chat_line
var chat_log
var ready_vote=false
var net_stage=""
var net_timer=0.
var target_screen=""
const SAVE="user://campaign.save"
const MUSIC_SAVE="user://music.save"
const BOARD="user://leaders.save"

func read_save(path,fallback):
	if not FileAccess.file_exists(path):return fallback
	var f=FileAccess.open(path,FileAccess.READ)
	if not f:return fallback
	var v=f.get_var()
	return fallback if v==null else v

func write_save(path,v):
	var f=FileAccess.open(path,FileAccess.WRITE)
	if f:f.store_var(v)

func change(s):
	screen=s
	demo.visible=s in DEMO_SCREENS and s not in ["setup","settings"]
	demo.dimmed=s!="menu"
	update_music()
	held.clear()
	pressed_hold=Vector2.ZERO
	widgets={}
	rebind=-1
	for n in ui.get_children():
		ui.remove_child(n)
		n.queue_free()

func box(color,r=9,border="ffffff1a"):
	var b=StyleBoxFlat.new()
	b.bg_color=Color(color)
	b.set_corner_radius_all(r)
	b.set_border_width_all(1)
	b.border_color=Color(border)
	b.content_margin_left=8
	b.content_margin_right=8
	return b

func put(parent,node,x,y,w,h):
	parent.add_child(node)
	node.position=Vector2(x,y)
	node.size=Vector2(w,h)
	return node

func panel(parent,x,y,w,h,c="101018fa",r=15):
	var n=put(parent,Panel.new(),x,y,w,h)
	n.add_theme_stylebox_override("panel",box(c,r))
	return n

func font(n,size,bold=false,col=WHITE):
	n.add_theme_font_override("font",display if bold else body)
	n.add_theme_font_size_override("font_size",size)
	n.add_theme_color_override("font_color",Color(col))

func label(parent,s,x,y,w,h,size=18,col=WHITE,bold=false,center=false):
	var n=put(parent,Label.new(),x,y,w,h)
	n.text=str(s)
	n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	n.clip_text=true
	if center:n.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	font(n,size,bold,col)
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return n

func heading(parent,s,x,y,w=400):
	return label(parent,s.to_upper(),x,y,w,27,20,GOLD,true)

func button(parent,s,x,y,w,h,fn,kind=""):
	var b=put(parent,Button.new(),x,y,w,h)
	b.text=s
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var c={"fire":"e44a1b","blue":"204778","gold":"322714","buy":"23392f"}.get(kind,"252531")
	var edge={"fire":"ff9c44","blue":"5383b6","gold":"bb8827","buy":"46805c"}.get(kind,"ffffff20")
	for state in ["normal","hover","pressed","disabled"]:
		var style=box(c,11 if h>45 else 7,edge)
		if screen in ["boards","shop","battle","equipment","score","online","room"] and h>45:style.content_margin_top=8
		if state=="hover":style.bg_color=style.bg_color.lightened(.16)
		if state in ["disabled","pressed"]:style.bg_color=style.bg_color.darkened(.35)
		if kind in ["fire","blue"] and state=="normal":
			style.shadow_size=14
			style.shadow_color=Color(c,.25)
		b.add_theme_stylebox_override(state,style)
	font(b,26 if h>45 else 17,h>45,GOLD if kind=="gold" else WHITE)
	if fn.is_valid():b.pressed.connect(fn)
	return b

func field(parent,value,x,y,w,fn,limit=16):
	var e=put(parent,LineEdit.new(),x,y,w,39)
	e.add_theme_stylebox_override("normal",box("20202a",7))
	e.text=str(value)
	e.max_length=limit
	font(e,18)
	e.text_changed.connect(fn)
	e.text_submitted.connect(func(_s):e.release_focus())
	return e

func options(parent,list,selected,x,y,w,fn):
	var o=put(parent,OptionButton.new(),x,y,w,39)
	o.fit_to_longest_item=false
	for item in list:o.add_item(str(item) if str(item).begins_with("AI · ") else str(item).capitalize())
	o.select(max(0,list.find(selected)))
	o.focus_mode=Control.FOCUS_NONE
	o.add_theme_stylebox_override("normal",box("22222c",7))
	if screen in ["shop","equipment"]:
		o.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		o.add_theme_stylebox_override("hover",box("30303e",7,"bb8827"))
		o.add_theme_stylebox_override("pressed",box("322714",7,"bb8827"))
	font(o,17)
	font(o.get_popup(),18)
	if fn.is_valid():o.item_selected.connect(func(i):fn.call(list[i]))
	return o

func scroll(parent,x,y,w,h,total):
	var area=put(parent,ScrollContainer.new(),x,y,w,h)
	area.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var inner=Control.new()
	area.add_child(inner)
	inner.custom_minimum_size=Vector2(w-17,total)
	return inner

func title(parent,text,x,y,w,size=84):
	var l=label(parent,text,x,y,w,94,size,WHITE,true,true)
	var variation=FontVariation.new()
	variation.base_font=display
	variation.spacing_glyph=7
	l.add_theme_font_override("font",variation)
	var shader=Shader.new()
	shader.code="shader_type canvas_item; varying float h; void vertex(){h=VERTEX.y;} void fragment(){vec4 ink=texture(TEXTURE,UV);COLOR=vec4(mix(vec3(1.,.92,.65),vec3(1.,.29,.05),smoothstep(18.,84.,h)),ink.a);}"
	l.material=ShaderMaterial.new()
	l.material.shader=shader

func keep_custom_setup():
	if custom_setup.is_empty():
		custom_setup={rules=rules,players=players,keys=keys}

func quick_play():
	keep_custom_setup()
	rules=default_rules()
	players=[]
	for i in 4:add_player()
	begin(players)

func menu():
	if mg:
		confirm_leave()
		return
	if online and local_rules.size():rules=local_rules
	if not custom_setup.is_empty():
		rules=custom_setup.rules
		players=custom_setup.players
		keys=custom_setup.keys
		custom_setup={}
	if joined:send({t="leaveRoom"})
	server_board=null
	if peer:peer.close()
	peer=null
	network_status=""
	rooms=[]
	moving=false
	held.clear()
	online=false
	joined=false
	room={}
	tanks=[]
	phase="menu"
	select_era()
	sky=1
	show_title(read_save(SAVE,[]))

func campaign_progress(save):
	if not save is Array or save.size()!=7:return ""
	if not save[0] is Dictionary or not save[1] is Array:return ""
	if not save[2] is int or not save[3] is int or not save[6] is Array:return ""
	if not save[4] is Dictionary or not save[5] is Dictionary:return ""
	var rounds=save[0].get("rounds",0)
	if not (rounds is int or rounds is float) or save[2]<0 or save[2]>=rounds:return ""
	var human_count=0
	for t in save[1]:
		if not t is Dictionary or not t.has_all(["type","name","color","team","bag"]):return ""
		if t.type=="human":human_count+=1
	if save[3]<0 or save[3]>=human_count:return ""
	return "ROUND %d / %d"%[save[2]+1,rounds]

func show_title(save):
	change("menu")
	var title_screen=preload("res://title_menu.gd").new()
	ui.add_child(title_screen)
	widgets.title_screen=title_screen
	title_screen.build({
		"Quick Play":quick_play,
		"Continue":restore_campaign.bind(save),
		"Custom Game":custom_game,
		"Multiplayer":mg_menu,
		"Leaderboards":leaderboards,
		"Settings":settings_menu,
		"Quit":get_tree().quit
	},campaign_progress(save))

func custom_game():
	select_era()
	change("setup")
	var setup=preload("res://custom_game.gd").new()
	ui.add_child(setup)
	widgets.setup=setup
	setup.build(self)
	widgets.start_button=setup.start

func leaderboards():
	change("boards")
	var p=panel(ui,528,131,480,602,"101018fa",20)
	title(p,"LEADERBOARDS",0,18,480,62)
	button(p,"BACK",42,516,396,56,menu)
	var board=[leaders,mg_leaders,remote][board_index]
	var row_height=30
	var b=panel(p,42,121,396,375,"0b0b12ee")
	for idx in 3:
		var tab=button(b,["Local","MG Connect","Custom Server"][idx],[18,100,228][idx],14,[76,122,150][idx],39,func():board_index=idx;leaderboards(),"gold" if board_index==idx else "")
		tab.add_theme_font_size_override("font_size",16)
	if board.is_empty():label(b,["No local records yet.","Complete an MG Connect match to rank.","Connect to a custom server for scores."][board_index],18,68,360,36,16,MUTED,false,true)
	for j in min(10,board.size()):
		var e=board[j]
		label(b,"%02d    %s"%[j+1,e.name],18,65+j*row_height,198,row_height,17)
		label(b,"%d pts    %d K"%[e.score,e.kills],222,65+j*row_height,156,row_height,17,GOLD).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

func leave_settings():
	if room.size():room_menu()
	elif settings_from_setup:custom_game()
	else:menu()

func settings_menu():
	settings_from_setup=screen=="setup"
	change("settings")
	var settings=preload("res://advanced_settings.gd").new()
	ui.add_child(settings)
	widgets.settings=settings
	settings.build(self)

func key_menu():
	change("keys")
	var p=panel(ui,210,75,1116,714)
	heading(p,"Simultaneous controls",36,26)
	var list=players.filter(func(t):return t.type=="human")
	var names=["Left","Right","Power +","Power −","Spell" if era.unit=="siege" else "Weapon","Cast" if era.unit=="siege" else "Fire"]
	for j in 6:label(p,names[j],240+139*j,75,132,28,17,GOLD)
	for i in list.size():
		label(p,list[i].name,36,110+i*49,198,38)
		for j in 6:
			var index=i*6+j
			button(p,OS.get_keycode_string(keys[index]),240+j*139,110+i*49,130,38,func():
				rebind=index
				widgets.hint.text="Press a key to assign it. Existing bindings will swap.")
	widgets.hint=label(p,"Select a binding to change it.",36,630,700,45)
	button(p,"DONE",800,624,270,54,custom_game,"fire")

func save_game():
	write_save(SAVE,[rules,tanks,number,shopper,market,demand,keys])

func restore_campaign(a):
	if a.size()!=7:return
	keep_custom_setup()
	rules=a[0]
	if not rules.has("era"):rules.era="Modern"
	select_era()
	tanks=a[1]
	# Play Again uses the restored roster, without its end-of-round inventory.
	players=tanks.map(func(t):return {name=t.name,color=t.color,type=t.type,difficulty=t.get("difficulty","medium"),team=t.team})
	number=a[2]
	shopper=a[3]
	market=a[4]
	demand=a[5]
	keys=a[6]
	humans=tanks.filter(func(t):return t.type=="human")
	phase="shop"
	dealer_menu()

func group_digits(amount):
	var digits=str(abs(int(amount)))
	for i in range(digits.length()-3,0,-3):
		digits=digits.insert(i,",")
	return ("-" if amount<0 else "")+digits

func dollars(amount):
	return "$"+group_digits(amount)

func dealer_menu():
	if screen=="shop" and online:
		widgets.dealer.refresh()
		return
	change("shop")
	var store=preload("res://arms_dealer.gd").new()
	ui.add_child(store)
	widgets.dealer=store
	store.build(self,tanks[mine] if online else humans[shopper])

func finish_shopping():
	if online:
		send({t="shopDone"})
		wait_for_shoppers()
		return
	shopper+=1
	if shopper>=humans.size():start_round()
	else:dealer_menu()

func wait_for_shoppers():
	if widgets.has("dealer"):
		if screen=="waiting":return
		screen="waiting"
		widgets.dealer.wait_for_players()
		if mg:chat_controls()
		return
	change("waiting")
	label(ui,"Waiting for commanders…",0,360,1536,80,36,GOLD,true,true)
	if mg:
		chat_controls()
		button(ui,"LEAVE",1230,766,252,60,confirm_leave)

func equipment_field(parent,caption,y,choices,current,fn):
	label(parent,caption,18,y,360,24,16,MUTED)
	return options(parent,choices,current,18,y+25,360,fn)

func equipment_gear(parent,t,group,current):
	var ids=[""]
	var names=["None"]
	for id in gear:
		if gear[id].family!=group:continue
		var count=int(t.bag.get(id,0))
		if count<=0 and (id!=current or group!="Shields"):continue
		ids.append(id)
		var stock=" ×%d"%count
		if group=="Shields" and id==current:
			stock="  ·  Active  ·  %d spare"%count
		names.append(gear[id].name+stock)
	var selector=equipment_field(parent,group.to_upper(),48,names,names[max(0,ids.find(current))],func(v):
		equip(t,"shield" if group=="Shields" else "guidance",ids[names.find(v)])
		if group=="Shields" and not online:equipment(t))
	selector.disabled=ids.size()==1

func equipment(t):
	change("equipment")
	var width=882
	var height=678
	var p=panel(ui,(1536-width)/2,(864-height)/2,width,height,"101018fa",20)
	p.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	title(p,"EQUIPMENT",0,18,width)
	var player=label(p,t.name.to_upper(),36,108,width-72,32,24,Color(t.color).lightened(.26),true)
	player.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var batteries=t.bag.get("battery",0)
	player.size.x=390
	var stock="1 battery" if batteries==1 else "%d batteries"%batteries
	if era.unit=="siege":stock="%d crystals"%batteries
	var stats=label(p,"%d HP    ·    %d defense    ·    %s"%[t.health,t.shield,stock],432,108,414,32,18,WHITE)
	stats.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var defense=panel(p,36,150,396,294,"0b0b12ee",12)
	label(defense,"DEFENSE",18,12,360,30,23,GOLD,true)
	var simultaneous=rules.format=="simultaneous"
	if simultaneous:
		label(defense,"SHIELDS",18,48,360,24,16,MUTED)
		label(defense,"Set with %s before battle"%gear.autodefense.name,18,73,360,39,17)
	else:
		equipment_gear(defense,t,"Shields",t.kind)
	equipment_field(defense,"%s  ×%d"%[gear.parachute.name.to_upper(),t.bag.get("parachute",0)],130,["Off","On"],"On" if t.chute_on else "Off",func(v):equip(t,"parachute",v=="On"))
	equipment_field(defense,"FALL DAMAGE THRESHOLD",212,range(101),t.threshold,func(v):equip(t,"threshold",v))
	var aim=panel(p,450,150,396,294,"0b0b12ee",12)
	label(aim,"TARGETING",18,12,360,30,23,GOLD,true)
	equipment_gear(aim,t,"Guidance",t.guide)
	var others=live().filter(func(u):return u!=t)
	var targets=["None"]+others.map(func(u):return u.name)
	var target_ids=[null]+others.map(func(u):return u.id)
	label(aim,"TARGET",18,130,360,24,16,MUTED)
	var target=options(aim,targets,"None",18,155,360,Callable())
	target.select(max(0,target_ids.find(t.target)))
	target.item_selected.connect(func(i):equip(t,"target",target_ids[i]))
	if not simultaneous and t.bag.get("trigger",0):
		equipment_field(aim,"%s  ×%d"%[gear.trigger.name.to_upper(),t.bag.trigger],212,["Off","On"],"On" if t.contact else "Off",func(v):equip(t,"trigger",v=="On"))
	else:
		label(aim,gear.trigger.name.to_upper(),18,212,360,24,16,MUTED)
		label(aim,"Unavailable in simultaneous battles" if simultaneous else "None in inventory",18,237,360,39,17,MUTED)
	var power=panel(p,36,462,810,102,"0b0b12ee",12)
	equipment_field(power,"SUN LANCE CRYSTALS" if era.unit=="siege" else "ENERGY CELLS",18,range(10),t.energy,func(v):equip(t,"energy",v))
	label(power,"REPAIR  ·  1 CRYSTAL" if era.unit=="siege" else "REPAIR  ·  1 BATTERY",432,18,360,24,16,MUTED)
	var repair_text="Repair  +%d HP"%min(10,100-t.health)
	if t.health>=100:repair_text="Full health"
	elif not batteries:repair_text="No crystals" if era.unit=="siege" else "No batteries"
	var repair=button(power,repair_text,432,43,360,39,func():
		equip(t,"battery",true)
		equipment(t),"buy")
	repair.disabled=t.health>=100 or not batteries
	button(p,"DONE",(width-300)/2,height-90,300,60,battle,"fire")

func score_menu():
	change("score")
	var final=number>=rules.rounds
	var ranked=ranks()
	if final and (not online or mg):
		var records=mg_leaders if mg else leaders
		for t in humans:
			if mg and t.get("auto",false):continue
			var old=records.filter(func(e):return e.name.to_lower()==t.name.to_lower())
			if old.size() and (old[0].score>t.score or (old[0].score==t.score and old[0].kills>=t.kills)):continue
			if old.size():records.erase(old[0])
			records.append({name=t.name,score=t.score,kills=t.kills,rounds=number})
		records.sort_custom(func(a,b):return a.score>b.score if a.score!=b.score else a.kills>b.kills)
		records.resize(min(10,records.size()))
		write_save(MG_BOARD if mg else BOARD,records)
	var greedy=rules.scoring=="greedy"
	var teams={}
	if rules.teams!="none":
		for t in tanks:
			teams[t.team]=teams.get(t.team,0)+(worth(t) if greedy else t.score)
	var row_height=48 if ranked.size()<=8 else 40
	var table_height=58+ranked.size()*row_height
	var footer=154+table_height+24
	if teams.size():footer+=54 if teams.size()<=5 else 92
	var height=footer+90
	var p=panel(ui,192,(864-height)/2,1152,height,"101018fa",20)
	p.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	title(p,"CAMPAIGN RESULTS" if final else "ROUND COMPLETE",0,18,1152)
	label(p,"ROUND %d OF %d"%[number,rules.rounds],36,108,225,32,23,GOLD,true)
	var survivors=live()
	var result="Round ended in a draw"
	if not survivors.is_empty():
		result=", ".join(survivors.map(func(t):return t.name))+" survived"
	if body.get_string_size(result,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x>630:
		result="%d commanders survived"%survivors.size()
	label(p,result,261,108,630,32,20,WHITE,false,true)
	label(p,"RANKED BY WORTH" if greedy else "RANKED BY SCORE",891,108,225,32,22,GOLD,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var table=panel(p,36,154,1080,table_height,"0b0b12ee",12)
	score_table(table,ranked,row_height,greedy)
	if teams.size():team_totals(p,154+table_height+12,teams,greedy)
	if final and not online:button(p,"PLAY AGAIN",36,footer,300,60,func():begin(players),"blue")
	if not final:
		var next="Next up   ·   Round %d"%(number+1)
		if online:next="Waiting for the "+era.merchant+"…"
		elif humans.is_empty():next="Next round starts automatically"
		label(p,next,36,footer,600,60,19,MUTED)
	if not online and not final and humans.is_empty():
		var panel_id=p.get_instance_id()
		get_tree().create_timer(4).timeout.connect(func():
			if screen=="score" and is_instance_id_valid(panel_id):shop())
	if mg and final:
		button(p,"RETURN TO LOBBY",720,footer,396,60,return_lobby,"fire")
	elif not online or final:button(p,"MAIN MENU" if final else era.merchant.to_upper(),768,footer,348,60,menu if final else shop,"fire")

func score_table(table,ranked,row_height,greedy):
	var columns=[["SCORE",378,110],["KILLS",504,90],["WINS",610,82],["CASH",708,162],["WORTH",886,168]]
	label(table,"RANK",18,9,60,32,21,GOLD,true,true)
	label(table,"COMMANDER",110,9,252,32,21,GOLD,true)
	for col in columns:
		label(table,col[0],col[1],9,col[2],32,21,GOLD,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var rank=0
	var previous=[]
	for i in ranked.size():
		var t=ranked[i]
		var value=worth(t)
		var key=[value if greedy else 0,t.score,t.kills]
		if key!=previous:rank=i+1
		previous=key
		var y=46+i*row_height
		if rank==1 or i%2==0:
			var stripe=panel(table,10,y,1060,row_height-2,"322714" if rank==1 else "191923",7)
			stripe.get_theme_stylebox("panel").set_border_width_all(0)
		label(table,str(rank),18,y,60,row_height,23,GOLD if rank==1 else MUTED,true,true)
		var chip=panel(table,82,y+row_height/2-8,16,16,t.color,4)
		chip.get_theme_stylebox("panel").set_border_width_all(0)
		var team="" if rules.teams=="none" else char(65+int(t.team))+"  ·  "
		var commander=label(table,team+t.name,110,y,252,row_height-2,19)
		commander.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var values=[int(t.score),int(t.kills),int(t.wins),dollars(t.money),dollars(value)]
		for j in columns.size():
			var col=columns[j]
			var ink=GOLD if j==(4 if greedy else 0) else ("8af2af" if j==3 else WHITE)
			label(table,values[j],col[1],y,col[2],row_height-2,18,ink).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

func team_totals(parent,y,teams,greedy):
	label(parent,"TEAM WORTH" if greedy else "TEAM SCORES",36,y,156,38,21,GOLD,true)
	var ids=teams.keys()
	ids.sort()
	for i in ids.size():
		var id=ids[i]
		var cell=panel(parent,192+i%5*186,y+int(i/5)*40,180,36,"20202a",7)
		label(cell,char(65+int(id)),12,0,24,36,21,GOLD,true)
		var total=dollars(teams[id]) if greedy else str(int(teams[id]))
		label(cell,total,36,0,132,36,17).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

func battle():
	change("battle")
	var hud=preload("res://battle_hud.gd").new()
	ui.add_child(hud)
	widgets.hud=hud
	hud.build(self)
	if clock<.1:
		var banner="ROUND "+str(int(number))
		if era.unit=="siege":banner+="  ·  "+era.themes[sky].name.to_upper()
		say(banner)

func controllable(t):
	return t.type=="human" and eligible(t)

func drive_mode():
	drive_clock=0.
	if controllable(tanks[turn]) and rules.format!="simultaneous":
		if tanks[turn].bag.get("fuel",0)<1:
			say("BUY A WIND CHARM AT THE MERCHANT" if era.unit=="siege" else "BUY FUEL AT THE ARMS DEALER")
			moving=false
		else:moving=not moving

func update_hud():
	if screen=="battle" and tanks.size():widgets.hud.refresh()

var server_board
var lobby_name="Open battle"
var code=""
var trail_map={}
var deadline=0.
var net_error=""
var local_rules={}

func online_menu():
	if not joined:
		mg_menu(true)
		return
	change("online")
	var height=804
	var p=panel(ui,192,(864-height)/2,1152,height,"101018fa",20)
	p.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	title(p,"CUSTOM SERVER",0,18,1152)
	var server=panel(p,36,114,1080,144,"0b0b12ee",12)
	label(server,"COMMANDER",18,12,252,28,22,GOLD,true)
	label(server,"GAME SERVER",288,12,510,28,22,GOLD,true)
	field(server,nickname,18,48,252,func(v):nickname=v)
	field(server,address,288,48,516,func(v):address=v.strip_edges(),180)
	widgets.net=label(server,network_status,18,96,1044,34,17,"8af2af")
	button(p,"BACK",36,height-90,222,60,menu)
	button(server,"RECONNECT",822,36,240,60,connect_game,"blue")
	var create=panel(p,36,276,531,114,"0b0b12ee",12)
	label(create,"HOST A ROOM",18,12,300,30,23,GOLD,true)
	field(create,lobby_name,18,54,288,func(v):lobby_name=v,36).placeholder_text="Room name"
	button(create,"CREATE ROOM",324,42,189,60,func():send({t="rename",name=nickname});send({t="createRoom",name=lobby_name}),"fire")
	var join=panel(p,585,276,531,114,"0b0b12ee",12)
	label(join,"JOIN BY CODE",18,12,300,30,23,GOLD,true)
	field(join,code,18,54,288,func(v):code=v.strip_edges().to_upper(),10).placeholder_text="Room code"
	button(join,"JOIN ROOM",324,42,189,60,func():send({t="joinRoom",code=code}),"blue")
	var browser=panel(p,36,408,1080,282,"0b0b12ee",12)
	for col in [["CODE",18],["AVAILABLE ROOMS",156],["PLAYERS",606],["STATUS",750]]:
		label(browser,col[0],col[1],12,240,30,22,GOLD,true)
	widgets.rooms=scroll(browser,18,54,1044,216,0)
	room_list()

func room_list():
	if screen!="online" or not widgets.has("rooms"):return
	var list=widgets.rooms
	for n in list.get_children():n.queue_free()
	list.custom_minimum_size.y=max(54,rooms.size()*54)
	if rooms.is_empty():label(list,"No open rooms. Create one to invite friends.",0,54,1026,48,19,MUTED,false,true)
	for i in rooms.size():
		var r=rooms[i]
		var y=i*54
		label(list,r.code,0,y,126,44,22,WHITE,true)
		var name_label=label(list,r.name,138,y,426,44,19)
		name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		label(list,str(int(r.players)),588,y,100,44,18)
		label(list,r.stage.capitalize(),732,y,138,44,17,"8af2af" if r.stage=="lobby" else MUTED)
		button(list,"Join",876,y+2,150,40,func():send({t="joinRoom",code=r.code}),"blue")

func cancel_server():
	if peer:peer.close()
	if server_board:server_board.close()
	peer=null
	server_board=null
	network_status=""
	online_menu()

func connect_game():
	if not (address.begins_with("ws://") or address.begins_with("wss://")):
		var message="Use ws:// or wss:// and include the server path."
		if joined:widgets.net.text=message
		else:widgets.multiplayer_menu.server_hint(message)
		return
	if peer:peer.close()
	rooms=[]
	peer=WebSocketPeer.new()
	peer.inbound_buffer_size=4194304
	joined=false
	network_status="Connecting…"
	if peer.connect_to_url(address)!=OK:
		network_status="Unable to connect"
		peer=null
	else:
		server_board=WebSocketPeer.new()
		server_board.connect_to_url(address)
	online_menu()

func room_menu():
	if screen=="room":
		widgets.lobby.refresh()
		return
	change("room")
	var lobby=preload("res://battle_lobby.gd").new()
	ui.add_child(lobby)
	widgets.lobby=lobby
	lobby.build(self)

func chat_controls():
	var bg=panel(ui,16,666,464,179,"070812ba")
	chat_log=put(bg,RichTextLabel.new(),12,10,440,113)
	chat_log.add_theme_font_override("normal_font",body)
	chat_log.add_theme_font_size_override("normal_font_size",17)
	chat_log.scroll_following=true
	chat_line=field(bg,"",10,128,444,func(_v):pass,200)
	chat_line.placeholder_text="T   ·   Type here to chat"
	chat_line.text_submitted.connect(func(v):
		if v.strip_edges():send({t="chat",text=v})
		chat_line.clear())
	refresh_chat()

func refresh_chat():
	if widgets.has("lobby"):widgets.lobby.update_chat()
	elif widgets.has("hud"):widgets.hud.update_chat()
	elif is_instance_valid(chat_log) and chat_log.is_inside_tree():
		chat_log.text="\n".join(messages.map(func(m):return str(m.get("from","Room"))+"  ·  "+str(m.text)))

func poll_net():
	if server_board:
		server_board.poll()
		if server_board.get_ready_state()==WebSocketPeer.STATE_OPEN and not server_board.has_meta("asked"):
			server_board.send_text(JSON.stringify({t="leaderboard"}))
			server_board.set_meta("asked",true)
		while server_board.get_available_packet_count():
			var result=JSON.parse_string(server_board.get_packet().get_string_from_utf8())
			if result is Dictionary and result.get("entries") is Array:remote=result.entries
		if server_board.get_ready_state()==WebSocketPeer.STATE_CLOSED:server_board=null
	peer.poll()
	if peer.get_ready_state()==WebSocketPeer.STATE_CLOSED:
		peer=null
		server_board=null
		online=false
		joined=false
		room={}
		tanks=[]
		if local_rules.size():rules=local_rules
		network_status="Disconnected. Check the server address or reconnect."
		online_menu()
		return
	if peer.get_ready_state()!=WebSocketPeer.STATE_OPEN:return
	if not peer.has_meta("hello"):
		peer.set_meta("hello",true)
		var saved=read_save("user://connection.save",[])
		send({t="hello",name=nickname,token=saved[1] if saved.size()==2 and saved[0]==address else null})
	while peer.get_available_packet_count():
		var m=JSON.parse_string(peer.get_packet().get_string_from_utf8())
		if m is Dictionary:receive(m)

func receive(m):
	match m.get("t"):
		"welcome":
			joined=true
			my_id=m.id
			write_save("user://connection.save",[address,m.token])
			network_status="Connected as "+m.name
			online_menu()
		"rooms":
			rooms=m.rooms
			if room.size():
				room={}
				tanks=[]
				online=false
				if local_rules.size():rules=local_rules
				online_menu()
			room_list()
		"room":
			room=m
			if mg:
				for member in room.members:
					if member.id==my_id:nickname=member.name
			messages=room.chat.slice(-60)
			if not online and screen!="settings" and (not mg or room.stage=="lobby"):room_menu()
			else:refresh_chat()
		"chat":
			messages.append(m)
			if messages.size()>60:messages.pop_front()
			refresh_chat()
		"error":
			network_status=m.msg
			if widgets.has("lobby"):widgets.lobby.notify(m.msg)
			elif widgets.has("dealer"):widgets.dealer.notify(m.msg,"ff907b")
			elif widgets.has("net"):widgets.net.text=m.msg
			say(m.msg)
		"gameStart":
			if not online:local_rules=rules.duplicate()
			rules=m.settings.duplicate()
			if not mg:rules.era="Modern"
			online=true
			mine=-1 if m.yourTank==null else int(m.yourTank)
			phase="shop"
			begin(m.tanks)
			change("waiting")
		"snap":snapshot(m)
		"shop":
			phase="shop"
			if mine>=0 and not m.done.has(my_id):dealer_menu()
			else:wait_for_shoppers()
		"roundOver","gameOver":score_menu()

func snapshot(m):
	if not online or not tanks.size():return
	# The opening shop has inventory but no battlefield or turn yet.
	if m.phase=="shop":
		phase="shop"
		number=int(m.round)
		market=m.marketPrices
		for st in m.tanks:
			var t=tanks[int(st.id)]
			var bag=st.inv.merged(st.items)
			bag[era.basic]=999999
			t.free_casts=st.get("freeCasts",{})
			t.merge({money=st.money,score=st.score,bag=bag,auto_shield=st.defense,threshold=st.threshold,chute_on=st.parachuteOn},true)
		if screen=="shop":widgets.dealer.refresh()
		return
	var fresh=m.round!=number
	var previous=phase
	phase=m.phase
	number=int(m.round)
	sky=int(m.theme)
	fields=m.get("fields",[])
	wind=m.wind
	turn=int(m.turn)
	if rules.format!="sequential" and mine>=0:turn=mine
	wall=m.wall
	betrayed=m.betrayal
	market=m.marketPrices
	var limit=m.deadlines.get(str(mine),m.turnEnds)
	deadline=Time.get_unix_time_from_system()+(limit-m.ts)/1000. if limit else 0.
	if mg and m.has("surface"):
		ground=Marshalls.base64_to_raw(m.surface).to_float32_array()
		gaps.clear()
		for x in m.holes:gaps[int(x)]=m.holes[x]
	if m.has("terrain"):
		for run in m.terrain.runs:
			for i in run.heights.size():
				var x=int(run.start)+i
				ground[x]=run.heights[i]/8.
				gaps.erase(x)
			for g in run.holes:gaps[int(g[0])]=g[1]
	if m.has("marks"):
		marks=[]
		for a in m.marks:
			var path=[]
			for i in range(0,a.points.size()-1,2):path.append(Vector2(a.points[i],a.points[i+1]))
			mark(path,a.color,1.)
	for st in m.tanks:
		var t=tanks[int(st.id)]
		t.merge({x=st.x,y=st.y,health=st.h,shield=st.sh,alive=st.alive,fall=st.falling,chute=st.chute,score=st.score,money=st.money,kills=st.kills,wins=st.wins,bag=st.inv.merged(st.items),team=st.team,locked=st.committed,busy=st.busy,serial=st.serial,kind=st.shieldType,energy=st.energy,threshold=st.threshold,chute_on=st.parachuteOn,guide=st.guidance,contact=st.contact,target=st.targetId,auto_shield=st.defense},true)
		t.bag[era.basic]=999999
		t.free_casts=st.get("freeCasts",{})
		t.mirror=st.get("mirror",false)
		if mg:
			t.auto=st.auto
			t.voice=st.voice
			t.speech=st.speech
		if t.id!=mine or fresh or st.auto or not t.bag.get(t.weapon,0):
			t.a=st.a
			t.p=st.p
			t.weapon=st.w
	shots=[]
	var new_map={}
	for p in m.proj:
		var trail=trail_map.get(p.id,[])
		trail.append(Vector2(p.x,p.y))
		if trail.size()>30:trail.pop_front()
		new_map[p.id]=trail
		shots.append({pos=trail.back(),trail=trail,v=Vector2(p.vx,p.vy),id=p.w})
	trail_map=new_map
	blasts=[]
	for b in m.blasts:blasts.append({pos=Vector2(b.x,b.y),r=b.r,t=b.t,dur=b.dur,color=b.get("color","ff8844")})
	for ev in m.ev:
		if ev.type in ["fire","hit","explode","split","turn"]:sound.emit(ev.type,ev.get("r",1))
	if phase in ["aim","flight","settle"] and (fresh or not previous in ["aim","flight","settle"]):battle()

func mg_launch():
	var endpoint=OS.get_environment("MG_CONNECT_URL")
	var grant=OS.get_environment("MG_CONNECT_GRANT")
	OS.unset_environment("MG_CONNECT_GRANT")
	OS.unset_environment("MG_CONNECT_URL")
	if not endpoint and not grant:return
	if endpoint!=Session.Link.ORIGIN:
		network_status="Unrecognized service address. Update MG Launcher."
		mg_menu()
		return
	if grant:
		mg_grant=grant
		start_mg(true)
	else:mg_menu()

func mg_menu(server=false,hosting=false):
	change("online")
	var view=preload("res://multiplayer_menu.gd").new()
	ui.add_child(view)
	widgets.multiplayer_menu=view
	view.build(self,server,hosting)

func start_mg(hosting):
	if mg:return
	if not hosting and not Session.Link.clean_code(mg_code):
		widgets.multiplayer_menu.show_error("Paste the full invite code, including all five groups.")
		return
	nickname=nickname.strip_edges().left(16)
	if not nickname or nickname=="You":nickname="Host" if hosting else "Guest"
	mg=new_session()
	mg.message.connect(mg_message)
	mg.ended.connect(mg_end)
	mg.status.connect(mg_status)
	network_status="Opening a private lobby…" if hosting else "Connecting to the host…"
	mg_menu(false,hosting)
	if hosting:mg.host(mg_grant,nickname)
	else:
		var saved=read_save(MG_REJOIN,{})
		var token=saved.get("ticket","") if saved.get("code")==Session.Link.clean_code(mg_code) else ""
		mg.join(mg_code,nickname,token)

func mg_status(text):
	network_status=text
	if widgets.has("lobby"):widgets.lobby.notify(text)
	elif widgets.has("net"):widgets.net.text=text
	elif screen=="battle":say(text)

func mg_message(m):
	match m.t:
		"welcome":
			my_id=m.id
			network_status="Connected"
			if not mg.authority:write_save(MG_REJOIN,{code=mg.invite,ticket=m.token})
		"room","chat","error","gameStart","snap","shop","roundOver","gameOver":
			if m.t=="gameStart":
				deadline=0
				trail_map.clear()
				moving=false
			receive(m)

func return_lobby():
	if online and local_rules.size():rules=local_rules
	online=false
	tanks=[]
	phase="menu"
	mine=-1
	held.clear()
	moving=false
	if room.size():room_menu()

func mg_end(reason):
	if is_instance_valid(mg_confirm):mg_confirm.queue_free()
	if mg:mg.close()
	mg=null
	room={}
	return_lobby()
	network_status=reason
	mg_menu()

func confirm_leave():
	if not mg or is_instance_valid(mg_confirm):return
	var host=mg.authority!=null
	mg_confirm=ConfirmationDialog.new()
	mg_confirm.title="End session?" if host else "Leave room?"
	mg_confirm.dialog_text="Everyone will be disconnected." if host else ("AI will finish the match. You can only return as a spectator." if online and mine>=0 and screen!="score" else "Your place will be released.")
	mg_confirm.ok_button_text="End session" if host else "Leave"
	add_child(mg_confirm)
	mg_confirm.confirmed.connect(func():
		mg_confirm.queue_free()
		if mg:leave_room())
	mg_confirm.canceled.connect(mg_confirm.queue_free)
	mg_confirm.popup_centered()

func leave_room():
	if not mg:
		send({t="leaveRoom"})
		return
	if not mg.authority:
		write_save(MG_REJOIN,{})
		mg_code=""
	mg.leave()

func new_session():
	return Session.new()
