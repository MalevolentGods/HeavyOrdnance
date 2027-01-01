extends "res://arcade_menu.gd"

const SKY=preload("res://scenery/server_sky.png")
const SHEET=preload("res://scenery/server_actions.png")
const SYMBOLS=["people","join","server","globe","eye"]
const PER_PAGE=4
const GREEN="88e3bc"
const BLUE="90d5ff"
const ERROR="ff9786"
const HINT="Type the four letters from your host."

var page=0
var count_label
var page_label
var previous
var next_page
var listing
var code_input
var room_input
var hint
var settings
var commander
var address
var status
var bold

func build(owner_game):
	configure(owner_game)
	bold=face.duplicate()
	bold.variation_embolden=1.1
	fit(text(self,"",905,44,118,54,20),game.nickname,20)
	count_label=text(self,"",317,155,82,42,19,GOLD)
	page_label=right(self,"",582,155,96,42,18,MUTED)
	previous=page_button("Previous",696,-1)
	next_page=page_button("Next",744,1)
	build_forms()
	link(self,"Back","back",48,621,150,62,game.menu,INK,21)
	settings=action(self,"Server settings",620,621,610,62,open_settings)
	fit(right(settings,"",0,0,351,62,17,MUTED),game.address.get_slice("?",0),17)
	line(settings,373,15,1,32)
	symbol(settings,"server",397,20)
	text(settings,"Server settings",435,0,155,62,20)
	icon(settings,"next",592,24,GOLD)
	refresh()

func _draw():
	draw_texture_rect(SKY,Rect2(Vector2.ZERO,size),false)

func symbol(parent,kind,x,y,color=GOLD):
	return sprite(parent,Rect2(372+48*SYMBOLS.find(kind),86,40,40),x-8,y-8,color,SHEET)

func page_button(caption,x,delta):
	var b=action(self,caption,x,155,42,42,func():
		page+=delta
		refresh(),"27263a","4d485d")
	b.add_theme_stylebox_override("disabled",style("191827","302e42"))
	var arrow=icon(b,"next",17,14,GOLD)
	if delta<0:
		arrow.flip_h=true
		arrow.position.x=-7
	return b

func refresh():
	var total=game.rooms.size()
	var pages=ceili(float(total)/PER_PAGE)
	page=clampi(page,0,max(0,pages-1))
	count_label.text=str(total)
	page_label.text="%d / %d"%[page+1,pages] if pages>1 else ""
	for b in [previous,next_page]:
		b.visible=pages>1
		b.disabled=page==0 if b==previous else page==pages-1
		b.get_child(0).modulate=Color("68657a" if b.disabled else GOLD)
	if listing:
		remove_child(listing)
		listing.queue_free()
	listing=game.put(self,Control.new(),58,214,752,377)
	if not total:
		symbol(listing,"people",364,111)
		sprite(listing,Rect2(620,8,250,48),251,159,"ffffff",SHEET)
		text(listing,"Create a room to invite friends.",0,209,752,40,18,MUTED,true)
		return
	for col in [[25,"ROOM NAME"],[270,"CODE"],[365,"PLAYERS"],[475,"STATUS"]]:
		text(listing,col[1],col[0],0,160,45,15,MUTED).add_theme_font_override("font",bold)
	var start=page*PER_PAGE
	for i in range(start,min(total,start+PER_PAGE)):
		add_room(game.rooms[i],49+(i-start)*78)

func add_room(room,y):
	var seats=int(room.get("seats",10))
	var players=int(room.players)
	# Custom servers allow spectators beyond the ten playing seats.
	var full=room.get("humans",0)>=16
	var watch=room.stage=="battle" or players>=seats
	var state="Open"
	if full:state="Full"
	elif room.stage=="battle":state="In battle"
	elif watch:state="No seats"
	elif room.stage=="countdown":state="Starting"
	var tint=GREEN if state=="Open" else GOLD if state=="Starting" else MUTED
	var row=game.put(listing,Control.new(),0,y,752,76)
	line(row,24,0,704)
	fit(text(row,"",25,0,230,74,19),room.name,19)
	text(row,room.code,270,0,90,74,18,GOLD).add_theme_font_override("font",bold)
	text(row,"%d / %d"%[players,seats],350,0,98,74,18,INK,true)
	panel(row,476,33,8,8,tint,CLEAR,4)
	text(row,state,493,0,115,74,17,tint)
	if full:
		var plate=panel(row,612,15,116,44,"181725","353448")
		text(plate,"Full",0,0,116,44,18,MUTED,true)
		return
	var b=action(row,"Watch" if watch else "Join",612,15,116,44,join_room.bind(room.code),"242b3c" if watch else "302833","465773" if watch else "916939")
	symbol(b,"eye" if watch else "join",13 if watch else 19,12,BLUE if watch else GOLD)
	text(b,"Watch" if watch else "Join",38,0,74,44,18,BLUE if watch else GOLD,true)

func entry(parent,value,x,y,w,h,limit,kind=""):
	var e=edit(parent,value,x,y,w,19,limit)
	e.size.y=h*2
	e.select_all_on_focus=true
	e.add_theme_color_override("font_placeholder_color",Color("aaa7bf"))
	e.add_theme_color_override("caret_color",Color(GOLD))
	for state in ["normal","focus"]:
		var s=style("29293d" if kind else "10101e",GOLD if state=="focus" else "4b475e",12)
		s.set_border_width_all(2)
		s.content_margin_left=110 if kind in ["human","globe"] else 32
		s.content_margin_right=86 if kind else 24
		e.add_theme_stylebox_override(state,s)
	if kind:
		var pencil=icon(e,"edit",0,0)
		pencil.scale=Vector2(2,2)
		pencil.position=Vector2(2*w-91,h-32)
	if kind in ["human","globe"]:
		var glyph=icon(e,"human",0,0,GOLD) if kind=="human" else symbol(e,"globe",0,0)
		glyph.scale=Vector2(2,2)
		glyph.position=Vector2(18,18)
	return e

func primary(parent,caption,x,y,w,region,fn):
	var b=action(parent,caption,x,y,w,66,fn)
	b.draw.connect(func():
		var tint=Color(1,.84,.68) if b.button_pressed else Color(1.08,1.16,1.4) if b.is_hovered() or b.has_focus() else Color.WHITE
		b.draw_texture_rect_region(SHEET,Rect2(0,0,w,66),Rect2(4,region*2,w*2,132),tint))
	return b

func build_forms():
	code_input=entry(self,"",860,225,206,52,10)
	code_input.placeholder_text="Room code"
	code_input.clear_button_enabled=true
	code_input.text_changed.connect(func(value):
		var caret=code_input.caret_column
		if value!=value.to_upper():
			code_input.text=value.to_upper()
			code_input.caret_column=caret
		notify_error(""))
	code_input.text_submitted.connect(func(_v):join_code())
	var join=action(self,"Join room",1077,225,121,52,join_code,"392e26","c68a32")
	symbol(join,"join",19,14)
	text(join,"Join",59,0,61,52,20,GOLD)
	hint=text(self,HINT,860,282,338,56,17,MUTED)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	room_input=entry(self,game.lobby_name,860,444,338,49,24,"edit")
	room_input.placeholder_text="Room name"
	room_input.text_changed.connect(func(value):game.lobby_name=value)
	room_input.text_submitted.connect(func(_v):create_room())
	primary(self,"Create room",860,505,338,2,create_room)

func notify_error(message):
	hint.text=message if message else HINT
	hint.add_theme_color_override("font_color",Color(ERROR if message else MUTED))

func join_code():
	var code=code_input.text.strip_edges().to_upper()
	var valid=code.length()==4
	for letter in code:
		if letter<"A" or letter>"Z":valid=false
	if not valid:
		notify_error("Enter a four-letter room code.")
		return
	join_room(code)

func join_room(code):
	notify_error("")
	game.send({t="joinRoom",code=code})

func create_room():
	notify_error("")
	game.send({t="createRoom",name=room_input.text.strip_edges()})

func open_settings():
	var p=popup(settings,336,131,608,458)
	symbol(p,"server",30,30)
	sprite(p,Rect2(347,8,265,48),73,18,"ffffff",SHEET)
	line(p,28,75,552)
	var x=action(p,"Close",540,14,47,48,close_popup)
	icon(x,"close",17,18)
	text(p,"Commander name",30,91,340,38)
	commander=entry(p,game.nickname,30,130,548,53,16,"human")
	text(p,"Server address",30,200,340,38)
	address=entry(p,game.address,30,240,548,53,180,"globe")
	status=text(p,"Reconnect to apply changes.",30,296,548,48,17,MUTED)
	commander.text_submitted.connect(func(_v):address.grab_focus())
	address.text_submitted.connect(func(_v):reconnect())
	var back=action(p,"Cancel",30,363,172,64,close_popup,"ffbd4109","8f6936")
	text(back,"Cancel",0,0,172,64,20,GOLD,true)
	primary(p,"Reconnect",220,363,358,72,reconnect)
	focus_choices(p,2,1)

func reconnect():
	var url=address.text.strip_edges()
	if not game.valid_server(url):
		status.text="Use ws:// or wss:// and include the server path."
		status.add_theme_color_override("font_color",Color(ERROR))
		return
	game.address=url
	game.nickname=commander.text.strip_edges()
	game.connect_game()
