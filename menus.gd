extends "res://display.gd"
var ui=Control.new()
var status_labels={}
var family="All equipment"
var shop_scroll=0
var rebind=-1
var leaders=[]
var remote=[]
var board_index=0
var mg_leaders=[]
var mg_code=""
var mg_grant=""
var mg_confirm
var mg_watch=false
const MG_BOARD="user://mg_leaders.save"
const MG_REJOIN="user://mg_rejoin.save"
const Session=preload("res://mg_session.gd")
var widgets={}
var start_button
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
	update_music()
	held.clear()
	pressed_hold=Vector2.ZERO
	status_labels={}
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
		if screen in ["menu","settings","shop","battle","equipment","score","online","room","pause"] and h>45:style.content_margin_top=8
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
	if screen in ["settings","shop","equipment"]:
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

func title(parent,text,x,y,w):
	var l=label(parent,text,x,y,w,94,84,WHITE,true,true)
	var variation=FontVariation.new()
	variation.base_font=display
	variation.spacing_glyph=7
	l.add_theme_font_override("font",variation)
	var shader=Shader.new()
	shader.code="shader_type canvas_item; varying float h; void vertex(){h=VERTEX.y;} void fragment(){vec4 ink=texture(TEXTURE,UV);COLOR=vec4(mix(vec3(1.,.92,.65),vec3(1.,.29,.05),smoothstep(18.,84.,h)),ink.a);}"
	l.material=ShaderMaterial.new()
	l.material.shader=shader

func menu():
	if mg:
		confirm_leave()
		return
	if online and local_rules.size():rules=local_rules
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
	change("menu")
	var p=panel(ui,192,18,1152,828,"101018f5",20)
	p.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	title(p,"HEAVY",0,18,1152)
	title(p,"ORDNANCE",0,96,1152)
	var version=ProjectSettings.get_setting("application/config/version","")
	if version!="":
		label(p,"v"+version,916,22,200,24,16,MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	label(p,"Enchanted siege engines  ·  eight schools of magic" if era.unit=="siege" else "Artillery duel  ·  destructible worlds  ·  ruthless robots",0,188,1152,32,21,MUTED,false,true)
	panel(p,36,234,1080,2,"343440",0)
	label(p,"COMBATANTS",36,252,400,30,23,GOLD,true)
	var list=scroll(p,36,288,677,192,players.size()*48)
	for i in players.size():
		var t=players[i]
		var y=i*48
		var color=button(list,"",0,y,36,39,func():
			var pool=db.TEAM_COLORS.map(func(c):return c.hex)
			var n=pool.find(t.color)
			for j in range(1,11):
				var test=pool[(n+j)%10]
				if not players.any(func(u):return u.color==test):
					t.color=test
					break
			menu())
		var fill=Color(t.color)
		for state in ["normal","hover","pressed","hover_pressed"]:
			var swatch=StyleBoxFlat.new()
			swatch.set_corner_radius_all(8)
			swatch.bg_color=fill
			if state=="hover":swatch.bg_color=fill.lightened(.12)
			if state in ["pressed","hover_pressed"]:swatch.bg_color=fill.darkened(.15)
			color.add_theme_stylebox_override(state,swatch)
		var team=rules.teams!="none"
		field(list,t.name,48,y,288 if team else 384,func(v):t.name=v)
		if team:options(list,["A","B","C","D","E","F","G","H","I","J"],char(65+t.team),348,y,84,func(v):t.team=v.unicode_at(0)-65)
		var choices=["Human"]+db.DIFFICULTY.keys().map(func(k):return "AI · "+k.capitalize())+ (db.PERSONAS+["unknown"]).map(func(k):return "AI · "+k.capitalize())
		options(list,choices,"Human" if t.type=="human" else "AI · "+t.difficulty.capitalize(),444,y,168,func(v):
			t.type="human" if v=="Human" else "ai"
			if t.type=="ai":t.difficulty=v.split(" · ")[1].to_lower())
		button(list,"×",624,y,36,39,func():players.remove_at(i);menu()).disabled=players.size()<=2
	if players.size()>4:list.get_parent().set_deferred("scroll_vertical",players.size()*48)
	button(p,"+  Add combatant",36,486,192,39,func():add_player();menu()).disabled=players.size()>=10
	if rules.format=="simultaneous":button(p,"Assign keys",240,486,172,39,key_menu)
	if FileAccess.file_exists(SAVE):button(p,"Resume campaign",492,486,204,39,load_game,"buy")
	label(p,"BATTLE SETTINGS",36,546,300,30,23,GOLD,true)
	label(p,"ERA",456,542,60,39,19,GOLD,true)
	widgets.era=options(p,eras.keys(),rules.era,516,542,180,func(v):
		rules.era=v
		menu())
	var i=0
	for k in ["rounds","format","teams","terrain"]:
		setting(p,k,36+i*168,582,156)
		i+=1
	button(p,"GAME SETTINGS",720,696,396,60,settings_menu,"gold")
	widgets.setup_error=label(p,"",36,650,660,40,16,"ff9784")
	start_button=button(p,"START LOCAL BATTLE",36,696,360,60,func():
		if rules.teams!="none" and players.all(func(t):return t.team==players[0].team):
			widgets.setup_error.text="Assign tanks to at least two teams."
			return
		for j in players.size():
			if players[j].name.strip_edges()=="":players[j].name=db.DEFAULT_NAMES[j]
		begin(players),"fire")
	button(p,"PLAY ONLINE",420,696,276,60,mg_menu,"blue")
	var shortcuts=[["← →","Aim",36],["↑ ↓","Power",174],["Shift","Fine aim",312],["F","Move",474],["Q / E","Weapon",594],["R","Battery",756],["Space","Fire",888],["Drag","Aim",1020]]
	if era.unit=="siege":
		shortcuts[4][1]="Spell"
		shortcuts[5][1]="Crystal"
		shortcuts[6][1]="Cast"
	for shortcut in shortcuts:
		var x=shortcut[2]
		var w=ceil(body.get_string_size(shortcut[0],HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)+24
		var key=panel(p,x,777,w,30,"262632",6)
		label(key,shortcut[0],0,0,w,30,17,WHITE,false,true)
		label(p,shortcut[1],x+w+9,777,90,30,17,MUTED)
	var board=[leaders,mg_leaders,remote][board_index]
	var row_height=28
	var b=panel(p,720,246,396,126+max(1,min(10,board.size()))*row_height,"0b0b12ee")
	label(b,"LEADERBOARD",18,6,360,30,23,GOLD,true)
	for idx in 3:
		var tab=button(b,["Local","MG Connect","Custom Server"][idx],[18,100,228][idx],42,[76,122,150][idx],39,func():board_index=idx;menu(),"gold" if board_index==idx else "")
		tab.add_theme_font_size_override("font_size",16)
	if board.is_empty():label(b,["No local records yet.","Complete an MG Connect match to rank.","Connect to a custom server for scores."][board_index],18,96,360,36,16,MUTED,false,true)
	for j in min(10,board.size()):
		var e=board[j]
		label(b,"%02d    %s"%[j+1,e.name],18,96+j*row_height,198,row_height,17)
		label(b,"%d pts    %d K"%[e.score,e.kills],222,96+j*row_height,156,row_height,17,GOLD).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

func setting(parent,k,x,y,w):
	var def={label="Turn timer (seconds, 0 = off)",choices=[0,15,30,45,60,90]} if k=="turnTime" else db.RULES[k]
	var current=room.settings if room.size() else rules
	var variant=eras.get(current.get("era","Modern"),eras.Modern)
	var caption=variant.level if k=="arms" else def.label
	if variant.unit=="siege":
		caption={"taunts":"Talking engines","tunneling":"Spell penetration"}.get(k,caption)
	label(parent,caption.to_upper(),x,y,w,24,16,MUTED)
	if def.has("choices"):
		options(parent,def.choices,current[k],x,y+25,w,func(v):
			if room.size():send({t="settings",settings={k:v}})
			else:
				rules[k]=v
				if screen=="menu":menu())
	else:
		var spin=put(parent,SpinBox.new(),x,y+25,w,39)
		spin.min_value=def.min
		spin.max_value=def.max
		spin.value=current[k]
		if screen=="settings":
			spin.size.x=w-6
			var background=panel(parent,x,y+25,w,39,"22222c",7)
			parent.move_child(background,spin.get_index())
			background.mouse_filter=Control.MOUSE_FILTER_IGNORE
			spin.get_line_edit().add_theme_stylebox_override("normal",box("00000000",7,"00000000"))
			spin.get_line_edit().add_theme_stylebox_override("focus",box("00000000",7,"bb8827"))
		else:
			spin.get_line_edit().add_theme_stylebox_override("normal",box("22222c",7))
		font(spin.get_line_edit(),18)
		spin.value_changed.connect(func(v):
			if room.size():send({t="settings",settings={k:int(v)}})
			else:rules[k]=int(v))

func settings_menu():
	change("settings")
	var p=panel(ui,192,18,1152,828,"101018f5",20)
	p.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	title(p,"GAME SETTINGS",0,18,1152)
	var columns=[
		{"Match":["rounds","format","order","teams","scoring"],"Tank chatter":["taunts","talkChance"]},
		{"Battlefield":["terrain","walls","windMode","environment","hostile"],"Ballistics":["gravity","drag"]},
		{"Arms & economy":["arms","startingCash","interest","market","computersBuy"],"Shell impacts":["tunneling","suspend"]}
	]
	for i in columns.size():
		var column=columns[i]
		var card=panel(p,36+i*366,108,348,606,"0b0b12ee")
		var y=12
		for section in column:
			if y>12:
				panel(card,18,y+6,312,2,"343440",0)
				y+=12
			var caption=section
			if (room.settings if room.size() else rules).get("era")=="Fantasy":
				caption={"Arms & economy":"Magic & economy","Tank chatter":"Crew chatter","Shell impacts":"Spell impacts"}.get(section,section)
			label(card,caption.to_upper(),18,y,312,30,23,GOLD,true)
			y+=36
			for k in column[section]:
				setting(card,k,18,y,312)
				y+=72
	if mg:setting(p,"turnTime",384,730,300)
	label(p,"MUSIC",36,732,240,24,16,MUTED)
	widgets.music=options(p,["Off","On"],"On" if music_enabled else "Off",36,757,240,func(v):
		music_enabled=v=="On"
		update_music()
		write_save(MUSIC_SAVE,music_enabled))
	if not mg:label(p,"Saved on this device",294,757,300,39,17,MUTED)
	button(p,"DONE",768,738,348,60,room_menu if room.size() else menu,"fire")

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
	button(p,"DONE",800,624,270,54,menu,"fire")

func save_game():
	write_save(SAVE,[rules,tanks,number,shopper,market,demand,keys])
	widgets.saved.text="Campaign saved"

func load_game():
	restore_campaign(read_save(SAVE,[]))

func restore_campaign(a):
	if a.size()!=7:return
	rules=a[0]
	if not rules.has("era"):rules.era="Modern"
	select_era()
	tanks=a[1]
	number=a[2]
	shopper=a[3]
	market=a[4]
	demand=a[5]
	keys=a[6]
	humans=tanks.filter(func(t):return t.type=="human")
	phase="shop"
	dealer_menu()

func dollars(amount):
	var digits=str(int(amount))
	for i in range(digits.length()-3,0,-3):
		digits=digits.insert(i,",")
	return "$"+digits

func shop_group(id):
	return catalog[id].get("school",catalog[id].family)

func dealer_card(list,t,id,x,y):
	var w=catalog[id]
	var cost=price(id)
	var owned=paid(t,id)
	var card=panel(list,x,y,344,162,"171720",12)
	label(card,w.name,16,9,216,32,25,WHITE,true)
	var stock=label(card,"×%d"%owned,232,9,96,28,18,"8af2af" if owned else MUTED)
	stock.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var desc=label(card,w.desc,16,39,312,44,16,MUTED)
	desc.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var pack="%d fuel"%quantity(id) if id=="fuel" else str(int(w.bundle))
	if w.has("school"):
		pack=("Spell" if guns.has(id) else "Gear")+"  ·  Lv %d  ·  ×%d"%[w.level,quantity(id)]
		stock.tooltip_text="Purchased stock only. Starter casts refill each round."
	label(card,"%s for %s"%[pack,dollars(cost)],16,86,312,24,17,GOLD)
	var can_sell=owned>=quantity(id)
	for buy in [true,false]:
		var caption="Buy" if buy else "Sell"
		if not buy and can_sell:caption+="  "+dollars(floor(cost*.8))
		var b=button(card,caption,178 if buy else 16,114,150,36,func():
			shop_scroll=list.get_parent().scroll_vertical
			trade(t,id,buy)
			if not online:dealer_menu(),"buy" if buy else "")
		b.disabled=(t.money<cost or (id=="autodefense" and owned>0)) if buy else not can_sell

func dealer_menu():
	change("shop")
	var t=tanks[mine] if online else humans[shopper]
	var p=panel(ui,192,18,1152,828,"101018f5",20)
	p.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	if era.unit=="siege":
		label(p,era.merchant.to_upper(),300,8,552,66,49,GOLD,true,true)
		label(p,"Magic level %d   ·   Purchased stock shown"%rules.arms,300,70,552,28,18,MUTED,false,true)
	else:title(p,era.merchant.to_upper(),0,18,1152)
	label(p,t.name.to_upper(),36,24,294,36,27,GOLD,true)
	label(p,"Round %d of %d  ·  Score %d"%[number+1,rules.rounds,t.score],36,60,294,24,17,MUTED)
	label(p,"BALANCE",846,18,270,24,16,MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	label(p,dollars(t.money),846,42,270,48,40,"8af2af",true).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	panel(p,36,102,1080,2,"343440",0)
	var families=["All schools" if era.unit=="siege" else "All equipment"]
	for id in catalog:
		if available(id) and not families.has(shop_group(id)):families.append(shop_group(id))
	if not family in families:family=families[0]
	options(p,families,family,36,120,344,func(v):family=v;shop_scroll=0;dealer_menu())
	if t.bag.get("autodefense",0):
		button(p,gear.autodefense.name,876,120,240,39,func():
			shop_scroll=widgets.list.get_parent().scroll_vertical
			equipment(t,true),"gold")
	var list=scroll(p,36,174,1082,546,0)
	var y=0
	for group in families.slice(1):
		if family!=families[0] and family!=group:continue
		label(list,group.to_upper(),0,y,400,30,23,GOLD,true)
		y+=36
		var i=0
		for id in catalog:
			if shop_group(id)!=group or not available(id):continue
			dealer_card(list,t,id,360*(i%3),y+int(i/3)*174)
			i+=1
		y+=ceili(i/3.)*174+6
	list.custom_minimum_size.y=y-18
	list.get_parent().set_deferred("scroll_vertical",shop_scroll)
	widgets.list=list
	panel(p,36,735,1080,2,"343440",0)
	if mg:button(p,"LEAVE",36,750,222,60,confirm_leave)
	if not online:
		button(p,"SAVE CAMPAIGN",36,750,288,60,save_game,"gold")
		widgets.saved=label(p,"",348,750,300,60,18,"78ec9a")
	button(p,"READY FOR BATTLE",768,750,348,60,func():
		shop_scroll=0
		if online:
			send({t="shopDone"})
			change("waiting")
			label(ui,"Waiting for commanders…",0,360,1536,80,36,GOLD,true,true)
			if mg:
				chat_controls()
				button(ui,"LEAVE",1230,766,252,60,confirm_leave)
		else:
			shopper+=1
			if shopper>=humans.size():start_round()
			else:dealer_menu(),"fire")

func equipment_field(parent,caption,y,choices,current,fn):
	label(parent,caption,18,y,360,24,16,MUTED)
	return options(parent,choices,current,18,y+25,360,fn)

func equipment_gear(parent,t,group,current,prep=false):
	var ids=[""]
	var names=["None"]
	for id in gear:
		if gear[id].family!=group:continue
		var count=int(t.bag.get(id,0))
		if count<=0 and (id!=current or prep or group!="Shields"):continue
		ids.append(id)
		var stock=" ×%d"%count
		if group=="Shields" and not prep and id==current:
			stock="  ·  Active  ·  %d spare"%count
		names.append(gear[id].name+stock)
	var selector=equipment_field(parent,group.to_upper(),48,names,names[max(0,ids.find(current))],func(v):
		equip(t,"shield" if group=="Shields" else "guidance",ids[names.find(v)])
		if group=="Shields" and not prep and not online:equipment(t))
	selector.disabled=ids.size()==1

func equipment(t,prep=false):
	change("equipment")
	var width=564 if prep else 882
	var height=576 if prep else 678
	var p=panel(ui,(1536-width)/2,(864-height)/2,width,height,"101018fa",20)
	p.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	title(p,gear.autodefense.name.to_upper() if prep else "EQUIPMENT",0,18,width)
	var player=label(p,t.name.to_upper(),36,108,width-72,32,24,Color(t.color).lightened(.26),true,prep)
	player.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var batteries=t.bag.get("battery",0)
	if not prep:
		player.size.x=390
		var stock="1 battery" if batteries==1 else "%d batteries"%batteries
		if era.unit=="siege":stock="%d crystals"%batteries
		var stats=label(p,"%d HP    ·    %d defense    ·    %s"%[t.health,t.shield,stock],432,108,414,32,18,WHITE)
		stats.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var defense=panel(p,84 if prep else 36,150,396,294,"0b0b12ee",12)
	label(defense,"ROUND START" if prep else "DEFENSE",18,12,360,30,23,GOLD,true)
	var simultaneous=rules.format=="simultaneous"
	if simultaneous and not prep:
		label(defense,"SHIELDS",18,48,360,24,16,MUTED)
		label(defense,"Set with %s before battle"%gear.autodefense.name,18,73,360,39,17)
	else:
		equipment_gear(defense,t,"Shields",t.auto_shield if prep else t.kind,prep)
	equipment_field(defense,"%s  ×%d"%[gear.parachute.name.to_upper(),t.bag.get("parachute",0)],130,["Off","On"],"On" if t.chute_on else "Off",func(v):equip(t,"parachute",v=="On"))
	equipment_field(defense,"FALL DAMAGE THRESHOLD",212,range(101),t.threshold,func(v):equip(t,"threshold",v))
	if not prep:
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
	button(p,"DONE",(width-300)/2,height-90,300,60,dealer_menu if prep else battle,"fire")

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
	var p=panel(ui,12,10,1512,92,"101018f5",15)
	p.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	for x in [270,450,670,954,1110]:
		panel(p,x,16,2,60,"343440",0)
	status_labels.name=label(p,"",18,12,168,36,26,WHITE,true)
	status_labels.name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	status_labels.hp=label(p,"",186,12,68,36,23,WHITE,true)
	status_labels.hp.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	status_labels.score=label(p,"",18,48,240,30,16,MUTED)
	label(p,"ANGLE",324,12,74,26,19,GOLD,true,true)
	status_labels.angle=label(p,"",324,38,74,40,30,WHITE,true,true)
	label(p,"POWER",504,9,114,24,19,GOLD,true,true)
	status_labels.power=label(p,"",504,32,114,31,22,WHITE,true,true)
	var track=put(p,ColorRect.new(),510,64,102,6)
	track.color=Color("393947")
	widgets.gauge=put(track,ColorRect.new(),0,0,102,6)
	widgets.gauge.color=Color("63db99")
	status_labels.weapon=label(p,"",724,12,178,36,24,GOLD,true,true)
	status_labels.ammo=label(p,"",724,48,178,30,17,WHITE,false,true)
	if era.unit=="siege":
		status_labels.weapon.mouse_filter=Control.MOUSE_FILTER_STOP
		status_labels.ammo.mouse_filter=Control.MOUSE_FILTER_STOP
	status_labels.wind=label(p,"",960,12,146,36,24,GOLD,true,true)
	status_labels.round=label(p,"",960,48,146,30,17,WHITE,false,true)
	for data in [["◀",282,1,0],["▶",400,-1,0],["−",462,0,-1],["+",620,0,1]]:
		var b=button(p,data[0],data[1],25,38,42,Callable())
		font(b,20)
		b.button_down.connect(func():
			var t=tanks[turn]
			if not controllable(t):return
			pressed_hold=Vector2(data[2],data[3])
			repeat_delay=0. if moving else .28
			if moving:drive_clock=1.
			else:
				t.a=clamp(round(t.a)+data[2],0,180)
				t.p=clamp(round(t.p)+5*data[3],0,1000))
		b.button_up.connect(func():pressed_hold=Vector2.ZERO)
	for d in [-1,1]:
		var cycle_button=button(p,"‹" if d<0 else "›",682 if d<0 else 904,25,38,42,func():
			if controllable(tanks[turn]):cycle(tanks[turn],d))
		font(cycle_button,28)
	widgets.drive=button(p,"",1124,9,108,34,drive_mode)
	widgets.equip=button(p,"Equipment",1240,9,118,34,func():
		if controllable(tanks[turn]):equipment(tanks[turn]))
	widgets.speed=button(p,str(speed)+"×",1124,49,54,34,func():speed=1 if speed==4 else speed*2;widgets.speed.text=str(speed)+"×")
	widgets.speed.visible=not online
	widgets.mute=button(p,"",1124 if online else 1186,49,108 if online else 90,34,func():muted=not muted)
	button(p,"Pause",1240 if online else 1284,49,118 if online else 74,34,pause_menu)
	widgets.fire=button(p,"CAST" if era.unit=="siege" else "FIRE",1374,16,120,60,func():
		if controllable(tanks[turn]):fire(tanks[turn]),"fire")
	widgets.supplies=panel(ui,12,110,286,36,"101018e8",9)
	widgets.supplies.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	widgets.supplies.mouse_filter=Control.MOUSE_FILTER_IGNORE
	status_labels.supplies=label(widgets.supplies,"",0,0,286,36,16,WHITE,false,true)
	build_standings()
	if online:chat_controls()
	if mg and mine<0:label(ui,"SPECTATING   ·   Play next match",510,116,516,36,20,GOLD,true,true)
	update_hud()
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

func covered_tanks(rect):
	var count=0
	for t in tanks:
		if t.alive and rect.intersects(Rect2(t.x-42,t.y-72,84,98)):count+=1
	return count

func build_standings():
	var sim=rules.format=="simultaneous"
	var width=402 if sim else 280
	var height=42+tanks.size()*36
	# Keep the panel stable during play and leave room for online chat.
	var right=1524-width
	var left=492 if online else 12
	var best=Rect2(right,852-height,width,height)
	var hits=covered_tanks(best)
	for x in [left,right-width-12,left+width+12]:
		if not hits:break
		if x<left or x>right:continue
		var bottom=798 if x<936 and x+width>600 else 852
		var candidate=Rect2(x,bottom-height,width,height)
		var overlaps=covered_tanks(candidate)
		if overlaps<hits:
			hits=overlaps
			best=candidate
	var board=panel(ui,best.position.x,best.position.y,width,height,"101018e8",12)
	widgets.board=board
	board.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	board.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label(board,"STANDINGS",14,6,148,26,19,GOLD,true)
	var value_width=210 if sim else 88
	label(board,("POWER  /  SPELL" if era.unit=="siege" else "POWER  /  WEAPON") if sim else "SCORE",width-value_width-14,6,value_width,26,19,GOLD,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	widgets.rows=[]
	for i in tanks.size():
		var y=34+36*i
		var chip=put(board,ColorRect.new(),14,y+6,12,12)
		var name_label=label(board,"",34,y,140,24,16)
		name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var value=label(board,"",width-value_width-14,y,value_width,24,16)
		value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		var track=put(board,ColorRect.new(),34,y+25,width-48,3)
		track.color=Color("393947")
		var health=put(track,ColorRect.new(),0,0,width-48,3)
		for item in [chip,track,health]:item.mouse_filter=Control.MOUSE_FILTER_IGNORE
		widgets.rows.append({chip=chip,player=name_label,value=value,health=health})

func update_standings():
	widgets.board.modulate.a=.32 if covered_tanks(widgets.board.get_rect()) else 1.
	var board=tanks.duplicate()
	board.sort_custom(func(a,b):return a.score>b.score)
	for i in board.size():
		var u=board[i]
		var row=widgets.rows[i]
		row.chip.color=Color(u.color)
		var team="T%d  "%(u.team+1) if rules.teams!="none" else ""
		row.player.text=team+u.name
		row.player.modulate=Color(GOLD if u.id==turn else (WHITE if u.alive else MUTED))
		row.value.text="%d  ·  %s"%[round(u.p),guns[u.weapon].name] if rules.format=="simultaneous" else ("Ready" if u.locked else str(int(u.score)))
		row.health.size.x=row.health.get_parent().size.x*clamp(u.health/100.,0.,1.)
		row.health.color=Color("63db99" if u.health>60 else ("f2c94c" if u.health>30 else "ff5e57"))

func update_hud():
	if screen!="battle" or not tanks.size():return
	update_standings()
	var t=tanks[turn]
	status_labels.name.text=t.name
	status_labels.name.modulate=Color(t.color).lightened(.26)
	status_labels.hp.text="%d HP"%t.health
	status_labels.hp.modulate=Color("ff7060" if t.health<=30 else "84edaa")
	var chutes=t.bag.get("parachute",0)
	var batteries=t.bag.get("battery",0)
	widgets.supplies.visible=chutes>0 or batteries>0
	if widgets.supplies.visible:
		var shortcut="" if not online and rules.format=="simultaneous" else "  [R]"
		status_labels.supplies.text=("Feathers ×%d  ·  Crystals ×%d%s" if era.unit=="siege" else "Chutes ×%d    ·    Battery ×%d%s")%[chutes,batteries,shortcut]
	status_labels.score.text="%d pts · %s · %d def"%[t.score,dollars(t.money),t.shield]
	status_labels.angle.text="%d°"%round(t.a)
	widgets.gauge.size.x=round(widgets.gauge.get_parent().size.x*t.p/1000.)
	widgets.gauge.visible=t.p>0
	status_labels.power.text="%d / 1000"%round(t.p)
	status_labels.weapon.text=guns[t.weapon].name
	var amount="∞" if t.weapon==era.basic else str(int(t.bag.get(t.weapon,0)))
	status_labels.ammo.text=amount+(" casts" if era.unit=="siege" else " ammo")
	if era.unit=="siege":
		status_labels.weapon.tooltip_text=guns[t.weapon].desc
		status_labels.ammo.tooltip_text="%d free · %d paid"%[t.free_casts.get(t.weapon,0),paid(t,t.weapon)] if t.weapon!=era.basic else "Unlimited"
		var size=20 if guns[t.weapon].name.length()>12 else 24
		if status_labels.weapon.get_theme_font_size("font_size")!=size:
			status_labels.weapon.add_theme_font_size_override("font_size",size)
	status_labels.wind.text="WIND  %+d"%wind if wind else "CALM"
	status_labels.round.text="Round %d/%d"%[number,rules.rounds]
	widgets.mute.text="SFX Off" if muted else "SFX On"
	widgets.drive.text="Aim [F]" if moving else ("Wind %d" if era.unit=="siege" else "Fuel %d")%t.bag.get("fuel",0)
	widgets.drive.tooltip_text="Return to aiming (F)" if moving else ("Move with a Wind Charm (F)" if era.unit=="siege" else "Drive with fuel (F)")
	if rules.format=="simultaneous":widgets.drive.tooltip_text="Driving unavailable in simultaneous battles"
	widgets.drive.modulate=Color(GOLD) if moving else Color.WHITE
	for k in ["fire","drive","equip"]:widgets[k].disabled=not controllable(t)
	widgets.drive.disabled=widgets.drive.disabled or rules.format=="simultaneous"
	widgets.fire.disabled=widgets.fire.disabled or moving

func pause_menu():
	change("pause")
	var height=448 if online else 408
	var p=panel(ui,468,(864-height)/2,600,height,"101018fa",20)
	p.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	title(p,"ONLINE MATCH" if online else "PAUSED",0,24,600)
	var summary="ROUND %d OF %d    ·    %s"%[number,rules.rounds,rules.format.to_upper()]
	label(p,summary,24,118,552,32,23,GOLD,true,true)
	if online:
		label(p,"The battle continues while this menu is open.",24,154,552,30,18,WHITE,false,true)
	panel(p,48,height-240,504,2,"343440",0)
	button(p,"RESUME",48,height-214,504,60,battle,"fire")
	button(p,("END SESSION" if mg.authority else "LEAVE MATCH") if mg else "MAIN MENU",48,height-138,504,60,menu,"blue")
	var key=panel(p,210,height-54,54,30,"262632",6)
	label(key,"Esc",0,0,54,30,17,WHITE,false,true)
	label(p,"Resume battle",276,height-54,150,30,17,MUTED)

var bot_level="medium"
var server_board
var lobby_name="Open battle"
var code=""
var trail_map={}
var deadline=0.
var net_error=""
var local_rules={}

func online_menu():
	change("online")
	var height=804 if joined else 390
	var p=panel(ui,192,(864-height)/2,1152,height,"101018fa",20)
	p.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	title(p,"CUSTOM SERVER",0,18,1152)
	var server=panel(p,36,114,1080,144,"0b0b12ee",12)
	label(server,"COMMANDER",18,12,252,28,22,GOLD,true)
	label(server,"GAME SERVER",288,12,510,28,22,GOLD,true)
	field(server,nickname,18,48,252,func(v):nickname=v)
	field(server,address,288,48,516 if joined else 774,func(v):address=v.strip_edges(),180)
	var status=network_status if network_status else "Enter the WebSocket address from your host, including the server path."
	widgets.net=label(server,status,18,96,1044,34,17,"8af2af" if joined else MUTED)
	button(p,"BACK",36,height-90,222,60,menu if joined else mg_menu)
	if not joined:
		button(p,"CONNECT",768,height-90,348,60,connect_game,"fire")
		return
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

func connect_game():
	if not (address.begins_with("ws://") or address.begins_with("wss://")):
		widgets.net.text="Use ws:// or wss:// and include the server path."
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
	var editing=screen=="room" and is_instance_valid(chat_line) and chat_line.has_focus()
	var draft=chat_line.text if screen=="room" and is_instance_valid(chat_line) else ""
	change("room")
	var p=panel(ui,192,18,1152,828,"101018fa",20)
	p.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	title(p,"BATTLE LOBBY",0,18,1152)
	if mg:
		label(p,"MG CONNECT",36,114,186,36,22,"8af2af",true)
		label(p,room.code,246,114,422,36,23,GOLD,true,true)
		var copy=button(p,"Copy invite",696,112,158,39,func():DisplayServer.clipboard_set(room.code),"gold")
		copy.pressed.connect(func():copy.text="Copied!")
		button(p,"Edit name",870,112,246,39,edit_name)
	else:
		var room_label=label(p,room.name,36,114,666,36,24)
		room_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		label(p,room.stage.to_upper(),708,114,168,36,22,"8af2af",true,true)
		label(p,"CODE   "+room.code,876,114,240,36,26,GOLD,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var host=room.hostId==my_id
	var members=room.members+room.bots
	var roster=panel(p,36,162,648,552,"0b0b12ee",12)
	label(roster,"COMMANDERS",18,12,246,30,23,GOLD,true)
	label(roster,"STATUS",282,12,130,30,23,GOLD,true)
	if room.settings.teams!="none":label(roster,"TEAM",414,12,84,30,23,GOLD,true)
	var list=scroll(roster,18,54,612,354 if host else 414,members.size()*50)
	for i in members.size():
		var m=members[i]
		var bot=m.has("difficulty")
		var tag=m.difficulty if bot else ("Watching" if m.spectator else ("Ready" if m.vote else "Waiting"))
		if m.id==my_id:
			ready_vote=m.vote
			mg_watch=m.spectator
		var y=i*50
		var chip=panel(list,0,y+10,20,20,m.color,5)
		chip.get_theme_stylebox("panel").set_border_width_all(0)
		var player=label(list,m.name,32,y,166 if room.hostId==m.id else 220,40,18)
		player.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if room.hostId==m.id:label(list,"HOST",204,y,54,40,18,GOLD,true)
		label(list,tag.capitalize(),264,y,126,40,17,"8af2af" if tag=="Ready" else MUTED)
		if room.settings.teams!="none":
			if host:options(list,range(10),m.get("team",0),396,y,72,func(v):send({t="team",id=m.id,team=v}))
			else:label(list,str(int(m.get("team",0))),396,y,72,40,17)
		if host and bot:button(list,"Remove",480,y,114,39,func():send({t="removeBot",id=m.id}))
	if host:
		options(roster,db.DIFFICULTY.keys()+db.PERSONAS+["unknown"],bot_level,18,432,210,func(v):bot_level=v)
		button(roster,"Add bot",240,432,174,39,func():send({t="addBot",difficulty=bot_level}))
		button(roster,"Settings",426,432,204,39,settings_menu,"gold")
	button(roster,"Change color",18,492,210,39,func():send({t="color"}))
	widgets.net=label(roster,network_status,240,486,390,51,16,MUTED)
	widgets.net.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if mg:button(p,"END ROOM" if host else "LEAVE ROOM",36,738,252,60,confirm_leave)
	else:button(p,"LEAVE ROOM",36,738,252,60,func():send({t="leaveRoom"}))
	if mg:
		label(p,"ERA",332,748,64,38,20,GOLD,true)
		if host:
			widgets.era=options(p,eras.keys(),room.settings.era,392,748,180,func(v):send({t="settings",settings={era=v}}))
		else:label(p,room.settings.era,392,748,180,39,21,WHITE,true)
		var current=eras[room.settings.era]
		label(p,current.level+" "+str(int(room.settings.arms)),588,748,174,39,17,MUTED)
	var vote=button(p,"WITHDRAW VOTE" if ready_vote else "VOTE TO START",768,738,348,60,func():send({t="vote",on=not ready_vote}),"fire")
	if mg and mg_watch:
		vote.text="WAITING FOR A SEAT"
		vote.disabled=true
	chat_controls()
	chat_line.text=draft
	if editing:
		chat_line.grab_focus()
		chat_line.caret_column=draft.length()

func chat_controls():
	var lobby=screen=="room"
	var w=414 if lobby else 464
	var h=498 if lobby else 125
	var bg=panel(ui,894 if lobby else 16,180 if lobby else 666,w,h+54,"0b0b12ee" if lobby else "070812ba")
	if lobby:
		bg.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		label(bg,"ROOM CHAT",18,12,360,30,23,GOLD,true)
	var top=54 if lobby else 10
	chat_log=put(bg,RichTextLabel.new(),12,top,w-24,h-top-2)
	chat_log.add_theme_font_override("normal_font",body)
	chat_log.add_theme_font_size_override("normal_font_size",17)
	if lobby:chat_log.add_theme_constant_override("line_separation",6)
	chat_log.scroll_following=true
	chat_log.text="\n".join(messages)
	chat_line=field(bg,"",10,h+3,w-20,func(_v):pass,200)
	chat_line.placeholder_text="Type a message and press Enter" if lobby else "T   ·   Type here to chat"
	chat_line.text_submitted.connect(func(v):
		if v.strip_edges():send({t="chat",text=v})
		chat_line.clear())

func message_line(m):
	messages.append(str(m.get("from","Room"))+"  ·  "+str(m.text))
	if messages.size()>60:messages.pop_front()
	if is_instance_valid(chat_log):chat_log.text="\n".join(messages)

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
	if deadline and screen=="battle":
		status_labels.round.text="R%d  ·  %ds"%[number,max(0,ceil(deadline-Time.get_unix_time_from_system()))]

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
			messages=[]
			for c in room.chat:message_line(c)
			if not online and screen!="settings" and (not mg or room.stage=="lobby"):room_menu()
		"chat":message_line(m)
		"error":
			network_status=m.msg
			if widgets.has("net"):widgets.net.text=m.msg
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
			else:
				change("waiting")
				label(ui,"Waiting for commanders…",0,372,1536,64,34,GOLD,true,true)
				if mg:
					chat_controls()
					button(ui,"LEAVE",1230,766,252,60,confirm_leave)
		"roundOver","gameOver":score_menu()

func snapshot(m):
	if not online or not tanks.size():return
	# The opening shop has inventory but no battlefield or turn yet.
	if m.phase=="shop":
		phase="shop"
		number=int(m.round)
		var changed=market!=m.marketPrices
		market=m.marketPrices
		for st in m.tanks:
			var t=tanks[int(st.id)]
			var bag=st.inv.merged(st.items)
			bag[era.basic]=999999
			t.free_casts=st.get("freeCasts",{})
			if t.id==mine and (t.money!=st.money or t.bag!=bag):changed=true
			t.merge({money=st.money,score=st.score,bag=bag,auto_shield=st.defense,threshold=st.threshold,chute_on=st.parachuteOn},true)
		if changed and screen=="shop":
			shop_scroll=widgets.list.get_parent().scroll_vertical
			dealer_menu()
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

func mg_menu():
	change("online")
	var p=panel(ui,192,160,1152,544,"101018fa",20)
	title(p,"PLAY ONLINE",0,12,1152)
	label(p,"MG CONNECT",36,114,350,36,26,GOLD,true)
	label(p,"Private match  ·  Up to 8 people",412,114,704,36,19,MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var card=panel(p,36,162,1080,144,"0b0b12ee")
	label(card,"COMMANDER",18,12,260,30,20,GOLD,true)
	label(card,"INVITE CODE",306,12,420,30,20,GOLD,true)
	field(card,nickname,18,48,270,func(v):nickname=v)
	var entry=field(card,mg_code,306,48,478,func(v):mg_code=v,48)
	entry.placeholder_text="MG-XXXX-XXXX-XXXX-XXXX-XXXX"
	entry.text_submitted.connect(func(_v):start_mg(false))
	widgets.invite=entry
	var join_button=button(card,"JOIN BY INVITE",802,37,260,60,func():start_mg(false),"fire")
	join_button.disabled=mg!=null
	widgets.net=label(card,network_status if network_status else "Use a private invite from someone you trust. No account needed to join.",18,96,1044,36,17,MUTED)
	if mg:
		entry.editable=false
		button(p,"CANCEL",36,448,222,60,func():mg_end(""))
		return
	if mg_grant:
		button(p,"HOST ONLINE",36,330,280,60,func():start_mg(true),"gold")
	else:
		label(p,"To host, sign in to MG Launcher and select Host online on the Heavy Ordnance card.",36,328,1080,42,19,WHITE)
	if Session.Link.clean_code(mg_code) and read_save(MG_REJOIN,{}).get("code")==Session.Link.clean_code(mg_code):button(p,"REJOIN",872,328,244,60,func():start_mg(false),"blue")
	panel(p,36,415,1080,2,"343440",0)
	button(p,"BACK",36,448,222,60,menu)
	button(p,"CUSTOM SERVER",768,448,348,60,func():network_status="";online_menu(),"blue")
	if not mg_code:entry.grab_focus()

func start_mg(hosting):
	if mg:return
	if not hosting and not Session.Link.clean_code(mg_code):
		widgets.net.text="Paste the full invite code, including all five groups."
		return
	nickname=nickname.strip_edges().left(16)
	if not nickname or nickname=="You":nickname="Host" if hosting else "Guest"
	mg=new_session()
	mg.message.connect(mg_message)
	mg.ended.connect(mg_end)
	mg.status.connect(mg_status)
	network_status="Opening a private lobby…" if hosting else "Connecting to the host…"
	mg_menu()
	if hosting:mg.host(mg_grant,nickname)
	else:
		var saved=read_save(MG_REJOIN,{})
		var token=saved.get("ticket","") if saved.get("code")==Session.Link.clean_code(mg_code) else ""
		mg.join(mg_code,nickname,token)

func mg_status(text):
	network_status=text
	if widgets.has("net"):widgets.net.text=text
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
		if not mg:return
		if not host:
			write_save(MG_REJOIN,{})
			mg_code=""
		mg.leave())
	mg_confirm.canceled.connect(mg_confirm.queue_free)
	mg_confirm.popup_centered()

func edit_name():
	var dialog=ConfirmationDialog.new()
	dialog.title="Commander name"
	dialog.ok_button_text="Save"
	add_child(dialog)
	var input=field(dialog,nickname,12,12,280,func(_v):pass)
	input.custom_minimum_size=Vector2(280,39)
	dialog.confirmed.connect(func():
		if mg and input.text.strip_edges():
			nickname=input.text.strip_edges()
			send({t="rename",name=nickname})
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
	input.grab_focus()
	input.select_all()

func new_session():
	return Session.new()
