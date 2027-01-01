extends "res://arcade_menu.gd"

const SKY=preload("res://scenery/multiplayer_sky.png")
const SHEET=preload("res://scenery/multiplayer_actions.png")
# Headings, glyphs and action rows follow the 2× FigCraft sheet.
const HEADINGS=["Join by invite","Host a match","How to host","Custom server","Connecting","Rejoining","Hosting"]
const SYMBOLS=["signal","people","book","clipboard","server","return","warn","lock","globe"]
const ACTIONS=["Join Match","Rejoin Match","Host Online","Connect","Got it"]
const ERROR="ff907b"
const SUCCESS="88e3bc"

var commander
var invite
var clear_button
var join_button
var hint
var hint_icon
var custom
var server_address
var saved_code=""
var rejoining=false

func build(owner_game,server=false,hosting=false):
	configure(owner_game)
	saved_code=game.read_save(game.MG_REJOIN,{}).get("code","")
	build_join()
	build_host()
	link(self,"Back","back",48,621,130,62,game.menu,INK,21)
	custom=action(self,"Custom server",978,621,244,62,show_server)
	symbol(custom,"server",34,19)
	text(custom,"Custom server",72,0,160,62,21)
	icon(custom,"next",229,21,GOLD)
	if game.mg or game.peer:
		progress(hosting)
	elif server:
		show_server(game.network_status)
	else:
		if is_visible_in_tree():invite.grab_focus()
		if game.network_status in ["You left the room.","Session ended."]:
			set_hint(game.network_status,"signal",MUTED)
		elif game.network_status:
			show_error(game.network_status)

func _draw():
	draw_texture_rect(SKY,Rect2(Vector2.ZERO,size),false)

func heading(parent,caption,x,y):
	var i=HEADINGS.find(caption)
	sprite(parent,Rect2(616+256*(i%2),48*int(i/2),248,46),x-4,y-2,"ffffff",SHEET)

func symbol(parent,kind,x,y,tint=GOLD):
	return sprite(parent,Rect2(612+48*SYMBOLS.find(kind),195,42,38),x-8,y-8,tint,SHEET)

func primary(parent,caption,x,y,w,fn):
	var b=action(parent,caption,x,y,w,66,fn)
	for state in ["normal","focus","hover","pressed"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.draw.connect(func():
		var pressed=b.button_pressed
		var highlight=b.is_hovered() or b.has_focus()
		var tint=Color(1,.83,.68) if pressed else Color(1.08,1.16,1.4) if highlight else Color.WHITE
		var region=Rect2(4,4+140*ACTIONS.find(b.name),w*2,132)
		b.draw_texture_rect_region(SHEET,Rect2(0,3 if pressed else 0,w,66),region,tint))
	return b

func entry(parent,caption,value,x,y,w,limit):
	var code=caption=="Invite code"
	var e=edit(parent,value,x,y,w,18 if code else 20,limit)
	e.name=caption
	if code:
		var spaced=face.duplicate()
		spaced.spacing_glyph=2
		e.add_theme_font_override("font",spaced)
	e.size.y=110
	e.add_theme_stylebox_override("focus",style(CLEAR))
	e.add_theme_color_override("font_placeholder_color",Color("aba6bd"))
	e.add_theme_color_override("caret_color",Color(GOLD))
	e.add_theme_color_override("selection_color",Color("765336"))
	e.select_all_on_focus=not code
	e.focus_entered.connect(field_style.bind(e,false))
	e.focus_exited.connect(field_style.bind(e,false))
	field_style(e)
	if not code:
		var glyph=icon(e,"human",0,0,GOLD) if caption=="Commander name" else symbol(e,"globe",0,0)
		glyph.scale=Vector2(2,2)
		glyph.position=Vector2(18,18)
		var pencil=icon(e,"edit",0,0)
		pencil.scale=Vector2(2,2)
		pencil.position=Vector2(2*w-91,22)
	return e

func field_style(e,invalid=false):
	var code=e.name=="Invite code"
	var edge=ERROR if invalid else "ae8143" if e.has_focus() else EDGE
	var s=style("100f1f" if code else "29293d",edge,12)
	s.set_border_width_all(2)
	s.content_margin_left=32 if code else 110
	s.content_margin_right=94
	e.add_theme_stylebox_override("normal",s)

func build_join():
	var p=panel(self,58,143,654,448,"181827fa","494157",12)
	heading(p,"Join by invite",25,16)
	line(p,24,65,606)
	symbol(p,"signal",489,22)
	text(p,"MG Connect",528,10,120,46,17,MUTED)
	text(p,"Commander name",25,80,360,38)
	commander=entry(p,"Commander name",game.nickname,24,120,606,16)
	commander.text_changed.connect(func(v):game.nickname=v)
	text(p,"Invite code",25,193,350,38)
	invite=entry(p,"Invite code",game.mg_code,24,233,471,48)
	invite.placeholder_text="MG-XXXX-XXXX-XXXX-XXXX-XXXX"
	invite.text_changed.connect(invite_changed)
	invite.text_submitted.connect(func(_v):game.start_mg(false))
	commander.text_submitted.connect(func(_v):invite.grab_focus())
	clear_button=action(p,"Clear",449,238,44,45,set_invite.bind(""))
	icon(clear_button,"close",15,16)
	var paste=action(p,"Paste",507,233,123,55,paste_invite,"30283a","8f6936")
	symbol(paste,"clipboard",17,17)
	text(paste,"Paste",49,0,72,55,18,GOLD)
	hint_icon=symbol(p,"lock",26,303,MUTED)
	hint=text(p,"",57,291,573,44,16,MUTED)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	join_button=primary(p,"Join Match",24,358,606,game.start_mg.bind(false))
	refresh_invite()

func paste_invite():
	var value=DisplayServer.clipboard_get().strip_edges()
	if value.is_empty():
		show_error("Copy the invite code from your host first.")
		return
	set_invite(value)

func set_invite(value):
	invite.text=value
	invite.caret_column=invite.text.length()
	if is_visible_in_tree():invite.grab_focus()
	invite_changed(invite.text)

func invite_changed(value):
	game.mg_code=value
	game.network_status=""
	refresh_invite()

func refresh_invite():
	rejoining=not saved_code.is_empty() and game.Session.Link.clean_code(game.mg_code)==saved_code
	clear_button.visible=not game.mg_code.is_empty()
	join_button.name="Rejoin Match" if rejoining else "Join Match"
	join_button.queue_redraw()
	field_style(invite)
	if rejoining:set_hint("Rejoin within two minutes to reclaim your seat.","return",SUCCESS)
	else:set_hint("No account needed to join.","lock",MUTED)

func set_hint(message,kind,color):
	hint_icon.texture.region.position.x=(612+48*SYMBOLS.find(kind))*2
	hint_icon.modulate=Color(color)
	hint.text=message
	hint.add_theme_color_override("font_color",Color(color))

func show_error(message):
	set_hint(message,"warn",ERROR)
	field_style(invite,true)

func build_host():
	var p=panel(self,738,143,484,448,"181827fa","494157",12)
	heading(p,"Host a match",25,16)
	line(p,24,65,436)
	symbol(p,"people",294,21)
	text(p,"Up to 8 people",329,10,150,46,17,MUTED)
	sprite(p,Rect2(620,246,436,157),24,87,"ffffff",SHEET)
	if game.mg_grant:
		text(p,"Create a private lobby and share your\ninvite code with friends.",25,259,436,72,19)
		primary(p,"Host Online",24,358,436,game.start_mg.bind(true))
	else:
		text(p,"Start a private match in MG Launcher,\nthen share the invite code with friends.",25,259,436,72,19)
		var b=action(p,"How to host",24,358,436,64,Callable(),"ffbd4109","8f6936")
		symbol(b,"book",142,21)
		text(b,"How to host",180,0,240,64,20,GOLD)
		b.pressed.connect(show_help.bind(b))

func dialog(b,caption,kind,w,h,closable=true):
	var p=popup(b,(1280-w)/2,(720-h)/2,w,h)
	heading(p,caption,77,22)
	symbol(p,kind,30,30)
	line(p,28,75,w-56)
	if closable:
		var x=action(p,"Close",w-68,14,47,48,close_popup)
		icon(x,"close",17,18)
	return p

func show_help(b):
	var p=dialog(b,"How to host","book",628,460)
	var steps=[
		["Sign in to MG Launcher.","Use your account to host a private match."],
		["Find Heavy Ordnance.","Choose Host online on the game card."],
		["Share your invite.","In the lobby, select Copy invite and send the code privately."]]
	for i in steps.size():
		var y=103+84*i
		panel(p,30,y+2,38,38,"3a2c30",CLEAR,19)
		text(p,str(i+1),30,y+2,38,38,20,GOLD,true)
		text(p,steps[i][0],88,y-7,520,34,21)
		text(p,steps[i][1],88,y+22,520,34,17,MUTED)
	primary(p,"Got it",30,365,568,close_popup)
	focus_choices(p,1,1)

func show_server(message=""):
	var p=dialog(custom,"Custom server","server",608,458)
	text(p,"Commander name",30,91,340,38)
	var player=entry(p,"Commander name",game.nickname,30,130,548,16)
	player.text_changed.connect(func(v):
		game.nickname=v
		commander.text=v)
	text(p,"Server address",30,200,340,38)
	server_address=entry(p,"Server address",game.address,30,240,548,180)
	server_address.text_changed.connect(func(v):
		game.address=v.strip_edges()
		server_hint(""))
	player.text_submitted.connect(func(_v):server_address.grab_focus())
	server_address.text_submitted.connect(func(_v):game.connect_game())
	game.widgets.net=text(p,"",30,296,548,48,17,MUTED)
	game.widgets.net.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	server_hint(message)
	cancel_button(p,30,363,172)
	primary(p,"Connect",220,363,358,game.connect_game)
	focus_choices(p,2,1)

func server_hint(message):
	var status=game.widgets.net
	status.text=message if message else "Use the full WebSocket address from your host."
	status.add_theme_color_override("font_color",Color(ERROR if message else MUTED))
	field_style(server_address,not message.is_empty())

func progress(hosting):
	var title="Connecting"
	if hosting:title="Hosting"
	elif rejoining and game.mg:title="Rejoining"
	var p=dialog(null,title,"signal",504,232,false)
	game.widgets.net=text(p,game.network_status,30,81,444,56,18)
	game.widgets.net.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	cancel_button(p,30,143,444)
	focus_choices(p,0,1)

func cancel_button(p,x,y,w):
	var b=action(p,"Cancel",x,y,w,60,close_popup,"ffbd4109","8f6936")
	text(b,"Cancel",0,0,w,60,20,GOLD,true)

func close_popup():
	if game.mg:
		game.mg_end("")
		return
	if game.peer:
		game.cancel_server()
		return
	if opener==custom:
		game.widgets.erase("net")
		game.network_status=""
		server_address=null
	super.close_popup()

func cancel():
	if overlay:close_popup()
	else:game.menu()
