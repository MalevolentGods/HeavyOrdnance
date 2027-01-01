extends "res://arcade_menu.gd"

const MODERN=preload("res://scenery/keys_modern.png")
const FANTASY=preload("res://scenery/keys_fantasy.png")
const SHEET=preload("res://scenery/keys_actions.png")
const GREEN="88e3bc"
const KEY_NAMES={KEY_LEFT:"←",KEY_RIGHT:"→",KEY_UP:"↑",KEY_DOWN:"↓",KEY_SLASH:"/",KEY_CTRL:"Ctrl"}

var fantasy
var bold
var controls=["Aim left","Aim right","Power +","Power −","Weapon","Fire"]
var buttons=[]
var captions=[]
var commanders=[]
var dense
var hint
var edit_icon
var check_icon

func build(owner_game):
	configure(owner_game)
	fantasy=game.era.unit=="siege"
	if fantasy:
		controls[4]="Spell"
		controls[5]="Cast"
	bold=face.duplicate()
	bold.variation_embolden=1.1
	# Simultaneous controls are indexed by human order, skipping bot slots.
	for i in game.players.size():
		var player=game.players[i]
		if player.type=="human":
			commanders.append({name=player.name if not player.name.strip_edges().is_empty() else game.db.DEFAULT_NAMES[i],color=player.color})
	var count=commanders.size()
	dense=count>4
	var card=panel(self,58,128 if dense else 143,1164,476 if dense else 448,"181827fa","494157",12)
	sprite(card,Rect2(0,72,350,48),18,12,"ffffff",SHEET)
	right(card,"1 human player" if count==1 else "%d human players"%count,899,8,238,50,18,MUTED)
	line(card,24,65,1116)
	if count:
		build_grid(card,count)
		edit_icon=icon(self,"edit",63,643,GOLD)
		check_icon=icon(self,"check",64,645,GREEN)
		check_icon.hide()
		hint=text(self,"Select a control, then press a new key.",98,622,748,60,19)
	if count<3:small_roster(card,count)
	var done=action(self,"Done",874,621,348,66,game.custom_game)
	done.draw.connect(draw_primary.bind(done,SHEET,2))

func _draw():
	draw_texture_rect(FANTASY if fantasy else MODERN,Rect2(Vector2.ZERO,size),false)

func strong(parent,s,x,y,w,h,px,color=INK,center=false):
	var l=text(parent,"",x,y,w,h,px,color,center)
	l.add_theme_font_override("font",bold)
	fit(l,s,px)
	return l

func build_grid(card,count):
	strong(card,"COMMANDER",26,69,235,42,16,MUTED)
	for j in controls.size():
		strong(card,controls[j].to_upper(),292+j*142,69,127,42,16,GOLD,true)
	var step=35 if dense else 78
	for i in count:
		var y=(111 if dense else 127)+step*i
		var t=commanders[i]
		if dense:
			meter(card,28,y+9,15,15,t.color)
			strong(card,t.name,59,y,222,32,17)
		else:
			unit(card,t,26,y+6)
			strong(card,t.name,116,y,165,49,20)
			if i<count-1:line(card,24,y+63,1116)
		for j in controls.size():
			var index=buttons.size()
			var h=30 if dense else 48
			var b=action(card,"Binding "+str(index),292+j*142,y,127,h,listen.bind(index),"323147","55516a")
			var face_style=b.get_theme_stylebox("normal")
			face_style.shadow_color=Color("090916")
			face_style.shadow_offset=Vector2(0,3)
			face_style.shadow_size=1
			b.set_meta("binding",index)
			buttons.append(b)
			captions.append(strong(b,key_name(game.keys[index]),4,0,119,h,16 if dense else 21,INK,true))

func small_roster(card,count):
	if count==0:
		icon(card,"human",573,152,GOLD)
		sprite(card,Rect2(600,72,320,48),422,194,"ffffff",SHEET)
		text(card,"Set a player to Human in Custom Game to assign keys.",0,248,1164,46,19,MUTED,true)
		return
	if count==1:
		line(card,24,216,1116)
		icon(card,"bot",30,269,GOLD)
		strong(card,"Playing with bots",67,257,550,42,19)
		text(card,"Bots control their own units. To share the keyboard, set another player to Human in Custom Game.",67,297,1050,42,18,MUTED)
	else:
		line(card,24,282,1116)
		sprite(card,Rect2(932,79,32,32),23,315,"ffffff",SHEET)
		strong(card,"Sharing a keyboard",65,309,550,42,19)
		text(card,"Both players can aim and fire at the same time. Choose keys you can reach together.",65,348,1050,42,18,MUTED)

func key_name(code):
	if KEY_NAMES.has(code):return KEY_NAMES[code]
	if code>=KEY_KP_0 and code<=KEY_KP_9:return "Num "+str(code-KEY_KP_0)
	if code>=KEY_EXCLAM and code<=KEY_ASCIITILDE:return char(code)
	return OS.get_keycode_string(code)

func target(index):
	return commanders[int(index/6)].name+"   ·   "+controls[index%6]

func listen(index):
	var p=popup(buttons[index],356,198,568,324)
	sprite(p,Rect2(374,72,220,48),22,16,"ffffff",SHEET)
	line(p,28,75,512)
	strong(p,target(index),20,88,528,50,23,INK,true)
	text(p,"Current key",166,146,122,44,18,MUTED)
	var key=panel(p,291,146,110,44,"382d25","c89036")
	strong(key,key_name(game.keys[index]),4,0,102,44,20,GOLD,true)
	text(p,"If the key is in use, the two controls will swap.",0,204,568,44,18,MUTED,true)
	var cancel_button=action(p,"Cancel",190,259,188,46,close_popup)
	sprite(cancel_button,Rect2(968,80,50,28),24,9,"ffffff",SHEET)
	text(cancel_button,"Cancel",84,0,102,46,18)
	focus_choices(p,0,1)

func shortcut(code):
	if code==KEY_ESCAPE:
		if overlay:close_popup()
		else:game.custom_game()
		return true
	if not overlay:return false
	if code==KEY_NONE or code==KEY_UNKNOWN:return true
	var index=opener.get_meta("binding")
	var old=game.keys[index]
	close_popup()
	if old==code:return true
	var other=game.keys.find(code)
	var message=key_name(old)+"  →  "+key_name(code)
	if other>=0:
		game.keys[other]=old
		if other<captions.size():
			fit(captions[other],key_name(old),16 if dense else 21)
			message="Swapped "+key_name(old)+" and "+key_name(code)
	game.keys[index]=code
	fit(captions[index],key_name(code),16 if dense else 21)
	edit_icon.hide()
	check_icon.show()
	hint.add_theme_color_override("font_color",Color(GREEN))
	fit(hint,target(index)+"    "+message,19)
	return true
