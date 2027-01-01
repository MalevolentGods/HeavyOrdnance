extends "res://arcade_menu.gd"

const MODERN=preload("res://scenery/custom_modern.png")
const FANTASY=preload("res://scenery/custom_fantasy.png")
const HEADINGS=["Players","Battle rules","Player type","Player color","Team","Controls"]

var players
var rules
var colors
var roles
var roster
var rows
var full
var count_label
var add
var warning
var start
var assign
var rounds
var era_buttons={}

func build(owner_game):
	configure(owner_game)
	players=game.players
	rules=game.rules
	colors=game.db.TEAM_COLORS.map(func(c):return c.hex)
	roles=["human"]+game.db.DIFFICULTY.keys()+game.db.PERSONAS+["unknown"]
	var left=panel(self,58,143,654,448,"181827fa","494157",12)
	var right=panel(self,738,143,484,448,"181827fa","494157",12)
	heading(left,"Players",25,16)
	heading(right,"Battle rules",25,16)
	line(left,24,65,606)
	line(right,24,65,436)
	count_label=text(left,"",151,10,110,46,17,GOLD)
	assign=link(left,"Assign keys","keys",468,10,168,46,game.key_menu)
	roster=game.put(left,ScrollContainer.new(),24,76,624,272)
	roster.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	roster.follow_focus=true
	var bar=roster.get_v_scroll_bar()
	bar.custom_minimum_size.x=7
	bar.add_theme_stylebox_override("scroll",style("343345"))
	for state in ["grabber","grabber_highlight","grabber_pressed"]:
		bar.add_theme_stylebox_override(state,style("878095" if state=="grabber" else GOLD))
	add=action(left,"Add player",24,372,606,52,add_player,"ffbb4308","765634")
	icon(add,"plus",235,18,GOLD)
	text(add,"Add player",264,0,200,52,19,GOLD)
	full=text(left,"All 10 slots filled",24,372,606,52,18,MUTED,true)
	warning=text(left,"Choose a second team to start.",24,349,600,23,16,"ff9284")
	build_rules(right)
	link(self,"Back","back",48,621,130,62,game.menu,INK,21)
	line(self,192,639,1,27)
	link(self,"Controls","keys",216,621,180,62,show_controls,INK,21)
	start=action(self,"Start Battle",874,621,348,66,launch)
	start.draw.connect(draw_primary.bind(start,ART,242))
	refresh()

func _draw():
	draw_texture_rect(FANTASY if rules.era=="Fantasy" else MODERN,Rect2(Vector2.ZERO,size),false)

func heading(parent,caption,x,y):
	var i=HEADINGS.find(caption)
	sprite(parent,Rect2((i%3)*240,int(i/3)*48+142,230,46),x-4,y)

func build_rules(card):
	var fields=["era","rounds","format","teams","terrain"]
	var labels=["Era","Rounds","Firing mode","Teams","Terrain"]
	for i in fields.size():
		var y=86+56*i
		var key=fields[i]
		text(card,labels[i],25,y,150,44,18,"d5d2e0")
		match key:
			"era":
				for j in 2:
					var value=["Modern","Fantasy"][j]
					var b=link(card,value,value,177+j*141,y,141,44,set_era.bind(value))
					era_buttons[value]=b
			"rounds":
				rounds=counter(card,177,y,int(rules.rounds),4,step_rounds)
				rounds.focus_exited.connect(commit_rounds)
			_:
				var b=selector(card,rule_caption(rules[key]),177,y,282)
				b.name=key
				b.pressed.connect(choose_rule.bind(b,key))
	line(card,24,371,435)
	var advanced=link(card,"Advanced settings","sliders",16,383,444,50,game.settings_menu)
	icon(advanced,"next",431,17,GOLD)

func commit_rounds():
	if rounds.text.is_valid_int():
		var def=game.db.RULES.rounds
		rules.rounds=clampi(int(rounds.text),int(def.min),int(def.max))
	rounds.text=str(int(rules.rounds))

func step_rounds(delta):
	rounds.text=str(int(rules.rounds)+delta)
	commit_rounds()

func set_era(value):
	rules.era=value
	game.select_era()
	refresh()

func rule_caption(value):
	return "Off" if value=="none" else value.capitalize()

func choose_rule(b,key):
	open_choices(b,game.db.RULES[key].choices,rules[key],rule_caption,func(value):
		rules[key]=value
		refresh(),key=="terrain")

func refresh():
	queue_redraw()
	for value in era_buttons:
		var b=era_buttons[value]
		var selected=rules.era==value
		b.add_theme_stylebox_override("normal",style("392e26","edac44") if selected else style("10101d",EDGE))
		b.get_child(0).modulate=Color(GOLD if selected else MUTED)
		b.get_child(1).add_theme_color_override("font_color",Color(GOLD if selected else MUTED))
	assign.visible=rules.format=="simultaneous"
	count_label.text="%d / 10"%players.size()
	add.visible=players.size()<10
	full.visible=not add.visible
	warning.visible=rules.teams!="none" and players.all(func(t):return t.team==players[0].team)
	start.disabled=warning.visible
	start.mouse_default_cursor_shape=CURSOR_ARROW if start.disabled else CURSOR_POINTING_HAND
	var pos=roster.scroll_vertical
	if rows:
		roster.remove_child(rows)
		rows.queue_free()
	rows=Control.new()
	rows.custom_minimum_size=Vector2(606,players.size()*69-4)
	roster.add_child(rows)
	for i in players.size():
		player_row(i)
	roster.set_deferred("scroll_vertical",pos)

func player_row(i):
	var player=players[i]
	var row=game.put(rows,Control.new(),0,i*69,606,64)
	var team=rules.teams!="none"
	var color=action(row,"Color",0,0,91,64,Callable())
	var index=colors.find(player.color)
	sprite(color,Rect2(80*index,48 if rules.era=="Fantasy" else 0,80,48),-1,6)
	icon(color,"down",75,23,DIM)
	color.pressed.connect(choose_badge.bind(color,player,true))
	var name_width=135 if team else 188
	var entry=edit(row,player.name,106,10,name_width,19 if team else 20,16)
	entry.placeholder_text=game.db.DEFAULT_NAMES[i]
	entry.text_changed.connect(func(v):player.name=v)
	entry.focus_exited.connect(func():player.name=entry.text)
	var pencil=action(row,"Rename",106+name_width,10,24,44,func():
		entry.grab_focus()
		entry.select_all())
	icon(pencil,"edit",2,14,DIM)
	var human=player.type=="human"
	var role=selector(row,role_caption("human" if human else player.difficulty),274 if team else 340,10,189 if team else 200,43,16)
	role.name="Player type"
	icon(role,"human" if human else "bot",14,12,GOLD if human else MUTED)
	role.pressed.connect(choose_role.bind(role,player))
	if team:
		var side=selector(row,char(65+player.team),475,10,65,12,18,GOLD)
		side.name="Team"
		side.pressed.connect(choose_badge.bind(side,player,false))
	if players.size()>2:
		var remove=action(row,"Remove",560,9,44,46,remove_player.bind(i))
		icon(remove,"close",16,17,DIM)
	if i<players.size()-1:line(row,0,66,606)

func add_player():
	if players.size()>=10:return
	game.add_player()
	refresh()
	roster.set_deferred("scroll_vertical",players.size()*69)

func remove_player(i):
	if players.size()<=2:return
	players.remove_at(i)
	refresh()

func role_caption(value):
	return "Human" if value=="human" else "Bot · "+value.capitalize()

func choose_role(b,player):
	var p=popup(b,419,178,442,364)
	heading(p,"Player type",20,15)
	line(p,20,55,402)
	for i in roles.size():
		var value=roles[i]
		var human=value=="human"
		var item=action(p,role_caption(value),12+212*int(i/7),63+41*(i%7),207,40,func():
			player.type="human" if human else "ai"
			if not human:player.difficulty=value
			finish_player_choice())
		icon(item,"human" if human else "bot",11,10,GOLD if human else MUTED)
		text(item,role_caption(value),44,0,161,40,16)
	focus_choices(p,0 if player.type=="human" else roles.find(player.difficulty),7)

func choose_badge(b,player,paint):
	var p=popup(b,472,263,336,193)
	heading(p,"Player color" if paint else "Team",22,16)
	line(p,20,55,296)
	var current=colors.find(player.color) if paint else player.team
	for i in colors.size():
		var value=colors[i]
		var letter=char(65+i)
		var item=action(p,game.db.TEAM_COLORS[i].name if paint else letter,20+60*(i%5),69+57*int(i/5),54,54,func():
			if paint:
				# Swap occupied colors so a full roster can still be customized.
				for other in players:
					if other.color==value:other.color=player.color
				player.color=value
			else:player.team=i
			finish_player_choice())
		if paint:
			var swatch=panel(item,3,3,48,48,value,EDGE)
			swatch.mouse_filter=MOUSE_FILTER_IGNORE
			for other in players:
				if other.color==value and other!=player:item.tooltip_text="Swap with "+other.name
			if current==i:icon(item,"check",19,21,"161426")
		else:text(item,letter,0,0,54,54,22,GOLD,true)
	focus_choices(p,current,5,true)

func finish_player_choice():
	var row_index=opener.get_parent().get_index()
	var field=opener.name
	close_popup()
	refresh()
	rows.get_child(row_index).get_node(NodePath(field)).grab_focus()

func show_controls():
	var p=popup(get_node("Controls"),345,157,590,405)
	heading(p,"Controls",26,19)
	line(p,26,67,538)
	var close=action(p,"Close",522,12,48,48,close_popup)
	icon(close,"close",18,16,INK)
	var magic=rules.era=="Fantasy"
	var keys=["←   →","↑   ↓","Shift","F","Q   E","R","Space","Drag"]
	var actions=["Aim","Power","Fine aim","Move","Spell" if magic else "Weapon","Crystal" if magic else "Battery","Cast" if magic else "Fire","Aim"]
	for i in keys.size():
		var x=27+270*(i%2)
		var y=92+int(i/2)*59
		panel(p,x,y,88,40,"29293d",EDGE)
		text(p,keys[i],x,y,88,40,18,GOLD,true)
		text(p,actions[i],x+104,y,150,40,17)
	line(p,26,330,538)
	text(p,"For simultaneous play, choose Assign keys in Players.",26,348,535,33,16,MUTED)
	focus_choices(p,0,1)

func launch():
	if start.disabled or overlay:return
	commit_rounds()
	for i in players.size():
		if players[i].name.strip_edges()=="":players[i].name=game.db.DEFAULT_NAMES[i]
	game.begin(players)
