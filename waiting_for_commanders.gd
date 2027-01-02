extends "res://arcade_menu.gd"

const MODERN=preload("res://scenery/waiting_modern.png")
const FANTASY=preload("res://scenery/waiting_fantasy.png")
const SHEET=preload("res://scenery/waiting_actions.png")

var host=false
var watching=false
var exit_button
var status
var heading
var progress
var countdown
var shown_round=0

func _draw():
	draw_texture_rect(FANTASY if game.era.unit=="siege" else MODERN,Rect2(Vector2.ZERO,size),false)

func build(owner_game):
	configure(owner_game)
	host=game.mg!=null and game.mg.authority!=null
	watching=game.mine<0
	heading=text(self,"",83,148,179,54,22)
	progress=game.put(self,Control.new(),270,172,170,7)
	if watching:
		sprite(self,Rect2(266,0,200,44),264,440,"ffffff",SHEET)
	else:
		sprite(self,Rect2(0,0,242,44),265,439,"ffffff",SHEET)
	status=text(self,"Your purchases are locked in.",82,491,606,48,20,MUTED,true)
	if watching:fit(status,"You’ll join as a spectator when shopping ends.",19)
	build_chat()
	exit_button=action(self,"Leave",58,621,207,62,leave)
	sprite(exit_button,Rect2(696,6,36,34),-1,15,"ffffff",SHEET)
	text(exit_button,"End session" if host else "Leave match",41,0,166,62,20)
	sprite(self,Rect2(794,4,68,36),1149,634,"ffffff",SHEET)
	if game.shopping_status.get("ends"):
		sprite(self,Rect2(744,6,32,32),826,639,"ffffff",SHEET)
		right(self,"Shopping ends in",856,623,197,58,20,INK)
		countdown=text(self,"",1067,623,82,58,29,GOLD)
	else:
		right(self,"Battle starts automatically",684,622,452,58,21,INK)
	set_process(countdown!=null)

func build_chat():
	if game.mg:
		sprite(self,Rect2(534,5,40,34),1028,160,"ffffff",SHEET)
		text(self,"MG Connect",1074,153,140,46,17,MUTED)
	else:
		sprite(self,Rect2(590,5,36,34),1008,159,"ffffff",SHEET)
		text(self,"Custom server",1048,153,168,46,17,MUTED)
	empty_chat=game.put(self,Control.new(),738,219,484,272)
	sprite(empty_chat,Rect2(534,60,40,38),222,81,"ffffff",SHEET)
	text(empty_chat,"No messages yet",0,129,484,44,20,INK,true)
	text(empty_chat,"Say hello while you wait.",0,165,484,36,17,MUTED,true)
	var input=chat_fields(self,763,228,436,275,515)
	var send=action(self,"Send",1145,515,53,52,func():send_chat(input.text),"302837","916c3a")
	sprite(send,Rect2(641,5,36,34),9,9,"ffffff",SHEET)
	render_chat()

func refresh_round():
	var total=int(game.rules.rounds)
	var current=clampi(game.number+1,1,total)
	if current==shown_round:return
	shown_round=current
	fit(heading,"ROUND %d OF %d"%[current,total],22)
	for child in progress.get_children():child.queue_free()
	if total<=16:
		var step=170.0/total
		for i in total:meter(progress,i*step,0,step-5,7,GOLD if i<current else "484459")
	else:
		meter(progress,0,0,165,7,"484459")
		meter(progress,0,0,max(2,165.0*current/total),7,GOLD)

func refresh():
	refresh_round()
	# Only custom servers broadcast the ready list after each purchase phase vote.
	if game.mg or watching:return
	var ready=0
	var total=0
	for member in game.room.get("members",[]):
		if member.spectator or not member.get("conn",true):continue
		total+=1
		if member.id==game.my_id or member.id in game.shopping_status.done:ready+=1
	if total:status.text="%d of %d commanders ready"%[ready,total]

func _process(_delta):
	# Only the server starts battle, even if the local clock runs ahead.
	var seconds=maxi(0,ceili(game.shopping_status.ends/1000.0-Time.get_unix_time_from_system()))
	countdown.text="%d:%02d"%[seconds/60,seconds%60]

func shortcut(key):
	if key==KEY_ESCAPE:
		cancel()
		return true
	if key==KEY_T and not overlay and not game.chat_line.has_focus():
		game.chat_line.grab_focus()
		return true
	return false

func leave():
	var caption="Leave match"
	var message="AI will take over. You can return only as a spectator." if game.mg else "You’ll disconnect from this match."
	var title_x=0
	if host:
		caption="End session"
		message="Everyone will be disconnected."
		title_x=236
	elif watching:
		caption="Stop watching"
		message="You’ll leave spectator mode and exit this match."
		title_x=586
	var p=popup(exit_button,364,237,552,246)
	sprite(p,Rect2(696,6,36,34),24,24,"ffffff",SHEET)
	sprite(p,Rect2(title_x,50,210,44),72,19,"ffffff",SHEET)
	line(p,28,77,496)
	text(p,message,28,87,496,50,18)
	var back=action(p,"Cancel",28,162,226,56,close_popup,"ffbd4109","8f6936")
	text(back,"Cancel",0,0,226,56,20,GOLD,true)
	var confirm=action(p,"Confirm",270,162,254,56,func():
		close_popup()
		game.leave_room(),"ff907b")
	confirm.add_theme_stylebox_override("hover",style("ffac99",GOLD))
	confirm.add_theme_stylebox_override("pressed",style("ea806d",GOLD))
	text(confirm,caption,0,0,254,56,20,"171627",true)
	focus_choices(p,0,1)
