extends "res://display.gd"
var ui=Control.new()
var status_labels={}
var family="All equipment"
var shop_scroll=0
var rebind=-1
var leaders=[]
var remote=[]
var show_remote=false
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
	for item in list:o.add_item(str(item).capitalize())
	o.select(max(0,list.find(selected)))
	o.focus_mode=Control.FOCUS_NONE
	o.add_theme_stylebox_override("normal",box("22222c",7))
	font(o,17)
	font(o.get_popup(),18)
	o.item_selected.connect(func(i):fn.call(list[i]))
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
	if online and local_rules.size():rules=local_rules
	if joined:send({t="leaveRoom"})
	if peer:peer.close()
	peer=null
	moving=false
	held.clear()
	online=false
	joined=false
	room={}
	tanks=[]
	phase="menu"
	sky=1
	change("menu")
	var p=panel(ui,192,18,1152,828,"101018f5",20)
	title(p,"HEAVY",0,6,1152)
	title(p,"ORDNANCE",0,84,1152)
	label(p,"v0.4.0",0,181,1152,24,15,MUTED,false,true)
	label(p,"Artillery duel  ·  destructible worlds  ·  ruthless robots",0,210,1152,33,21,MUTED,false,true)
	heading(p,"Combatants",34,263)
	var list=scroll(p,34,300,686,185,players.size()*46)
	for i in players.size():
		var t=players[i]
		var y=i*46
		var color=button(list,"",0,y,33,36,func():
			var pool=db.TEAM_COLORS.map(func(c):return c.hex)
			var n=pool.find(t.color)
			for j in range(1,11):
				var test=pool[(n+j)%10]
				if not players.any(func(u):return u.color==test):
					t.color=test
					break
			menu())
		for k in ["normal","hover"]:color.add_theme_stylebox_override(k,box(t.color,8,"ffffff88"))
		var team=rules.teams!="none"
		field(list,t.name,42,y,308 if team else 398,func(v):t.name=v)
		if team:options(list,["A","B","C","D","E","F","G","H","I","J"],char(65+t.team),446-90,y,84,func(v):t.team=v.unicode_at(0)-65)
		var choices=["Human"]+db.DIFFICULTY.keys().map(func(k):return "AI · "+k.capitalize())+ (db.PERSONAS+["unknown"]).map(func(k):return "AI · "+k.capitalize())
		options(list,choices,"Human" if t.type=="human" else "AI · "+t.difficulty.capitalize(),448,y,166,func(v):
			t.type="human" if v=="Human" else "ai"
			if t.type=="ai":t.difficulty=v.split(" · ")[1].to_lower())
		button(list,"×",622,y,34,37,func():players.remove_at(i);menu()).disabled=players.size()<=2
	if players.size()>4:list.get_parent().set_deferred("scroll_vertical",players.size()*46)
	button(p,"+  Add combatant",34,490,179,39,func():add_player();menu()).disabled=players.size()>=10
	if rules.format=="simultaneous":button(p,"Assign keys",227,490,172,39,key_menu)
	if FileAccess.file_exists(SAVE):button(p,"Resume campaign",493,490,195,39,load_game,"buy")
	heading(p,"Battle settings",34,542)
	var i=0
	for k in ["rounds","format","teams","terrain"]:
		setting(p,k,34+i*166,578,155)
		i+=1
	button(p,"Game Settings",718,733,400,56,settings_menu,"gold")
	widgets.setup_error=label(p,"",34,658,655,40,16,"ff9784")
	start_button=button(p,"START LOCAL BATTLE",34,733,376,56,func():
		if rules.teams!="none" and players.all(func(t):return t.team==players[0].team):
			widgets.setup_error.text="Assign tanks to at least two teams."
			return
		for j in players.size():
			if players[j].name.strip_edges()=="":players[j].name=db.DEFAULT_NAMES[j]
		begin(players),"fire")
	button(p,"PLAY ONLINE",423,733,266,56,online_menu,"blue")
	label(p,"← → aim  ·  ↑ ↓ power  (Shift = fine)  ·  F move with fuel  ·  Q/E weapon  ·  R battery  ·  Space fire  ·  or drag to aim",44,795,1020,28,15,MUTED)
	var row_height=31
	var b=panel(p,718,251,400,143+min(10,(remote if show_remote else leaders).size())*row_height,"0b0b12ee")
	heading(b,"Leaderboard",16,10,350)
	button(b,"Local",16,45,181,39,func():show_remote=false;menu(),"" if show_remote else "gold")
	button(b,"Online",203,45,181,39,func():show_remote=true;menu(),"gold" if show_remote else "")
	var board=remote if show_remote else leaders
	if board.is_empty():label(b,"Connect in Play Online to fetch scores." if show_remote else "No local records yet.",16,96,376,30,16,MUTED)
	for j in min(10,board.size()):
		var e=board[j]
		label(b,"%02d    %s"%[j+1,e.name],16,96+j*row_height,218,row_height)
		label(b,"%d pts    %d K"%[e.score,e.kills],241,96+j*row_height,152,row_height,17,GOLD)

func setting(parent,k,x,y,w):
	var def=db.RULES[k]
	var current=room.settings if room.size() else rules
	label(parent,def.label.to_upper(),x,y,w,24,14,MUTED)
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
		font(spin.get_line_edit(),18)
		spin.value_changed.connect(func(v):
			if room.size():send({t="settings",settings={k:int(v)}})
			else:rules[k]=int(v))

func settings_menu():
	change("settings")
	var p=panel(ui,250,37,1036,790)
	heading(p,"Game Settings",36,24)
	var i=0
	for k in db.RULES:
		setting(p,k,36+i%3*325,78+int(i/3)*87,301)
		i+=1
	label(p,"MUSIC",36,695,301,24,14,MUTED)
	widgets.music=options(p,["Off","On"],"On" if music_enabled else "Off",36,720,301,func(v):
		music_enabled=v=="On"
		update_music()
		write_save(MUSIC_SAVE,music_enabled))
	button(p,"DONE",716,707,292,55,room_menu if room.size() else menu,"fire")

func key_menu():
	change("keys")
	var p=panel(ui,210,75,1116,714)
	heading(p,"Simultaneous controls",36,26)
	var list=players.filter(func(t):return t.type=="human")
	var names=["Left","Right","Power +","Power −","Weapon","Fire"]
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
	var a=read_save(SAVE,[])
	if a.size()!=7:return
	rules=a[0]
	tanks=a[1]
	number=a[2]
	shopper=a[3]
	market=a[4]
	demand=a[5]
	keys=a[6]
	humans=tanks.filter(func(t):return t.type=="human")
	phase="shop"
	dealer_menu()

func dealer_menu():
	change("shop")
	var t=tanks[mine] if online else humans[shopper]
	var p=panel(ui,320,18,896,828)
	label(p,t.name.to_upper()+"  ·  ARMS DEALER",30,18,600,38,31,GOLD,true)
	label(p,"$%d"%t.money,670,18,207,38,31,"8af2af",true,true)
	label(p,"Next up   ·   Round %d of %d   ·   Score %d"%[number+1,rules.rounds,t.score],31,60,550,27,16,MUTED)
	var families=["All equipment"]
	for id in catalog:
		if available(id) and not families.has(catalog[id].family):families.append(catalog[id].family)
	if not family in families:family=families[0]
	options(p,families,family,30,99,260,func(v):family=v;shop_scroll=0;dealer_menu())
	if t.bag.get("autodefense",0):button(p,"Auto defense",623,98,241,40,func():equipment(t,true))
	var list=scroll(p,30,153,845,575,0)
	var y=0
	for group in families.slice(1):
		if family!="All equipment" and family!=group:continue
		heading(list,group,0,y)
		y+=35
		var i=0
		for id in catalog:
			var w=catalog[id]
			if w.family!=group or not available(id):continue
			var card=panel(list,276*(i%3),y+int(i/3)*143,266,133,"1b1c25")
			label(card,w.name,12,5,185,31,22,"afcaff",true)
			label(card,"×%d"%t.bag.get(id,0),204,5,58,30,16,MUTED)
			var desc=label(card,w.desc,12,34,240,37,14)
			desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			label(card,"$%d for %d"%[price(id),w.bundle],12,69,244,23,15,MUTED)
			for buy in [true,false]:
				var b=button(card,"Buy" if buy else "Sell",135 if buy else 12,94,118,32,func():
					shop_scroll=list.get_parent().scroll_vertical
					trade(t,id,buy)
					if not online:dealer_menu(),"buy" if buy else "")
				b.disabled=t.money<price(id) if buy else t.bag.get(id,0)<quantity(id)
			i+=1
		y+=ceili(i/3.)*143+15
	list.custom_minimum_size.y=y
	list.get_parent().set_deferred("scroll_vertical",shop_scroll)
	widgets.list=list
	if not online:
		button(p,"Save campaign",30,756,175,44,save_game)
		widgets.saved=label(p,"",217,757,190,44,16,"78ec9a")
	button(p,"READY FOR BATTLE",546,751,320,56,func():
		shop_scroll=0
		if online:
			send({t="shopDone"})
			change("waiting")
			label(ui,"Waiting for commanders…",0,360,1536,80,36,GOLD,true,true)
		else:
			shopper+=1
			if shopper>=humans.size():start_round()
			else:dealer_menu(),"fire")

func equipment(t,prep=false):
	change("equipment")
	var p=panel(ui,468,124,600,616)
	heading(p,"Equipment  ·  "+t.name,30,22)
	var y=80
	for group in ["Shields","Guidance"]:
		if group=="Guidance" and prep:continue
		if group=="Shields" and rules.format=="simultaneous" and not prep:continue
		var ids=[""]
		var names=["None"]
		for id in gear:
			if gear[id].family==group and t.bag.get(id,0):
				ids.append(id)
				names.append(gear[id].name+" ×"+str(int(t.bag[id])))
		label(p,group,30,y,210,40)
		var current=(t.auto_shield if prep else t.kind) if group=="Shields" else t.guide
		options(p,names,names[max(0,ids.find(current))],252,y,316,func(v):equip(t,"shield" if group=="Shields" else "guidance",ids[names.find(v)]))
		y+=60
	if not prep:
		var others=live().filter(func(u):return u!=t)
		var names=["None"]+others.map(func(u):return u.name)
		label(p,"Target",30,y,205,40)
		options(p,names,tanks[t.target].name if t.target!=null else "None",252,y,316,func(v):equip(t,"target",null if v=="None" else others[names.find(v)-1].id))
		y+=60
		if t.bag.get("trigger",0) and rules.format!="simultaneous":
			label(p,"Contact trigger",30,y,205,40)
			options(p,["Off","On"],"On" if t.contact else "Off",252,y,316,func(v):equip(t,"trigger",v=="On"))
			y+=60
		label(p,"Energy cells",30,y,205,40)
		options(p,range(10),t.energy,252,y,316,func(v):equip(t,"energy",v))
		y+=60
		button(p,"Repair  +10 HP   ·   %d batteries"%t.bag.get("battery",0),30,y,538,40,func():equip(t,"battery",true);equipment(t))
		y+=60
	label(p,"Parachutes ×%d"%t.bag.get("parachute",0),30,y,205,40)
	options(p,["Off","On"],"On" if t.chute_on else "Off",252,y,316,func(v):equip(t,"parachute",v=="On"))
	label(p,"Damage threshold",30,y+60,205,40)
	options(p,range(101),t.threshold,252,y+60,316,func(v):equip(t,"threshold",v))
	button(p,"DONE",300,536,268,54,dealer_menu if prep else battle,"fire")

func score_menu():
	change("score")
	var final=number>=rules.rounds
	var ranked=ranks()
	if final and not online:
		for t in humans:
			var old=leaders.filter(func(e):return e.name.to_lower()==t.name.to_lower())
			if old.size() and (old[0].score>t.score or (old[0].score==t.score and old[0].kills>=t.kills)):continue
			if old.size():leaders.erase(old[0])
			leaders.append({name=t.name,score=t.score,kills=t.kills,rounds=number})
		leaders.sort_custom(func(a,b):return a.score>b.score if a.score!=b.score else a.kills>b.kills)
		leaders=leaders.slice(0,10)
		write_save(BOARD,leaders)
	var p=panel(ui,310,65,916,734)
	label(p,"CAMPAIGN RESULTS" if final else "ROUND %d COMPLETE"%number,36,20,800,64,44,GOLD,true)
	var survivors=live()
	var win="Draw" if survivors.is_empty() else ", ".join(survivors.map(func(t):return t.name))+" survived"
	label(p,win,36,89,845,40,22)
	if rules.teams!="none":
		var teams={}
		for t in tanks:teams[t.team]=teams.get(t.team,0)+(worth(t) if rules.scoring=="greedy" else t.score)
		var totals=[]
		for k in teams:totals.append("%s   %d"%[char(65+k),teams[k]])
		label(p,"Teams     "+"     ".join(totals),36,127,845,28,17,GOLD)
	for i in range(-1,ranked.size()):
		var t=ranked[i]
		var row=["Commander","Score","Kills","Wins","Cash","Worth"] if i<0 else [t.name,t.score,t.kills,t.wins,t.money,worth(t)]
		for j in 6:label(p,row[j],[36,306,423,510,602,737][j],207+i*41,260 if not j else 135,37,19,GOLD if i<0 else (t.color if not j else WHITE))
	if final and not online:button(p,"PLAY AGAIN",36,650,300,56,func():begin(players),"blue")
	if not online and not final and humans.is_empty():
		get_tree().create_timer(4).timeout.connect(func():
			if screen=="score" and is_instance_valid(p):shop())
	if not online or final:button(p,"MAIN MENU" if final else "ARMS DEALER",559,650,322,56,menu if final else shop,"fire")

func battle():
	change("battle")
	var p=panel(ui,10,10,1516,93,"0c0b16eb")
	panel(p,409,33,133,29,"282438",6)
	widgets.gauge=panel(p,409,33,133,29,"397960",6)
	for spec in [["name",18,8,198,23],["score",18,45,225,16],["angle",266,28,73,21],["power",409,28,135,20],["weapon",650,7,169,22],["ammo",650,46,169,16],["wind",923,11,122,20],["round",923,47,122,17]]:
		status_labels[spec[0]]=label(p,"",spec[1],spec[2],spec[3],34,spec[4],WHITE,spec[4]>=20,true)
	for data in [["◀",227,1,0],["▶",339,-1,0],["−",373,0,-1],["+",548,0,1]]:
		var b=button(p,data[0],data[1],28,34,38,Callable())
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
	for d in [-1,1]:button(p,"‹" if d<0 else "›",607 if d<0 else 821,28,37,38,func():
		if controllable(tanks[turn]):cycle(tanks[turn],d))
	widgets.drive=button(p,"F",867,28,50,38,drive_mode)
	widgets.equip=button(p,"Equipment",1051,27,120,40,func():
		if controllable(tanks[turn]):equipment(tanks[turn]))
	widgets.speed=button(p,str(speed)+"×",1180,27,49,40,func():speed=1 if speed==4 else speed*2;widgets.speed.text=str(speed)+"×")
	widgets.speed.visible=not online
	widgets.mute=button(p,"Off" if muted else "♫",1237,27,50,40,func():muted=not muted;widgets.mute.text="Off" if muted else "♫")
	button(p,"Ⅱ",1296,27,48,40,pause_menu)
	widgets.fire=button(p,"FIRE",1355,19,145,55,func():
		if controllable(tanks[turn]):fire(tanks[turn]),"fire")
	if online:chat_controls()
	update_hud()
	if clock<.1:say("ROUND "+str(int(number)))

func controllable(t):
	return t.type=="human" and eligible(t)

func drive_mode():
	drive_clock=0.
	if controllable(tanks[turn]) and rules.format!="simultaneous":
		if tanks[turn].bag.get("fuel",0)<1:
			say("BUY FUEL AT THE ARMS DEALER")
			moving=false
		else:moving=not moving

func update_hud():
	if screen!="battle" or not tanks.size():return
	var t=tanks[turn]
	status_labels.name.text=t.name+"   "+str(int(t.health))+" HP"
	status_labels.name.modulate=Color(t.color).lightened(.26)
	status_labels.score.text="%d pts · $%d · %d def"%[t.score,t.money,t.shield]
	status_labels.angle.text="%d°"%round(t.a)
	widgets.gauge.size.x=max(16,t.p*.133)
	widgets.gauge.visible=t.p>0
	status_labels.power.text="%d / 1000"%round(t.p)
	status_labels.weapon.text=guns[t.weapon].name
	status_labels.weapon.modulate=Color("ffad62")
	status_labels.ammo.text="∞ ammo" if t.weapon=="baby" else "%d ammo"%t.bag.get(t.weapon,0)
	status_labels.wind.text="WIND  %+d"%wind
	status_labels.round.text="Round %d/%d"%[number,rules.rounds]
	widgets.drive.text="%d F"%t.bag.get("fuel",0)
	widgets.drive.modulate=Color(GOLD) if moving else Color.WHITE
	for k in ["fire","drive","equip"]:widgets[k].disabled=not controllable(t)
	widgets.fire.disabled=widgets.fire.disabled or moving

func pause_menu():
	change("pause")
	var p=panel(ui,530,266,476,336)
	label(p,"ONLINE MATCH" if online else "PAUSED",0,24,476,70,46,GOLD,true,true)
	button(p,"RESUME",50,120,376,57,battle,"fire")
	button(p,"MAIN MENU",50,207,376,57,menu,"blue")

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
	var p=panel(ui,249,75,1038,714)
	label(p,"PLAY ONLINE",32,20,760,68,45,GOLD,true)
	heading(p,"Commander",32,100)
	heading(p,"Game server",280,100)
	field(p,nickname,32,132,225,func(v):nickname=v)
	field(p,address,280,132,480,func(v):address=v.strip_edges(),180)
	button(p,"CONNECT",780,126,222,52,connect_game,"blue")
	widgets.net=label(p,network_status,32,186,958,40,18,"8fdfaf")
	button(p,"BACK",32,637,181,48,menu)
	if not joined:return
	field(p,lobby_name,32,247,253,func(v):lobby_name=v,36)
	button(p,"Create room",297,246,197,41,func():send({t="rename",name=nickname});send({t="createRoom",name=lobby_name}),"fire")
	field(p,code,570,247,214,func(v):code=v.to_upper(),10).placeholder_text="Room code"
	button(p,"Join by code",798,246,204,41,func():send({t="joinRoom",code=code}),"blue")
	heading(p,"Available rooms",32,313)
	widgets.rooms=scroll(p,32,351,970,264,0)
	room_list()

func room_list():
	if screen!="online" or not widgets.has("rooms"):return
	var list=widgets.rooms
	for n in list.get_children():n.queue_free()
	list.custom_minimum_size.y=max(50,rooms.size()*52)
	if rooms.is_empty():label(list,"No open rooms. Create one to invite friends.",0,0,800,44,18,MUTED)
	for i in rooms.size():
		var r=rooms[i]
		label(list,"%s    ·    %s    ·    %d players    ·    %s"%[r.code,r.name,r.players,r.stage],5,i*52,735,43)
		button(list,"Join",741,i*52,194,40,func():send({t="joinRoom",code=r.code}),"blue")

func connect_game():
	if peer:peer.close()
	if not (address.begins_with("ws://") or address.begins_with("wss://")):
		widgets.net.text="Use ws:// or wss:// and include the server path."
		return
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
	change("room")
	var p=panel(ui,162,44,1212,776)
	label(p,room.name+"   ·   "+room.code,34,20,786,56,37,GOLD,true)
	label(p,room.stage.to_upper(),835,20,340,52,26,"87d6ff",true)
	var host=room.hostId==my_id
	var members=room.members+room.bots
	var list=scroll(p,34,104,654,430,members.size()*49)
	for i in members.size():
		var m=members[i]
		var bot_entry=m.has("difficulty")
		var tag=m.difficulty if bot_entry else ("Watching" if m.spectator else ("Ready" if m.vote else "Waiting"))
		if m.id==my_id:ready_vote=m.vote
		label(list,m.name+("  ★" if room.hostId==m.id else ""),8,i*49,234,40,19,m.color)
		label(list,tag.capitalize(),255,i*49,135,40,17)
		if host and room.settings.teams!="none":
			options(list,range(10),m.get("team",0),402,i*49,83,func(v):send({t="team",id=m.id,team=v}))
		if host and bot_entry:button(list,"Remove",499,i*49,113,39,func():send({t="removeBot",id=m.id}))
	if host:
		options(p,db.DIFFICULTY.keys()+db.PERSONAS+["unknown"],bot_level,34,548,220,func(v):bot_level=v)
		button(p,"Add bot",266,548,144,40,func():send({t="addBot",difficulty=bot_level}))
		button(p,"Settings",423,548,189,40,settings_menu)
	button(p,"Change color",34,606,180,42,func():send({t="color"}))
	button(p,"Leave room",34,691,200,53,func():send({t="leaveRoom"}))
	button(p,"WITHDRAW VOTE" if ready_vote else "VOTE TO START",310,691,302,53,func():send({t="vote",on=not ready_vote}),"fire")
	widgets.net=label(p,network_status,680,685,510,58,16,MUTED)
	chat_controls()

func chat_controls():
	var lobby=screen=="room"
	var x=865 if lobby else 16
	var y=148 if lobby else 666
	var w=464
	var h=512 if lobby else 125
	var bg=panel(ui,x,y,w,h+54,"070812ba")
	chat_log=put(bg,RichTextLabel.new(),12,10,w-24,h-12)
	chat_log.add_theme_font_override("normal_font",body)
	chat_log.add_theme_font_size_override("normal_font_size",17)
	chat_log.scroll_following=true
	chat_log.text="\n".join(messages)
	chat_line=field(bg,"",10,h+3,w-20,func(_v):pass,200)
	chat_line.placeholder_text="T   ·   Type here to chat"
	chat_line.text_submitted.connect(func(v):
		if v.strip_edges():send({t="chat",text=v})
		chat_line.clear())

func message_line(m):
	messages.append(str(m.get("from","Room"))+"   "+str(m.text))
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
			if not online and screen!="settings":room_menu()
		"chat":message_line(m)
		"error":
			network_status=m.msg
			if widgets.has("net"):widgets.net.text=m.msg
			say(m.msg)
		"gameStart":
			local_rules=rules.duplicate()
			rules=m.settings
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
		"roundOver","gameOver":score_menu()

func snapshot(m):
	if not online or not tanks.size():return
	var fresh=m.round!=number
	var previous=phase
	phase=m.phase
	number=int(m.round)
	sky=int(m.theme)
	wind=m.wind
	turn=int(m.turn)
	if rules.format!="sequential" and mine>=0:turn=mine
	wall=m.wall
	betrayed=m.betrayal
	market=m.marketPrices
	var limit=m.deadlines.get(str(mine),m.turnEnds)
	deadline=Time.get_unix_time_from_system()+(limit-m.ts)/1000. if limit else 0.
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
	var refresh=false
	for st in m.tanks:
		var t=tanks[int(st.id)]
		if t.id==mine and t.money!=st.money:refresh=true
		t.merge({x=st.x,y=st.y,health=st.h,shield=st.sh,alive=st.alive,fall=st.falling,chute=st.chute,score=st.score,money=st.money,kills=st.kills,wins=st.wins,bag=st.inv.merged(st.items),team=st.team,locked=st.committed,busy=st.busy,serial=st.serial,kind=st.shieldType,energy=st.energy,threshold=st.threshold,chute_on=st.parachuteOn,guide=st.guidance,contact=st.contact,target=st.targetId,auto_shield=st.defense},true)
		t.bag.baby=999999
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
	if refresh and screen=="shop":
		shop_scroll=widgets.list.get_parent().scroll_vertical
		dealer_menu()
