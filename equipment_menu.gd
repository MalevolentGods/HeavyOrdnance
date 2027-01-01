extends "res://arcade_menu.gd"

const Dealer=preload("res://arms_dealer.gd")
const GREEN="88e3bc"
const BLUE="83d5ff"
const PLATE="262639"
const RIM="4b475e"
const DARK="151324"
const SHIELDS=["shield","mag","force","heavy","supermag"]
const GUIDANCE=["heat","ballistic","horizontal","vertical","lazy"]

var player
var serial
var fantasy
var simultaneous
var atlas
var bold
var content
var labels={}
var health
var fields={}
var repair_key
var feedback
var help
var clock_icon
var selected_shield
var confirm
var targets=[]
var target_rows=[]
var pending={}
var repeat=Timer.new()

func build(owner_game,t):
	configure(owner_game)
	player=t
	serial=t.serial
	fantasy=game.era.unit=="siege"
	simultaneous=game.rules.format=="simultaneous"
	atlas=Dealer.item_atlas(fantasy)
	bold=face.duplicate()
	bold.variation_embolden=1.1
	sprite(self,Rect2(0,0,1280,720),0,0,"ffffff",EQUIPMENT_ART)
	content=game.put(self,Control.new(),116,52,1048,616)
	build_header()
	build_defense()
	build_targeting()
	build_footer()
	add_child(repeat)
	repeat.one_shot=true
	repeat.timeout.connect(repeat_step)
	refresh()

func strong(parent,s,x,y,w,h,px,color=INK,center=false):
	var l=text(parent,s,x,y,w,h,px,color,center)
	l.add_theme_font_override("font",bold)
	return l

func thumbnail(parent,id,x,y):
	var img=sprite(parent,Rect2(0,0,58,36),x,y)
	img.texture=Dealer.stock_texture(atlas,fantasy,id,Rect2(288,162,58,36)) if id else null
	return img

func unit(parent,t,x,y):
	var i=game.db.TEAM_COLORS.find_custom(func(c):return c.hex==t.color)
	if i>=0:sprite(parent,Rect2(80*i,48 if fantasy else 0,80,48),x-6,y-5)
	else:meter(parent,x+10,y+6,42,26,t.color)

func build_header():
	unit(content,player,433,30)
	fit(strong(content,"",521,12,128,44,21),player.name,21)
	labels.hp=right(content,"",652,15,71,40,17,GREEN)
	labels.hp.add_theme_font_override("font",bold)
	var track=meter(content,522,57,202,8,"413e55")
	health=meter(track,0,0,202,8,GREEN)
	line(content,750,24,1,48)
	thumbnail(content,"battery",764,30)
	labels.stock=strong(content,"",820,18,51,57,28,GREEN)
	labels.units=text(content,"",847,20,132,55,17)
	var close=action(content,"Close",980,23,46,48,leave)
	icon(close,"close",16,17,MUTED)

func row(key,title,x,y,description=""):
	text(content,title,x,y-10,208,40,19)
	labels[key]=text(content,description,x,y+21,246,32,15,MUTED)
	if key!="battery":
		var disabled=right(content,"",x+202,y,258,48,17,DIM)
		disabled.name="Unavailable"
		fields[key]={reason=disabled}

func hint(button,caption):
	if game.online:
		button.tooltip_text=caption
		return
	button.mouse_entered.connect(func():
		if not overlay and not button.disabled:
			labels.help.text=caption
			help.show())
	button.mouse_exited.connect(func():help.hide())

func picker(key,x,y,fn):
	var b=action(content,key,x,y,238,48,fn,PLATE,RIM)
	icon(b,"down",202,14,GOLD)
	var item=fields[key]
	item.button=b
	item.label=text(b,"",50,0,150,48,17)
	if key=="target":item.chip=meter(b,20,18,12,12,BLUE)
	else:item.image=thumbnail(b,"",0,6)

func stepper(key,x,y):
	var p=panel(content,x,y,194,48,PLATE,RIM,7)
	p.name=key
	var item=fields[key]
	item.button=p
	item.label=strong(p,"",51,0,92,48,18,INK,true)
	for d in [-1,1]:
		var more=d>0
		line(p,144 if more else 49,9,1,30)
		var b=action(p,"More" if more else "Less",145 if more else 0,0,49,48,adjust.bind(key,d))
		b.action_mode=BaseButton.ACTION_MODE_BUTTON_PRESS
		b.button_up.connect(repeat.stop)
		icon(b,"plus" if more else "minus",16 if more else 13,16 if more else 13,GOLD)

func adjust(key,d):
	var value=pending.get(key,player[key])
	var next=clampi(int(value)+d,0,100 if key=="threshold" else 9)
	if next==value:return
	apply(key,next)
	if key=="threshold" and fields.threshold.button.visible:repeat.start(.4)

func repeat_step():
	for d in [-1,1]:
		var b=fields.threshold.button.get_node("More" if d>0 else "Less")
		if b.button_pressed and not overlay and b.is_visible_in_tree():
			adjust("threshold",d)
			if not repeat.is_stopped():repeat.start(.07)

func build_defense():
	row("shield","Active shield",36,186)
	picker("shield",258,186,open_shields)
	hint(fields.shield.button,"Activating a shield replaces the current one.")
	row("parachute",game.gear.parachute.name,36,268)
	fields.parachute.button=toggle_button(content,"Parachute",390,268,func():apply("parachute",not pending.get("parachute",player.chute_on)))
	hint(fields.parachute.button,"Use one per fall when the damage reaches the threshold.")
	row("threshold","Deploy at",36,350,"Minimum fall damage")
	stepper("threshold",302,350)
	row("battery","Repair",36,432,"Uses 1 Life Crystal" if fantasy else "Uses 1 battery")
	var b=action(content,"Repair",258,432,238,48,repair,"293532","4f8e78")
	b.add_theme_stylebox_override("disabled",style("201e30","393749"))
	fields.battery=b
	labels.repair=strong(b,"",0,0,238,48,18,GREEN,true)

func build_targeting():
	row("guidance","Guidance",552,186,"Simultaneous mode" if simultaneous else "Next shot")
	picker("guidance",774,186,open_guidance)
	hint(fields.guidance.button,"One unit is spent on the next compatible shot.")
	row("target","Target",552,268)
	picker("target",774,268,open_targets)
	row("trigger",game.gear.trigger.name,552,350)
	fields.trigger.button=toggle_button(content,"Trigger",906,350,func():apply("trigger",not pending.get("trigger",player.contact)))
	hint(fields.trigger.button,"Use one per eligible shot to detonate on contact.")
	row("energy","Sun Lance crystals" if fantasy else "Energy cells",552,432,"Crystals per cast" if fantasy else "Batteries per energy shot")
	stepper("energy",818,432)
	fields.energy.button.tooltip_text="Uses only the "+("Life Crystals" if fantasy else "batteries")+" left after repairs."

func build_footer():
	var back=action(content,"Back to battle",664,526,348,66,leave)
	back.draw.connect(draw_primary.bind(back,EQUIPMENT_ART,724))
	if game.online:
		clock_icon=sprite(content,Rect2(1018,806,36,34),32,542,"ffffff",EQUIPMENT_ART)
		labels.time=strong(content,"",72,532,70,54,21,GOLD)
		labels.online=text(content,"The match continues.",147,532,260,54,17,MUTED)
		update_timer()
		return
	sprite(content,Rect2(1057,808,49,28),33,545,"ffffff",EQUIPMENT_ART)
	text(content,"Close",90,534,71,50,17,MUTED)
	repair_key=game.put(content,Control.new(),167,547,120,30)
	sprite(repair_key,Rect2(1119,808,30,28),-3,-2,"ffffff",EQUIPMENT_ART)
	text(repair_key,"Repair",35,-12,90,50,17,MUTED)
	feedback=game.put(content,Control.new(),314,543,342,36)
	icon(feedback,"check",0,11,GREEN)
	labels.message=text(feedback,"",30,0,312,36,17,GREEN)
	feedback.hide()
	labels.empty=text(content,"Restock at the "+game.era.merchant+" between rounds.",192,534,460,50,17,MUTED)
	help=panel(content,32,529,608,60,"161526",CLEAR)
	help.mouse_filter=MOUSE_FILTER_IGNORE
	sprite(help,Rect2(972,806,34,34),0,15,"ffffff",EQUIPMENT_ART)
	labels.help=text(help,"",39,0,560,60,16)
	help.hide()

func update_timer():
	var timed=game.deadline>0
	labels.time.visible=timed
	clock_icon.visible=timed
	labels.online.position.x=147 if timed else 36
	if timed:
		var seconds=maxi(0,ceili(game.deadline-Time.get_unix_time_from_system()))
		labels.time.text="%d:%02d"%[int(seconds/60),seconds%60]
		labels.time.add_theme_color_override("font_color",Color("ff836b" if seconds<=5 else GOLD))

func stock(id):
	return int(player.bag.get(id,0))

func available(key,reason):
	var item=fields[key]
	item.reason.visible=not reason.is_empty()
	item.button.visible=reason.is_empty()
	if item.reason.visible:fit(item.reason,reason,17)

func selection(key,id):
	var field=fields[key]
	if field.get("id")==id:return
	field.id=id
	field.image.texture=Dealer.stock_texture(atlas,fantasy,id,Rect2(288,162,58,36)) if id else null
	field.label.position.x=50 if id else 16
	fit(field.label,game.gear[id].name if id else "None",17)

func refresh():
	var batteries=stock("battery")
	var chutes=stock("parachute")
	var triggers=stock("trigger")
	var shields=SHIELDS.any(func(id):return stock(id)>0)
	var guides=GUIDANCE.any(func(id):return stock(id)>0)
	var shield=player.kind if player.kind and player.shield>0 else ""
	var guide=player.guide if player.guide and stock(player.guide)>0 else ""
	var hp=int(player.health)
	labels.hp.text="%d HP"%hp
	health.size.x=202*clampf(player.health/100.,0,1)
	fit(labels.stock,str(batteries),28)
	var units=("Crystal" if fantasy else "Battery") if batteries==1 else ("Crystals" if fantasy else "Batteries")
	var px=labels.stock.get_theme_font_size("font_size")
	labels.units.position.x=829+bold.get_string_size(labels.stock.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x/2
	fit(labels.units,units,17)
	labels.shield.text="%d defense"%player.shield
	if shield and not shields and not simultaneous:labels.shield.text+=" · no spares"
	labels.shield.add_theme_color_override("font_color",Color(BLUE))
	selection("shield",shield)
	var reason="" if shields or shield else "No spares"
	if simultaneous:reason="Set in "+game.gear.autodefense.name
	available("shield",reason)
	labels.parachute.text="%d in stock"%chutes if chutes else "None in stock"
	available("parachute","" if chutes else "Off")
	set_toggle(fields.parachute.button,player.chute_on)
	available("threshold",("" if player.chute_on else game.gear.parachute.name+" off") if chutes else "Unavailable")
	fields.threshold.label.text="%d HP"%player.threshold
	fields.battery.disabled=hp>=100 or not batteries
	if fields.battery.disabled and fields.battery.has_focus():fields.battery.release_focus()
	var none="No crystals" if fantasy else "No batteries"
	labels.repair.text="Repair  +%d HP"%min(10,100-hp)
	if fields.battery.disabled:labels.repair.text="Full health" if hp>=100 else none
	labels.repair.add_theme_color_override("font_color",Color(DIM if fields.battery.disabled else GREEN))
	if not game.online:
		repair_key.visible=not fields.battery.disabled and not simultaneous
		labels.empty.visible=not (shields or chutes or batteries or guides or triggers or feedback.visible)
	available("guidance","Unavailable" if simultaneous else ("" if guides else "None in stock"))
	selection("guidance",guide)
	available("target","None" if simultaneous or not guides else ("" if guide else "Select guidance first"))
	var target=target_tank()
	var needed=guide and guide!="heat" and not target
	labels.target.text="Target required" if needed else ("Choose a commander" if guide else "Requires guidance")
	labels.target.add_theme_color_override("font_color",Color(GOLD if needed else MUTED))
	fields.target.chip.visible=target!=null
	if target:fields.target.chip.get_theme_stylebox("panel").bg_color=Color(target.color)
	fields.target.label.position.x=48 if target else 16
	fit(fields.target.label,target.name if target else "None",17)
	labels.trigger.text="Simultaneous mode" if simultaneous else ("%d in stock"%triggers if triggers else "None in stock")
	available("trigger","Unavailable" if simultaneous else ("" if triggers else "Off"))
	set_toggle(fields.trigger.button,player.contact)
	available("energy","" if batteries else none)
	fields.energy.label.text=str(int(player.energy))
	if target_rows:refresh_targets()
	for k in pending.keys():
		if pending[k]==value_of(k):pending.erase(k)

func target_tank():
	if player.target!=null and player.target>=0 and player.target<game.tanks.size():
		var t=game.tanks[int(player.target)]
		if t.alive and t.id!=player.id:return t
	return null

func value_of(key):
	match key:
		"parachute":return player.chute_on
		"trigger":return player.contact
		_:return player[key]

func repair():
	if fields.battery.disabled:return
	apply("battery",true)

func apply(key,value):
	if not game.controllable(player):return
	var before=player.health
	# Accumulate rapid taps while waiting for a network snapshot. Display
	# only confirmed values, especially for consumable shields and repairs.
	if game.online and key in ["threshold","energy","trigger","parachute"]:pending[key]=value
	game.equip(player,key,value)
	if not game.online:
		feedback.hide()
		match key:
			"battery":notify("Fully repaired." if player.health>=100 else "Repaired %d HP."%(player.health-before))
			"shield":notify(game.gear[value].name+" equipped." if value else "Shield removed.")
			"guidance":notify(game.gear[value].name+" selected." if value else "Guidance cleared.")
			"target":notify("Target set to "+target_tank().name+"." if target_tank() else "Target cleared.")
		refresh()

func notify(message):
	fit(labels.message,message,17)
	feedback.show()

func dialog(key,title,w,h):
	if help:help.hide()
	var p=popup(fields[key].button,(1280-w)/2,(720-h)/2,w,h)
	sprite(p,Rect2(title*320,796,320,72),0,0,"ffffff",EQUIPMENT_ART)
	line(p,26,75,w-52)
	var dismiss=action(p,"Close",w-64,15,44,44,close_popup)
	icon(dismiss,"close",16,16)
	return p

func close_popup():
	confirm=null
	selected_shield=null
	target_rows.clear()
	targets.clear()
	super.close_popup()

func mark(b,chosen):
	b.add_theme_stylebox_override("normal",style("3c302f" if chosen else PLATE,"ca9243" if chosen else RIM))
	b.get_node("Selected").visible=chosen

func choice(p,caption,y,w,h,fn,chosen=false):
	var b=action(p,caption,22,y,w,h,fn)
	icon(b,"check",w-41,h/2-5,GOLD).name="Selected"
	mark(b,chosen)
	return b

func open_shields():
	var p=dialog("shield",0,618,601)
	text(p,"Equipping a shield uses one spare and replaces your current shield.",28,81,565,38,16,MUTED)
	for i in SHIELDS.size()+1:
		var id=SHIELDS[i-1] if i else ""
		var b=choice(p,id if id else "None",130+64*i,574,58,pick_shield.bind(id))
		if not id:
			icon(b,"close",23,23)
			text(b,"No shield",70,0,340,58)
			b.disabled=not player.shield
		else:
			var gear=game.gear[id]
			thumbnail(b,id,3,11)
			strong(b,gear.name,70,0,340,34,18)
			fit(text(b,"",70,25,450,30,15,MUTED),gear.desc,15)
			right(b,"%d def"%gear.strength,335,0,86,58,16,BLUE)
			right(b,"%d spare"%stock(id) if stock(id) else "No spares",424,0,91,58,16,GREEN if stock(id) else DIM)
			b.disabled=stock(id)==0
		if b.disabled:
			b.mouse_default_cursor_shape=CURSOR_ARROW
			b.add_theme_stylebox_override("disabled",style("1b1b2b",EDGE))
			b.modulate.a=.58
			b.focus_mode=FOCUS_NONE
	var back=action(p,"Cancel",22,526,154,52,close_popup,PLATE,RIM)
	text(back,"Cancel",0,0,154,52,18,INK,true)
	confirm=action(p,"Confirm",190,526,406,52,confirm_shield,GOLD,GOLD)
	confirm.add_theme_stylebox_override("hover",style("ffda78",INK))
	confirm.add_theme_stylebox_override("pressed",style("ffa733",GOLD))
	confirm.add_theme_stylebox_override("disabled",style("272639",EDGE))
	confirm.disabled=true
	strong(confirm,"Choose a shield",0,0,406,52,18,DIM,true).name="Caption"
	focus_choices(p,1,1)

func pick_shield(id):
	selected_shield=id
	var p=confirm.get_parent()
	for k in ["None"]+SHIELDS:mark(p.get_node(k),k==(id if id else "None"))
	confirm.disabled=false
	var label=confirm.get_node("Caption")
	label.text="Equip "+game.gear[id].name if id else "Remove shield"
	label.add_theme_color_override("font_color",Color(DARK))
	if is_visible_in_tree():confirm.grab_focus()

func confirm_shield():
	var id=selected_shield
	if id==null or (id and stock(id)<=0):return
	close_popup()
	apply("shield",id)

func open_guidance():
	var ids=[""]+GUIDANCE.filter(func(id):return stock(id)>0)
	var p=dialog("guidance",1,572,148+69*ids.size())
	text(p,"One unit is used on your next compatible shot.",28,81,510,40,16,MUTED)
	for i in ids.size():
		var id=ids[i]
		var b=choice(p,id if id else "None",132+69*i,528,63,func():
			close_popup()
			apply("guidance",id),id==fields.guidance.id)
		if not id:
			icon(b,"close",25,25)
			text(b,"No guidance",70,0,370,63)
		else:
			thumbnail(b,id,5,14)
			strong(b,game.gear[id].name,70,0,340,36,18)
			fit(text(b,"",70,28,410,30,15,MUTED),game.gear[id].desc,15)
			right(b,"×%d"%stock(id),389,0,76,63,17,GREEN)
	focus_choices(p,1+ids.find(fields.guidance.id),1)

func open_targets():
	targets=[null]+game.live().filter(func(t):return t.id!=player.id)
	var step=min(74,int(570/targets.size()))
	var p=dialog("target",2,484,111+step*targets.size())
	var selected=0
	for i in targets.size():
		var t=targets[i]
		var b=choice(p,"Target%d"%t.id if t else "None",97+i*step,440,step-8,func():
			if t and not t.alive:return
			close_popup()
			apply("target",t.id if t else null))
		if t:
			unit(b,t,16,(step-46)/2)
			if t.id==player.target:selected=i
		else:icon(b,"close",44,step/2-10)
		fit(text(b,"",106,0,180,step-8,19),t.name if t else "No target",19)
		var hp=right(b,"",287,0,83,step-8,17,GREEN)
		target_rows.append({button=b,hp=hp})
	refresh_targets()
	focus_choices(p,1+selected,1)

func refresh_targets():
	var current=target_tank()
	for i in targets.size():
		var t=targets[i]
		var row=target_rows[i]
		mark(row.button,t==current)
		if t:
			row.button.disabled=not t.alive
			row.hp.text="%d HP"%t.health if t.alive else "Out"
			row.hp.add_theme_color_override("font_color",Color(GREEN if t.health>50 else GOLD))

func shortcut(key):
	if key==KEY_ESCAPE:
		if overlay:close_popup()
		else:leave()
		return true
	if overlay:return false
	if key==KEY_R and (not simultaneous or game.online):
		repair()
		return true
	if key==KEY_ENTER and not get_viewport().gui_get_focus_owner():
		leave()
		return true
	return false

func leave():
	game.close_equipment()
