extends "res://arcade_menu.gd"

const MODERN=preload("res://scenery/lobby_modern.png")
const FANTASY=preload("res://scenery/lobby_fantasy.png")
const SHEET=preload("res://scenery/lobby_actions.png")
const HEADINGS=["Commanders","Room chat","Add bot","Choose era","Team","Commander name","End room","Leave room"]
const SYMBOLS=["copy","clock","crown","send","paint","chat","eye","exit","signal","people","server","return","lock","flag","warn"]
const GREEN="88e3bc"
const RED="ff907b"
const OUTLINE="8f6936"

var host=false
var fantasy=false
var watching=false
var controls
var roster
var vote
var add_bot
var era_button
var exit_button
var ready_count=0
var voters=0
var feedback
var feedback_timer=Timer.new()
var scroll_to_bot=false

func build(owner_game):
	configure(owner_game)
	build_invite()
	build_chat()
	feedback=text(self,"",58,593,1164,26,16,RED,true)
	feedback_timer.one_shot=true
	feedback_timer.timeout.connect(func():feedback.text="")
	add_child(feedback_timer)
	refresh()
	if game.network_status.begins_with("Invites offline"):notify(game.network_status)

func _draw():
	draw_texture_rect(FANTASY if fantasy else MODERN,Rect2(Vector2.ZERO,size),false)

func heading(parent,caption,x,y):
	var i=HEADINGS.find(caption)
	sprite(parent,Rect2(254*(i%4),48*int(i/4),252,46),x-4,y-2,"ffffff",SHEET)

func symbol(parent,kind,x,y,tint=GOLD):
	return sprite(parent,Rect2(48*SYMBOLS.find(kind),96,46,46),x-10,y-10,tint,SHEET)

func card(parent,x,w,title):
	var p=panel(parent,x,143,w,448,"181827fa","494157",12)
	heading(p,title,25,16)
	line(p,24,65,w-48)
	return p

func build_invite():
	if not game.mg:
		var room=panel(self,554,44,486,54,"151325ec","655165",8)
		symbol(room,"server",18,15)
		fit_name(room,game.room.name,60,0,198,54,19)
		line(room,270,11,1,32)
		text(room,"Room",291,0,55,54,17,MUTED)
		text(room,game.room.code,352,0,128,54,21,GOLD)
		return
	var copy=action(self,"Copy invite",528,44,512,54,Callable(),"151325ec","655165")
	var code=text(copy,game.room.code,19,0,329,54,18)
	var spaced=face.duplicate()
	spaced.spacing_glyph=2
	code.add_theme_font_override("font",spaced)
	line(copy,350,10,1,34)
	var normal=game.put(copy,Control.new(),352,0,160,54)
	var copied=game.put(copy,Control.new(),352,0,160,54)
	for c in [normal,copied]:c.mouse_filter=MOUSE_FILTER_IGNORE
	symbol(normal,"copy",17,16)
	text(normal,"Copy invite",50,0,110,54,18,GOLD)
	icon(copied,"check",27,20,GREEN)
	text(copied,"Copied!",58,0,102,54,18,GREEN)
	copied.hide()
	var copy_timer=Timer.new()
	copy_timer.one_shot=true
	add_child(copy_timer)
	copy_timer.timeout.connect(func():
		normal.show()
		copied.hide())
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(game.room.code)
		normal.hide()
		copied.show()
		copy_timer.start(2.0))

func fit_name(parent,caption,x,y,w,h,px):
	while px>16 and face.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w:px-=1
	var shortened=caption
	if face.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w:
		while shortened and face.get_string_size(shortened+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w-2:
			shortened=shortened.left(-1)
		shortened+="…"
		parent.tooltip_text=caption
	text(parent,shortened,x,y,w,h,px)

# A room update can arrive during typing, scrolling or an open dialog. Keep
# those controls alive and refresh only the roster, rule summary and actions.
func refresh():
	var room=game.room
	var own_room=room.hostId==game.my_id
	if overlay and host!=own_room:close_popup()
	host=own_room
	fantasy=game.mg!=null and room.settings.get("era","Modern")=="Fantasy"
	var active=room.members.filter(func(m):return not m.spectator)
	voters=active.size()
	ready_count=active.filter(func(m):return m.vote).size()
	watching=true
	game.ready_vote=false
	for m in active:
		if m.id==game.my_id:
			watching=false
			game.ready_vote=m.vote
	var offset=0
	var restore=""
	if controls:
		offset=roster.scroll_vertical
		var focused=opener if overlay else get_viewport().gui_get_focus_owner()
		if focused and controls.is_ancestor_of(focused):restore=focused.name
		remove_child(controls)
		controls.queue_free()
	controls=game.put(self,Control.new(),0,0,1280,720)
	controls.mouse_filter=MOUSE_FILTER_IGNORE
	move_child(controls,0)
	var seats=active+room.bots
	build_roster(seats)
	build_footer(seats)
	roster.set_deferred("scroll_vertical",10000 if scroll_to_bot else offset)
	scroll_to_bot=false
	if restore:
		var replacement=controls.find_child(restore,true,false)
		if overlay:
			opener=replacement if replacement else exit_button
			if not replacement:close_popup()
		elif replacement and replacement.is_visible_in_tree():replacement.grab_focus()
	update_chat()
	queue_redraw()

func build_roster(seats):
	var count=seats.size()
	var room=game.room
	var p=card(controls,58,654,"Commanders")
	var max_seats=int(room.get("maxSeats",10))
	text(p,"%d / %d"%[count,max_seats],204,10,116,46,18,GOLD)
	add_bot=null
	if host:
		if count<max_seats:
			add_bot=action(p,"Add bot",490,10,140,45,choose_bot,"ffbd4109",OUTLINE)
			icon(add_bot,"plus",20,14,GOLD)
			text(add_bot,"Add bot",50,0,89,45,18,GOLD)
		else:text(p,"Roster full",530,10,102,46,18,MUTED)
	else:
		symbol(p,"people",490,21)
		var people=room.members.size()
		text(p,"%d online"%people if people>voters else "%d player%s"%[people,"" if people==1 else "s"],529,10,114,46,17,MUTED)
	roster=game.put(p,ScrollContainer.new(),24,76,624,272)
	roster.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	roster.follow_focus=true
	var bar=roster.get_v_scroll_bar()
	bar.custom_minimum_size.x=7
	bar.add_theme_stylebox_override("scroll",style("343345"))
	for state in ["grabber","grabber_highlight","grabber_pressed"]:
		bar.add_theme_stylebox_override(state,style("878095" if state=="grabber" else GOLD))
	var members=seats+room.members.filter(func(m):return m.spectator)
	var rows=Control.new()
	rows.custom_minimum_size=Vector2(606,68*members.size())
	roster.add_child(rows)
	for i in members.size():player_row(rows,i,members[i])
	if count==1 and members.size()==1:
		symbol(p,"people",317,205)
		text(p,"Waiting for players",0,234,654,44,21,INK,true)
		var hint="Copy the invite above and share it privately." if game.mg else "Share the room code above with your friends."
		text(p,hint,0,270,654,38,17,MUTED,true)
	build_rules(p)

func player_row(rows,i,m):
	var row=game.put(rows,Control.new(),0,68*i,606,68)
	var bot=m.has("difficulty")
	var me=m.id==game.my_id
	var owner=m.id==game.room.hostId
	var teams=game.room.settings.teams!="none"
	var idx=game.db.TEAM_COLORS.find_custom(func(c):return c.hex==m.color)
	if idx>=0:sprite(row,Rect2(80*idx,48 if fantasy else 0,80,48),-2,10)
	else:panel(row,15,20,40,28,m.color,CLEAR)
	var width=(155 if teams else 172) if owner else (204 if teams else 302)
	if me:
		var plate=action(row,"Edit name",96,8,width+4,52,Callable()) if game.mg else game.put(row,Control.new(),96,8,width+4,52)
		var length=ceil(face.get_string_size(m.name,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x)
		var stacked=length+56+(32 if game.mg else 0)>width
		if game.mg:
			plate.pressed.connect(rename_player.bind(plate,m.name))
			icon(plate,"edit",107 if stacked else length+81,30 if stacked else 18)
		if stacked:
			fit_name(plate,m.name,4,0,width,28,20)
			text(plate,"(you)",4,26,64,24,16,MUTED)
		else:
			text(plate,m.name,4,0,length+4,52,20)
			text(plate,"(you)",length+20,0,55,52,17,MUTED)
	else:fit_name(row,m.name,100,0,width,68,20)
	if owner:
		if teams:symbol(row,"crown",263,25)
		else:
			var badge=panel(row,277,18,90,32,"ffb43716","765635")
			symbol(badge,"crown",10,7)
			text(badge,"HOST",39,0,50,32,14,GOLD)
	if teams and not m.get("spectator",false):
		var team=int(m.get("team",0))
		var letter=char(65+team)
		if host:
			var b=action(row,"Team "+str(m.id),313,14,66,40,Callable(),"29293d",EDGE)
			text(b,letter,13,0,28,40,17)
			icon(b,"down",40,11)
			b.pressed.connect(choose_team.bind(b,m.id,team))
		else:
			text(row,"Team",304,0,54,68,17,MUTED)
			text(row,letter,356,0,32,68,17)
	if bot:
		icon(row,"bot",413,25,GOLD)
		text(row,m.difficulty.capitalize(),448,0,115,68,17)
		if host:
			var remove=action(row,"Remove "+str(m.id),562,12,44,44,game.send.bind({t="removeBot",id=m.id}))
			remove.tooltip_text="Remove "+m.name
			icon(remove,"close",16,16)
	elif m.spectator:
		symbol(row,"eye",413,24,MUTED)
		text(row,"Watching",448,0,154,68,18,MUTED)
	elif m.vote:
		icon(row,"check",415,29,GREEN)
		text(row,"Ready",448,0,154,68,18,GREEN)
	else:
		symbol(row,"clock",413,24,MUTED)
		text(row,"Waiting" if m.get("conn",true) else "Offline",448,0,154,68,18,MUTED)
	line(row,0,67,606)

func build_rules(parent):
	var rules=game.room.settings
	var bar=game.put(parent,Control.new(),24,372,606,52)
	var era="Fantasy" if fantasy else "Modern"
	if host and game.mg:
		era_button=action(bar,"Era",0,0,161,52,choose_era,"302837","775c40")
		icon(era_button,"down",135,15,GOLD)
	else:era_button=game.put(bar,Control.new(),0,0,161,52)
	icon(era_button,era,14,15,GOLD)
	text(era_button,era,50,0,85,52,18,GOLD)
	era_button.tooltip_text=game.eras[era].level+" "+str(int(rules.arms))
	var rounds=int(rules.rounds)
	text(bar,"%d round%s   ·   %s"%[rounds,"" if rounds==1 else "s",rules.format.capitalize()],182,0,266,52,17 if rounds>9 or rules.format=="simultaneous" else 18,MUTED)
	if host:
		var settings=action(bar,"Settings",454,0,152,52,game.settings_menu,"ffbd4109",OUTLINE)
		icon(settings,"sliders",18,15,GOLD)
		text(settings,"Settings",55,0,96,52,18,GOLD)
	else:
		symbol(bar,"lock",468,16,MUTED)
		text(bar,"Host rules",500,0,106,52,17,MUTED)

func build_footer(seats):
	var end=host and game.mg!=null
	var caption="End room" if end else "Leave room"
	exit_button=action(controls,caption,50,621,184,62,leave)
	symbol(exit_button,"exit",11,21)
	text(exit_button,caption,50,0,133,62,21)
	vote=null
	if watching:
		symbol(controls,"eye",877,641,MUTED)
		text(controls,"Watching · Waiting for a seat",918,621,330,62,20,MUTED)
		return
	line(controls,245,639,1,27)
	var paint=action(controls,"Change color",265,621,220,62,func():game.send({t="color"}))
	symbol(paint,"paint",14,19)
	text(paint,"Change color",54,0,166,62,21)
	paint.disabled=seats.size()>=game.db.TEAM_COLORS.size()
	if paint.disabled:
		paint.modulate.a=.55
		paint.tooltip_text="All colors are in use."
	var hint=""
	if seats.size()<2:
		hint="Invite a player or add a bot to start." if host else "Waiting for another player."
	elif game.room.settings.teams!="none" and seats.all(func(m):return m.get("team",0)==seats[0].get("team",0)):
		hint="Assign at least two teams to start." if host else "Waiting for the host to set teams."
	if hint:
		text(controls,hint,502,621,348,62,19,MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	else:
		text(controls,"%d of %d ready"%[ready_count,voters],709,629,161,43,19)
		var step=111.0/voters
		for i in voters:panel(controls,709+i*step,670,step-5,4,GREEN if i<ready_count else EDGE,CLEAR,2)
	if game.room.stage=="countdown" or (game.mg and ready_count==voters and not hint):
		panel(controls,874,621,348,66,"17282c","498272")
		icon(controls,"check",925,647,GREEN)
		sprite(controls,Rect2(263,214,252,48),957,632,"ffffff",SHEET)
		# A departing player can leave every remaining voter ready. Keep
		# withdrawal available until the server actually starts the battle.
		vote=action(controls,"Withdraw vote",498,621,195,62,send_vote)
		text(vote,"Withdraw vote",0,0,195,62,20,GOLD,true)
	elif game.ready_vote:
		vote=action(controls,"Withdraw vote",874,621,348,66,send_vote,"282234","ad8038")
		symbol(vote,"return",51,22)
		sprite(vote,Rect2(0,214,251,48),88,11,"ffffff",SHEET)
	else:
		vote=action(controls,"Vote to start",874,621,348,66,send_vote)
		vote.disabled=not hint.is_empty()
		vote.draw.connect(draw_primary.bind(vote,SHEET,144))

func send_vote():
	if vote and not vote.disabled:game.send({t="vote",on=not game.ready_vote})

func build_chat():
	var p=card(self,738,484,"Room chat")
	if game.mg:
		symbol(p,"signal",296,22)
		text(p,"MG Connect",336,10,140,46,17,MUTED)
	else:
		symbol(p,"server",274,21)
		text(p,"Custom server",310,10,168,46,17,MUTED)
	empty_chat=game.put(p,Control.new(),0,76,484,272)
	symbol(empty_chat,"chat",228,83,MUTED)
	text(empty_chat,"No messages yet",0,123,484,44,20,INK,true)
	text(empty_chat,"Say hello when someone joins.",0,159,484,36,17,MUTED,true)
	var input=chat_fields(p,25,85,436,275,372)
	var send=action(p,"Send",407,372,53,52,func():send_chat(input.text),"302837",OUTLINE)
	symbol(send,"send",14,14)

func update_chat():
	render_chat()

func notify(message):
	feedback.text=message
	feedback_timer.stop()
	if not message.begins_with("Invites offline"):feedback_timer.start(5.0)
	feedback.add_theme_color_override("font_color",Color(GREEN if message=="Invites online" else RED))

func dialog(button,title,kind,w,h):
	var p=popup(button,(1280-w)/2,(720-h)/2,w,h)
	symbol(p,kind,30,30)
	heading(p,title,77,22)
	line(p,28,75,w-56)
	var dismiss=action(p,"Close",w-68,14,47,48,close_popup)
	icon(dismiss,"close",17,18)
	return p

func choose_bot():
	var p=dialog(add_bot,"Add bot","people",596,426)
	text(p,"Difficulty",27,87,280,38,17,MUTED)
	text(p,"Personality",27,193,280,38,17,MUTED)
	var types=game.db.DIFFICULTY.keys()+game.db.PERSONAS+["unknown"]
	for i in types.size():
		var kind=types[i]
		var b=action(p,kind.capitalize(),28+138*(i%4),131+61*int(i/4)+(46 if i>=4 else 0),127,48,func():
			close_popup()
			scroll_to_bot=true
			game.send({t="addBot",difficulty=kind}),"29293d",EDGE)
		text(b,kind.capitalize(),0,0,127,48,18,INK,true)
	var note="Adding a bot clears all votes." if game.mg else "Choose a difficulty or a personality."
	text(p,note,28,367,540,38,17,MUTED)
	focus_choices(p,2,4,true)

func choose_era():
	var p=dialog(era_button,"Choose era","flag",458,229)
	text(p,"Changing the era clears all votes.",28,85,412,42,18,MUTED)
	for i in 2:
		var value=["Modern","Fantasy"][i]
		var b=action(p,value,28+i*208,147,194,54,func():
			close_popup()
			if game.room.settings.era!=value:game.send({t="settings",settings={era=value}}),"29293d",EDGE)
		icon(b,value,30,17,GOLD)
		text(b,value,71,0,121,54,20,GOLD)
	focus_choices(p,2 if fantasy else 1,2,true)

func choose_team(button,id,current):
	var p=dialog(button,"Team","flag",356,218)
	for i in 10:
		var letter=char(65+i)
		var b=action(p,"Team "+letter,26+63*(i%5),90+58*int(i/5),51,49,func():
			close_popup()
			if i!=current:game.send({t="team",id=id,team=i}),"29293d",GOLD if current==i else EDGE)
		text(b,letter,0,0,51,49,21,GOLD,true)
	focus_choices(p,current+1,5,true)

func dialog_actions(p,y,label,fn,danger=false):
	var half=(p.size.x-72)/2
	var back=action(p,"Cancel",28,y,half,52,close_popup,"ffbd4109",OUTLINE)
	text(back,"Cancel",0,0,half,52,19,GOLD,true)
	var accept_button=action(p,"Confirm",44+half,y,half,52,fn,RED if danger else GOLD)
	text(accept_button,label,0,0,half,52,19,"151324",true)

func rename_player(button,current):
	var p=dialog(button,"Commander name","people",466,300)
	var entry=edit(p,current,28,100,410,20,16)
	entry.size.y=108
	var field_style=style("100f1f",OUTLINE,12)
	field_style.content_margin_left=28
	entry.add_theme_stylebox_override("normal",field_style)
	text(p,"Up to 16 characters. Renaming clears all votes.",28,158,422,42,16,MUTED)
	var save=func():
		var value=entry.text.strip_edges()
		if not value:
			entry.grab_focus()
			return
		close_popup()
		if value!=current:game.send({t="rename",name=value})
	dialog_actions(p,220,"Save name",save)
	entry.text_submitted.connect(func(_s):save.call())
	focus_choices(p,1,1)
	entry.select_all()

func leave():
	var end=host and game.mg!=null
	var caption="End room" if end else "Leave room"
	var p=dialog(exit_button,caption,"exit",482,240)
	text(p,"Everyone will be disconnected." if end else "You’ll give up your seat in this room.",28,89,432,44,19)
	dialog_actions(p,160,caption,func():
		close_popup()
		game.leave_room(),true)
	focus_choices(p,1,1)
