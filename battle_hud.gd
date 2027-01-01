extends "res://arcade_menu.gd"

const Dealer=preload("res://arms_dealer.gd")
const SHEET=preload("res://scenery/hud_actions.png")
const SYMBOLS=["shield","wind","east","west","speaker","quiet","pause","next","prev","trophy","chat","fuel","kit","battery","chute","clock","eye","target","spark","left","right","send"]
const GREEN="83e5be"
const BLUE="83d5ff"
const PLATE="262639"
const RIM="544b65"
const DARK="151425"

var fantasy
var simultaneous
var watching
var atlas
var bold
var commander
var portrait
var repair
var kit_key
var labels={}
var health
var wind_arrow
var timer
var tools
var sound_on
var sound_off
var unread
var chat
var draft=""
var dock
var aim
var steering
var fire
var weapon
var thumbnail
var gauge
var board
var board_layout=[]
var rows=[]
var tags=[]
var status
var notice
var mode=""
var actor=-1
var popup_kind=""
var equipment={}
var ranks=[]

func build(owner_game):
	configure(owner_game)
	mouse_filter=MOUSE_FILTER_IGNORE
	fantasy=game.era.unit=="siege"
	simultaneous=game.rules.format=="simultaneous"
	watching=game.online and game.mine<0
	atlas=Dealer.item_atlas(fantasy)
	bold=face.duplicate()
	bold.variation_embolden=1.1
	build_commander()
	build_match()
	build_dock()
	if simultaneous:build_board()
	for t in game.tanks:build_tag(t)
	notice=heading(self,"",210,90,860,50,34,GOLD)
	notice.add_theme_color_override("font_outline_color",Color(DARK))
	notice.add_theme_constant_override("outline_size",7)
	refresh()

func heading(parent,s,x,y,w,h,px,color=INK,center=true):
	var l=text(parent,s,x,y,w,h,px,color,center)
	l.add_theme_font_override("font",game.display)
	return l

func strong(parent,s,x,y,w,h,px,color=INK,center=false):
	var l=text(parent,s,x,y,w,h,px,color,center)
	l.add_theme_font_override("font",bold)
	return l

func fit(l,s,px):
	if l.text==s:return
	l.text=s
	var font=l.get_theme_font("font")
	while px>12 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px*2).x>l.size.x:px-=1
	l.add_theme_font_size_override("font_size",px*2)
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func symbol(parent,kind,x,y,tint=GOLD):
	var i=SYMBOLS.find(kind)
	return sprite(parent,Rect2(54*i,0,54,46),x-6,y-6,tint,SHEET)

func card(x,y,w,h):
	var p=game.put(self,Control.new(),x,y,w,h)
	var sheet_x=0 if h!=60 else (328 if w==346 else 680)
	sprite(p,Rect2(sheet_x,328 if h==112 else 200,w,h+4),0,0,"ffffff",SHEET)
	return p

func keycap(parent,s,x,y):
	var p=panel(parent,x,y,24,22,"343147","625d74",4)
	p.mouse_filter=MOUSE_FILTER_IGNORE
	strong(p,s,0,-1,24,22,13,"e0dbea",true)
	return p

# Keep Space, Enter and the arrows bound to the game after a mouse click.
func tool(parent,caption,x,y,w,h,fn,tip="",fill=CLEAR,edge=CLEAR):
	var b=action(parent,caption,x,y,w,h,fn,fill,edge)
	b.focus_mode=FOCUS_NONE
	b.tooltip_text=tip
	return b

func meter(parent,x,y,w,h,color):
	var p=panel(parent,x,y,w,h,color,CLEAR,2)
	p.get_theme_stylebox("panel").set_border_width_all(0)
	p.mouse_filter=MOUSE_FILTER_IGNORE
	return p

func build_commander():
	commander=card(22,20,322,116)
	portrait=sprite(commander,Rect2(0,48 if fantasy else 0,80,48),10,2)
	labels.player=heading(commander,"",100,6,128,43,32,INK,false)
	labels.score=text(commander,"",228,8,74,34,15)
	labels.score.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	labels.hp=strong(commander,"",8,42,86,27,15,GREEN,true)
	var track=meter(commander,102,53,202,7,"38374b")
	health=meter(track,0,0,202,7,GREEN)
	line(commander,16,73,290)
	labels.money=strong(commander,"",17,76,72,36,16,GOLD)
	for data in [["shield",93,83,BLUE],["chute",162,83,MUTED]]:
		symbol(commander,data[0],data[1],data[2],data[3])
	labels.shield=text(commander,"",121,76,40,36,16,BLUE)
	labels.chutes=text(commander,"",189,76,24,36,16)
	repair=tool(commander,"Repair",212,76,101,37,func():game.equip(current(),"battery",true))
	symbol(repair,"battery",9,10,GREEN)
	labels.stock=text(repair,"",38,0,30,37,16)
	kit_key=keycap(repair,"R",68,7)

func build_match():
	var p=card(467,20,346,60)
	labels.round=strong(p,"",125,0,64,60,18,GOLD,true)
	line(p,192,14,1,32)
	symbol(p,"wind",210,20)
	labels.wind=strong(p,"",239,0,32,60,24,INK,true)
	wind_arrow=symbol(p,"east",285,22)
	timer=panel(self,582,90,116,40,DARK,RIM,8)
	symbol(timer,"clock",17,10)
	labels.time=strong(timer,"",47,0,62,40,19,INK,true)
	if game.rules.format=="volley" and not watching:
		timer.position.x=645
		var volley=panel(self,519 if game.online and game.rules.get("turnTime",0) else 583,90,113,40,DARK,RIM)
		heading(volley,"VOLLEY",0,0,113,40,24,GOLD)
	tools=card(936,20,322,60)
	var scores=tool(tools,"Standings",0,0,156,60,open_standings)
	symbol(scores,"trophy",17,17)
	text(scores,"Standings",52,0,104,60,18)
	line(tools,156,13,1,34)
	if game.online:
		chat=tool(tools,"Chat",157,0,55,60,open_chat,"Room chat  ·  T")
		symbol(chat,"chat",17,19)
		unread=panel(chat,36,14,8,8,GREEN,CLEAR,4)
		unread.mouse_filter=MOUSE_FILTER_IGNORE
		unread.hide()
		chat_history=game.messages.duplicate()
	else:
		var speed=tool(tools,"Speed",157,0,55,60,func():game.speed=1 if game.speed==4 else game.speed*2,"Game speed")
		labels.speed=strong(speed,"",0,0,55,60,20,INK,true)
	var sfx=tool(tools,"Sound",212,0,55,60,func():game.muted=not game.muted,"Toggle sound")
	sound_on=symbol(sfx,"speaker",14,19,INK)
	sound_off=symbol(sfx,"quiet",14,19,MUTED)
	var pause=tool(tools,"Pause",267,0,55,60,open_pause,"Menu  ·  Esc")
	symbol(pause,"pause",17,20,INK)

func build_dock():
	dock=card(22,588,1236,112)
	for x in [342,858]:line(dock,x,19,1,74)
	for d in [-1,1]:
		var b=stepper(dock,"prev" if d<0 else "next",16 if d<0 else 284,"Previous  ·  Q" if d<0 else "Next  ·  E")
		b.pressed.connect(func():game.cycle(current(),d))
	weapon=tool(dock,"Loadout",67,7,209,98,open_weapons)
	thumbnail=sprite(weapon,Rect2(0,0,58,36),0,30)
	labels.weapon=strong(weapon,"",64,14,117,39,19)
	labels.ammo=text(weapon,"",64,46,117,30,16,MUTED)
	icon(weapon,"down",180,40,GOLD)
	aim=game.put(dock,Control.new(),360,0,480,112)
	line(aim,218,19,1,74)
	for data in [["prev",0,1,0],["next",160,-1,0],["minus",236,0,-1],["plus",440,0,1]]:
		var b=stepper(aim,data[0],data[1],"Adjust angle" if data[2] else "Adjust power")
		hold(b,Vector2(data[2],data[3]))
	heading(aim,"ANGLE",40,11,120,33,23,GOLD)
	labels.angle=heading(aim,"",40,37,120,58,45)
	heading(aim,"POWER",276,7,164,33,23,GOLD)
	labels.power=heading(aim,"",276,32,164,54,42)
	panel(aim,298,84,120,7,"413f52",CLEAR,3)
	gauge=sprite(aim,Rect2(320,56,120,7),298,84,"ffffff",SHEET)
	steering=game.put(dock,Control.new(),360,0,480,112)
	for d in [-1,1]:
		var kind="left" if d<0 else "right"
		var b=tool(steering,kind,0 if d<0 else 370,23,110,66,Callable(),"Drive "+kind,"3a2d2a","9e7336")
		symbol(b,kind,34,19)
		hold(b,Vector2(-d,0))
	heading(steering,"DRIVE",110,16,260,43,35,GOLD)
	text(steering,"Use ← and → to move",110,55,260,34,16,INK,true)
	if simultaneous:
		var keys=tool(dock,"Controls",876,9,143,44,open_controls)
		icon(keys,"keys",8,13,GOLD)
		text(keys,"Controls",47,0,96,44,17)
	else:
		var drive=tool(dock,"Drive",876,9,143,44,game.drive_mode,"Move with a Wind Charm  ·  F" if fantasy else "Drive with fuel  ·  F")
		symbol(drive,"wind" if fantasy else "fuel",6,11)
		labels.fuel=text(drive,"Wind" if fantasy else "Fuel",41,0,45,44,17)
		labels.units=text(drive,"",84,0,32,44,17,GOLD,true)
		keycap(drive,"F",118,10)
	var equip=tool(dock,"Equipment",876,58,144,44,open_equipment)
	symbol(equip,"kit",6,11)
	text(equip,"Equipment",41,0,103,44,17)
	fire=tool(dock,"Fire",1033,17,181,79,fire_or_aim)
	var art=sprite(fire,Rect2(200 if fantasy else 4,104,181,79),0,0,"ffffff",SHEET)
	fire.button_down.connect(func():art.position.y=3)
	fire.button_up.connect(func():art.position.y=0)
	fire.mouse_entered.connect(func():art.modulate=Color(1.14,1.1,1))
	fire.mouse_exited.connect(func():art.modulate=Color.WHITE)
	labels.back=heading(fire,"AIM",0,0,181,79,38,GOLD)
	labels.back.add_theme_stylebox_override("normal",style(PLATE,GOLD,12))

func stepper(parent,kind,x,tip):
	var b=tool(parent,kind,x,33,40,46,Callable(),tip,PLATE,"48455c")
	if kind in ["prev","next"]:symbol(b,kind,16,16)
	else:icon(b,kind,12,15,GOLD)
	return b

func current():
	return game.tanks[game.turn]

func fire_or_aim():
	if game.moving:game.drive_mode()
	elif game.controllable(current()):game.fire(current())

func hold(b,delta):
	b.button_up.connect(func():game.pressed_hold=Vector2.ZERO)
	b.button_down.connect(func():
		var t=current()
		if not game.controllable(t):return
		game.pressed_hold=delta
		game.repeat_delay=0. if game.moving else .28
		if game.moving:game.drive_clock=1.
		elif delta.x:t.a=clamp(round(t.a)+delta.x,0,180)
		else:t.p=clamp(round(t.p)+delta.y*5,0,1000))

func item_icon(id):
	if id!=game.era.basic:return Dealer.stock_texture(atlas,fantasy,id,Rect2(288,162,58,36))
	var texture=AtlasTexture.new()
	texture.atlas=SHEET
	texture.region=Rect2(488 if fantasy else 360,100,116,72)
	return texture

func ammo(t,id,detail=false):
	var amount="∞" if id==game.era.basic else str(int(t.bag.get(id,0)))
	if detail and fantasy and id!=game.era.basic:return "%d free · %d paid"%[t.free_casts.get(id,0),game.paid(t,id)]
	return amount+(" cast" if amount=="1" else " casts") if fantasy else amount+" ammo"

func life_color(hp):
	return GREEN if hp>50 else (GOLD if hp>25 else "ff7669")

func refresh():
	var t=current()
	var state="aim"
	if watching:state="watch"
	elif game.phase=="flight":state="flight"
	elif game.phase=="settle" or t.fall:state="settle"
	elif game.rules.format=="volley" and t.locked:state="locked"
	elif not t.alive:state="out"
	elif not game.controllable(t):
		state="flight" if simultaneous or t.busy else "opponent"
	if actor!=t.id or state!=mode:
		if popup_kind in ["equipment","weapons"]:close_popup()
		game.pressed_hold=Vector2.ZERO
		game.mouse_down=null
		if actor!=t.id or state!="aim":game.moving=false
		actor=t.id
		mode=state
		set_status(t)
		var index=game.db.TEAM_COLORS.find_custom(func(c):return c.hex==t.color)
		portrait.texture.region.position.x=max(0,index)*160
		fit(labels.player,t.name.to_upper(),32)
	if dock.visible:refresh_dock(t)
	var hp=life_color(t.health)
	labels.hp.text="%d HP"%t.health
	labels.hp.add_theme_color_override("font_color",Color(hp))
	health.size.x=202*clamp(t.health/100.,0.,1.)
	health.get_theme_stylebox("panel").bg_color=Color(hp)
	fit(labels.money,game.dollars(t.money),16)
	fit(labels.score,game.group_digits(t.score)+" pts",15)
	fit(labels.shield,str(int(t.shield)),16)
	fit(labels.chutes,str(int(t.bag.get("parachute",0))),16)
	fit(labels.stock,str(int(t.bag.get("battery",0))),16)
	repair.disabled=mode!="aim" or (simultaneous and not game.online) or game.moving
	kit_key.visible=not repair.disabled
	repair.tooltip_text="" if repair.disabled else ("Use a Life Crystal  ·  R" if fantasy else "Use a battery  ·  R")
	fit(labels.round,"%d / %d"%[game.number,game.rules.rounds],18)
	labels.wind.text=str(abs(int(game.wind)))
	wind_arrow.visible=game.wind!=0
	wind_arrow.texture.region.position.x=(3 if game.wind<0 else 2)*108
	timer.visible=game.online and not watching and game.deadline>0 and game.phase=="aim"
	if timer.visible:
		var seconds=maxi(0,ceili(game.deadline-Time.get_unix_time_from_system()))
		labels.time.text="%d:%02d"%[int(seconds/60),seconds%60]
		labels.time.modulate=Color("ff836b" if seconds<=5 else INK)
	sound_on.visible=not game.muted
	sound_off.visible=game.muted
	if not game.online:labels.speed.text="%d×"%game.speed
	notice.visible=game.lifetime>0
	if notice.visible:
		notice.position.y=268 if dock.visible and dock.position.y<=148 else (134 if timer.visible or game.rules.format=="volley" else 90)
		fit(notice,game.notice,34)
	if simultaneous:refresh_board()
	if popup_kind=="standings":refresh_ranks()
	if popup_kind=="equipment":refresh_equipment(t)
	place_tags()
	queue_redraw()

func refresh_dock(t):
	aim.visible=not game.moving
	steering.visible=game.moving
	fire.get_child(0).visible=not game.moving
	labels.back.visible=game.moving
	fire.tooltip_text="Aim  ·  F" if game.moving else ("Cast  ·  Space" if fantasy else "Fire  ·  Space")
	if not simultaneous:
		labels.fuel.modulate=Color(GOLD if game.moving else INK)
		fit(labels.units,str(int(t.bag.get("fuel",0))),17)
	labels.angle.text="%d°"%round(t.a)
	labels.power.text=str(int(round(t.p)))
	gauge.size.x=120*t.p/1000.
	gauge.visible=t.p>0
	if labels.weapon.text!=game.guns[t.weapon].name:
		fit(labels.weapon,game.guns[t.weapon].name,19)
		thumbnail.texture=item_icon(t.weapon)
	labels.ammo.text=ammo(t,t.weapon)
	weapon.tooltip_text=game.guns[t.weapon].desc+"\n"+ammo(t,t.weapon,true)
	# Prefer the lower edge. Move the entire dock together on low terrain.
	if game.pressed_hold==Vector2.ZERO and overlaps(dock.get_rect()):
		var candidates=[Vector2(22,588),Vector2(22,148),Vector2(22,124)]
		for y in range(164,580,16):candidates.append(Vector2(22,y))
		dock.position=best_position(dock.size,candidates)
	commander.position.y=4 if dock.position.y==124 else 20

func set_status(t):
	commander.position.y=20
	dock.visible=mode=="aim"
	commander.visible=mode!="flight"
	tools.visible=mode!="flight"
	if status:
		remove_child(status)
		status.queue_free()
		status=null
	if dock.visible:
		dock.position.y=588
		return
	var w={"locked":556,"watch":480,"flight":312}.get(mode,358)
	var h=96 if mode=="locked" else 65
	var x=(1280-w)/2
	var at=best_position(Vector2(w,h),[Vector2(x,690-h),Vector2(x,148),Vector2(22,690-h),Vector2(1258-w,690-h)])
	status=panel(self,at.x,at.y,w,h,DARK,RIM,11)
	status.mouse_filter=MOUSE_FILTER_IGNORE
	if overlay:move_child(overlay,-1)
	match mode:
		"watch":
			symbol(status,"eye",26,22)
			heading(status,"SPECTATING",68,0,157,h,32,INK,false)
			line(status,228,17,1,32)
			text(status,"Play next match",253,0,220,h,18,MUTED)
		"locked":
			icon(status,"check",156,25,GREEN)
			heading(status,"SPELL LOCKED" if fantasy else "SHOT LOCKED",196,7,260,45,34,GREEN,false)
			text(status,"Waiting for the other commanders…",0,45,w,43,18,INK,true)
		"flight":
			symbol(status,"spark" if fantasy else "target",32,16)
			heading(status,"SPELL IN FLIGHT" if fantasy else "SHOT IN FLIGHT",87,0,220,h,32,INK,false)
		"opponent":
			symbol(status,"target",36,17)
			fit(strong(status,"",94,0,248,h,22),t.name+" is aiming…",22)
		_:
			heading(status,"ROUND IN PROGRESS" if mode=="out" else "SETTLING…",0,0,w,h,30)

func build_board():
	board=panel(self,976,0,282,50+33*game.tanks.size(),DARK,RIM,11)
	board.mouse_filter=MOUSE_FILTER_IGNORE
	strong(board,"POWER  /  SPELL" if fantasy else "POWER  /  WEAPON",18,6,250,31,14,GOLD)
	for t in game.tanks:
		var y=39+33*t.id
		var chip=meter(board,17,y+9,10,10,t.color)
		chip.mouse_filter=MOUSE_FILTER_IGNORE
		var player=text(board,"",37,y,81,28,16)
		fit(player,player_name(t),16)
		var value=text(board,"",118,y,147,28,16,MUTED)
		value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		rows.append({chip=chip,player=player,value=value})

func player_name(t):
	return t.name if game.rules.teams=="none" else "T%d  %s"%[t.team+1,t.name]

func refresh_board():
	for t in game.tanks:
		var row=rows[t.id]
		row.player.modulate=Color(INK if t.alive else DIM)
		fit(row.value,"%d  ·  %s"%[round(t.p),game.guns[t.weapon].name] if t.alive else "Out",16)
	# Reflow only when a tank or the controls move. Try a shorter board
	# before allowing it to overlap a unit on a steep, crowded map.
	var layout=[dock.visible,dock.position,mode]
	for t in game.tanks:
		if t.alive:layout.append(Vector2(t.x,t.y))
	if layout==board_layout:return
	board_layout=layout
	var best=100
	var columns=1
	var step=33
	for count in [1,2]:
		var spacing=33 if count==1 else 26
		var extent=Vector2(282*count,(50 if count==1 else 37)+spacing*ceili(float(rows.size())/count))
		var bottom=570 if dock.visible and dock.position.y==588 else 700
		var top=dock.position.y+122 if dock.visible and dock.position.y<=148 else 144
		var candidates=[]
		for y in [bottom-extent.y,top]:
			for x in [1258-extent.x,22,640-extent.x/2]:candidates.append(Vector2(x,y))
		for y in range(top+24,bottom-extent.y,32):
			for x in range(22,1259-extent.x,64):candidates.append(Vector2(x,y))
		var at=best_position(extent,candidates)
		var score=placement_cost(Rect2(at,extent))
		if score<best:
			best=score
			board.position=at
			board.size=extent
			columns=count
			step=spacing
		if not best:break
	board.modulate.a=.44 if best else 1.
	for i in rows.size():
		var row=rows[i]
		var col=int(i/ceili(float(rows.size())/columns))
		var y=(39 if columns==1 else 31)+step*(i%ceili(float(rows.size())/columns))
		row.chip.position=Vector2(17+282*col,y+9)
		row.player.position=Vector2(37+282*col,y)
		row.value.position=Vector2(118+282*col,y)

func overlaps(rect):
	var hits=0
	for t in game.tanks:
		if not t.alive:continue
		var at=Vector2(t.x,t.y)/scale
		if rect.intersects(Rect2(at-Vector2(34,37),Vector2(68,57))):
			hits+=20 if t.id==game.turn else 1
	return hits

func placement_cost(rect):
	var hits=overlaps(rect)
	if dock.visible and rect.size!=dock.size and dock.get_rect().intersects(rect):hits+=30
	if status and status.get_rect().intersects(rect):hits+=10
	return hits

func best_position(extent,candidates):
	var best=candidates[0]
	var score=100
	for at in candidates:
		var rect=Rect2(at,extent)
		var hits=placement_cost(rect)
		if hits<score:
			best=at
			score=hits
		if not score:break
	return best

func build_tag(t):
	var w=clamp(ceil(bold.get_string_size(t.name,HORIZONTAL_ALIGNMENT_LEFT,-1,32).x/2)+24,90,150)
	var p=panel(self,0,0,w,36,"111120ed","71657e99",7)
	p.mouse_filter=MOUSE_FILTER_IGNORE
	var l=strong(p,"",6,-1,w-12,27,16,INK,true)
	fit(l,t.name,16)
	var track=meter(p,10,26,w-20,4,"444159")
	var bar=meter(track,0,0,w-20,4,GREEN)
	var speech=strong(p,"",w/2-130,-29,260,28,16,GOLD,true)
	speech.add_theme_color_override("font_outline_color",Color(DARK))
	speech.add_theme_constant_override("outline_size",6)
	tags.append({box=p,label=l,life=bar,speech=speech})

func place_tags():
	var taken=[]
	for panel_node in [commander,tools,board,status,dock]:
		if panel_node and panel_node.visible:taken.append(panel_node.get_rect())
	taken.append(Rect2(467,20,346,110 if timer.visible or game.rules.format=="volley" else 60))
	if notice.visible:taken.append(Rect2(425,notice.position.y,430,50))
	# Claim space for the active unit first, then stagger nearby names.
	for i in tags.size():
		var t=game.tanks[(game.turn+i)%tags.size()]
		var tag=tags[t.id]
		var p=tag.box
		p.visible=t.alive or t.voice>0
		if not p.visible:continue
		var active=i==0
		p.get_theme_stylebox("panel").border_color=Color(GOLD if active else "71657e99")
		tag.label.modulate=Color(GOLD if active else INK)
		tag.life.size.x=(p.size.x-20)*clamp(t.health/100.,0.,1.)
		tag.life.get_theme_stylebox("panel").bg_color=Color(life_color(t.health))
		tag.speech.visible=t.voice>0
		if t.voice>0:fit(tag.speech,t.speech,16)
		var at=Vector2(t.x,t.y)/scale
		var y=at.y-(121 if active else (103 if t.chute else 79))
		var x=clamp(at.x-p.size.x/2,6,1274-p.size.x)
		var candidates=[y,y-44,at.y+27,y-88,at.y+71,y-132,at.y+115,at.y+159]
		var best=1000
		for top in candidates:
			if top<6 or top>678:continue
			var rect=Rect2(Vector2(x,top),p.size)
			var cost=overlaps(rect)*10
			for other in taken:
				if rect.grow(3).intersects(other):cost+=30 if other.size.x>210 else 1
			if cost<best:
				p.position=rect.position
				best=cost
			if not cost:break
		p.modulate.a=.5 if best else 1.
		taken.append(p.get_rect())

func _draw():
	var t=current()
	if not t.alive:return
	var at=Vector2(t.x,t.y)/scale
	var tag=tags[t.id].box.get_rect()
	var up=tag.position.y>at.y
	var tip=Vector2(clamp(at.x,tag.position.x+10,tag.end.x-10),tag.position.y-5 if up else tag.end.y+5)
	draw_colored_polygon([tip+Vector2(-9,0),tip+Vector2(9,0),tip+Vector2(0,-8 if up else 8)],Color(GOLD))
	if mode!="aim":return
	for j in 5:
		var pt=at-Vector2(0,13)/scale+game.direction(t.a)*(32+10*j)
		if tag.grow(5).has_point(pt):break
		draw_circle(pt,3.2-.25*j,Color("27182191"),true,-1,true)
		draw_circle(pt,2.35-.25*j,Color("ffe98e" if j<3 else "ffce74bd"),true,-1,true)

func blocks_aim(point):
	if overlay or mode!="aim":return true
	for n in [commander,tools,dock,board]:
		if n and n.get_rect().has_point(point/scale):return true
	return point.y<160 and abs(point.x-768)<216

func dialog(kind,title,symbol_name,w,h):
	popup_kind=kind
	game.held.clear()
	game.pressed_hold=Vector2.ZERO
	game.mouse_down=null
	var p=popup(null,(1280-w)/2,(720-h)/2,w,h)
	sprite(p,Rect2(54*["book","flag","people"].find(symbol_name),48,54,46),24,24,"ffffff",SHEET)
	heading(p,title,77,14,w-153,53,35,INK,false)
	line(p,28,75,w-56)
	var close=action(p,"Close",w-68,14,47,48,close_popup)
	icon(close,"close",17,18)
	return p

func close_popup():
	if popup_kind=="chat":
		draft=game.chat_line.text
		game.chat_line=null
		game.chat_log=null
		empty_chat=null
	popup_kind=""
	ranks.clear()
	equipment.clear()
	super.close_popup()

func cancel():
	if overlay:close_popup()
	elif game.moving:game.moving=false
	else:open_pause()

func option(parent,caption,y,w,fn,primary=false):
	var b=action(parent,caption,28,y,w,52,fn,GOLD if primary else PLATE,GOLD if primary else RIM)
	if primary:
		b.add_theme_stylebox_override("hover",style("ffcf75",INK))
		b.add_theme_stylebox_override("pressed",style("ed9e34",GOLD))
	strong(b,caption,0,0,w,52,18,DARK if primary else GOLD,true)
	return b

func open_pause():
	var p=dialog("pause","ONLINE MATCH" if game.online else "PAUSED","flag",490,352)
	var summary="The match continues while this menu is open." if game.online else "Round %d of %d"%[game.number,game.rules.rounds]
	text(p,summary,28,84,434,40,17,MUTED)
	option(p,"Controls",139,434,open_controls)
	var leave="Main menu"
	if game.online:leave="End session" if game.mg and game.mg.authority else "Leave match"
	option(p,leave,205,434,game.menu)
	option(p,"Resume",271,434,close_popup,true)
	focus_choices(p,3,1)

func open_controls():
	if overlay:close_popup()
	if simultaneous and not game.online:
		var p=dialog("controls","CONTROLS","book",886,155+44*game.humans.size())
		for j in 6:
			var s=["Left","Right","Power +","Power −","Spell" if fantasy else "Weapon","Cast" if fantasy else "Fire"][j]
			text(p,s,190+j*110,89,110,32,16,GOLD,true)
		for i in game.humans.size():
			var y=123+i*44
			fit(text(p,"",28,y,162,40,17),game.humans[i].name,17)
			for j in 6:
				fit(text(p,"",190+j*110,y,110,40,17,INK,true),OS.get_keycode_string(game.keys[i*6+j]),17)
		return
	var entries={"Aim":"←   →","Adjust power":"↑   ↓","Fine adjustment":"Shift + arrows","Aim and power":"Drag","Change spell" if fantasy else "Change weapon":"Q   E","Cast" if fantasy else "Fire":"Space  /  Enter"}
	if not simultaneous:entries["Drive or aim"]="F"
	entries["Repair"]="R"
	if game.online:entries["Online chat"]="T"
	var p=dialog("controls","CONTROLS","book",468,115+41*entries.size())
	var y=86
	for s in entries:
		text(p,s,28,y,210,41,18)
		text(p,entries[s],243,y,196,41,18,GOLD).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		y+=41

func open_weapons():
	if not game.controllable(current()):return
	var t=current()
	var ids=game.guns.keys().filter(func(id):return t.bag.get(id,0)>0)
	var h=min(6,ids.size())*88+146
	var p=dialog("weapons","SPELLBOOK" if fantasy else "WEAPONS","book",579,h)
	var scroll=game.put(p,ScrollContainer.new(),20,90,555,h-146)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	var list=Control.new()
	scroll.add_child(list)
	list.custom_minimum_size=Vector2(535,ids.size()*88)
	for i in ids.size():
		var id=ids[i]
		var selected=id==t.weapon
		var b=action(list,id,4,i*88+4,531,78,func():
			if game.controllable(t):t.weapon=id
			close_popup(),"362a2e" if selected else PLATE,"be8d45" if selected else EDGE)
		sprite(b,Rect2(0,0,58,36),13,21).texture=item_icon(id)
		fit(strong(b,"",90,4,249,36,20,GOLD),game.guns[id].name,20)
		text(b,ammo(t,id,true),338,4,175,36,16).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		var desc=game.guns[id].desc
		fit(text(b,"",90,37,423,29,16,MUTED),desc,16)
		b.tooltip_text=desc
	if not simultaneous or game.online:
		keycap(p,"Q",27,h-45)
		keycap(p,"E",57,h-45)
		text(p,"Cycle spells" if fantasy else "Cycle weapons",97,h-53,320,38,16,MUTED)
	focus_choices(list,ids.find(t.weapon),1)
	scroll.call_deferred("ensure_control_visible",list.get_child(ids.find(t.weapon)))

func open_equipment():
	if not game.controllable(current()):return
	var p=dialog("equipment","EQUIPMENT","flag",500,436)
	text(p,"Health",28,95,180,43,19)
	equipment.hp=text(p,"",298,95,100,43,18,GREEN)
	symbol(p,"battery",401,111,GREEN)
	equipment.stock=text(p,"",432,95,52,43,18,GREEN)
	var b=action(p,"Repair",28,150,444,51,func():game.equip(current(),"battery",true),"3b302b","986d3d")
	equipment.repair=strong(b,"",0,0,444,51,18,GOLD,true)
	text(p,"Shield",28,226,139,42,18)
	equipment.shield=text(p,"",170,226,299,42,18,BLUE)
	equipment.shield.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	text(p,game.gear.parachute.name,28,280,280,44,18)
	var toggle=action(p,"Toggle",320,280,151,44,func():game.equip(current(),"parachute",not current().chute_on),PLATE,RIM)
	equipment.toggle=text(toggle,"",19,0,94,44,17,GOLD)
	icon(toggle,"down",113,14)
	option(p,"All equipment",356,214,func():game.equipment(current()))
	option(p,"Done",356,214,close_popup,true).position.x=258
	refresh_equipment(current())
	focus_choices(p,4,1)

func refresh_equipment(t):
	equipment.hp.text=labels.hp.text
	equipment.stock.text=labels.stock.text
	var s="Repair  +%d HP"%min(10,100-t.health)
	if t.health>=100:s="Full health"
	elif not t.bag.get("battery",0):s="No crystals" if fantasy else "No batteries"
	equipment.repair.text=s
	equipment.repair.get_parent().disabled=t.health>=100 or not t.bag.get("battery",0)
	var kind=game.gear[t.kind].name if t.kind and game.gear.has(t.kind) else "Active"
	fit(equipment.shield,kind+" · %d def"%t.shield if t.shield else "Inactive",18)
	equipment.toggle.text="On" if t.chute_on else "Off"

func open_standings():
	var step=min(57,int(525/game.tanks.size()))
	var p=dialog("standings","STANDINGS","people",510,151+step*game.tanks.size())
	text(p,"Commander",30,83,244,40,16,MUTED)
	text(p,"HP",298,83,44,40,16,MUTED,true)
	text(p,"Score",375,83,105,40,16,MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for i in game.tanks.size():
		var y=127+i*step
		var highlight=panel(p,19,y,470,step-3,"382c32","846234")
		text(p,str(i+1),30,y,36,step-3,19,GOLD)
		var chip=panel(p,67,y+19,13,13,GOLD,CLEAR,3)
		var player=text(p,"",101,y,188,step-3,20)
		var hp=text(p,"",294,y,52,step-3,17,INK,true)
		var score=strong(p,"",348,y,132,step-3,19)
		score.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		ranks.append({highlight=highlight,chip=chip,player=player,hp=hp,score=score})
	refresh_ranks()

func refresh_ranks():
	var ordered=game.ranks()
	for i in ordered.size():
		var t=ordered[i]
		var row=ranks[i]
		row.highlight.visible=t.id==game.turn
		row.chip.get_theme_stylebox("panel").bg_color=Color(t.color)
		fit(row.player,player_name(t),20)
		row.player.modulate=Color(INK if t.alive else DIM)
		row.hp.text=("Ready" if t.locked else str(int(t.health))) if t.alive else "Out"
		row.hp.modulate=Color(life_color(t.health) if t.alive else DIM)
		fit(row.score,game.group_digits(t.score),19)

func open_chat():
	var p=dialog("chat","ROOM CHAT","people",491,390)
	empty_chat=text(p,"No messages yet",28,117,435,94,18,MUTED,true)
	var input=chat_fields(p,29,92,432,201,307)
	input.text=draft
	input.caret_column=draft.length()
	var send=action(p,"Send",409,307,54,54,func():send_chat(input.text),"392d2d","a77d42")
	symbol(send,"send",15,15)
	chat_history=[]
	update_chat()
	focus_choices(p,1,1,true)

func update_chat():
	if popup_kind=="chat":
		render_chat()
		unread.hide()
	elif game.messages!=chat_history:
		unread.show()
