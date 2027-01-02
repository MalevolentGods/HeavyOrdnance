extends Control

# The arcade screens share the 1280 × 720 FigCraft grid and 2× icon atlas.
const ART=preload("res://scenery/custom_actions.png")
const EQUIPMENT_ART=preload("res://scenery/equipment_actions.png")
const EXIT_ART=preload("res://scenery/waiting_actions.png")
const INK="fff9ec"
const GOLD="ffbf41"
const MUTED="bcbacb"
const DIM="9392ac"
const EDGE="39384b"
const CLEAR="00000000"
const ICONS=["human","bot","edit","keys","back","close","plus","sliders","Modern","Fantasy","check","down","next","minus"]

var game
var face=FontVariation.new()
var overlay
var opener
var empty_chat
var chat_history=[]

func configure(owner_game):
	game=owner_game
	var family=SystemFont.new()
	family.font_names=PackedStringArray(["Avenir Next","Segoe UI","Arial"])
	family.font_weight=500
	family.hinting=TextServer.HINTING_NONE
	face.base_font=family
	face.variation_embolden=.68
	size=Vector2(1280,720)
	scale=Vector2(1.2,1.2)

func draw_primary(button,atlas,y):
	var state=0
	if not button.disabled:
		if button.button_pressed:state=2
		elif button.is_hovered() or button.has_focus():state=1
	var region=Rect2((2+352*state)*2,y*2,696,132)
	button.draw_texture_rect_region(atlas,Rect2(Vector2.ZERO,button.size),region,Color(1,1,1,.4 if button.disabled else 1.))

func style(fill,edge=CLEAR,r=6):
	var s=StyleBoxFlat.new()
	s.bg_color=Color(fill)
	s.border_color=Color(edge)
	s.set_border_width_all(1)
	s.set_corner_radius_all(r)
	return s

func panel(parent,x,y,w,h,fill,edge,r=6):
	var p=game.put(parent,Panel.new(),x,y,w,h)
	p.add_theme_stylebox_override("panel",style(fill,edge,r))
	return p

func line(parent,x,y,w,h=1):
	var l=game.put(parent,ColorRect.new(),x,y,w,h)
	l.color=Color(EDGE)
	l.mouse_filter=MOUSE_FILTER_IGNORE

func text(parent,caption,x,y,w,h,px=18,color=INK,center=false):
	var l=game.label(parent,caption,x,y,w*2,h*2,px*2,color,false,center)
	l.scale=Vector2(.5,.5)
	l.add_theme_font_override("font",face)
	return l

func sprite(parent,region,x,y,tint="ffffff",atlas=ART):
	var tex=AtlasTexture.new()
	tex.atlas=atlas
	tex.region=Rect2(region.position*2,region.size*2)
	var image=game.put(parent,TextureRect.new(),x,y,region.size.x,region.size.y)
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.texture=tex
	image.modulate=Color(tint)
	image.mouse_filter=MOUSE_FILTER_IGNORE
	return image

func unit(parent,t,x,y):
	var i=game.db.TEAM_COLORS.find_custom(func(c):return c.hex==t.color)
	if i>=0:sprite(parent,Rect2(80*i,48 if game.era.unit=="siege" else 0,80,48),x-6,y-5)
	else:meter(parent,x+10,y+6,42,26,t.color)

func fit(l,s,px):
	if l.text==s:return
	l.text=s
	var font=l.get_theme_font("font")
	while px>12 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px*2).x>l.size.x:px-=1
	l.add_theme_font_size_override("font_size",px*2)
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func meter(parent,x,y,w,h,color):
	var p=panel(parent,x,y,w,h,color,CLEAR,2)
	p.get_theme_stylebox("panel").set_border_width_all(0)
	p.mouse_filter=MOUSE_FILTER_IGNORE
	return p

func right(parent,caption,x,y,w,h,px,color):
	var l=text(parent,caption,x,y,w,h,px,color)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	return l

func toggle_button(parent,caption,x,y,fn):
	var b=action(parent,caption,x,y,106,48,fn)
	sprite(b,Rect2(1060,728,106,48),0,0,"ffffff",EQUIPMENT_ART)
	return b

func set_toggle(b,enabled):
	b.get_child(0).texture.region.position.x=2120 if enabled else 2340
	b.modulate.a=.55 if b.disabled else 1.

func icon(parent,kind,x,y,tint=MUTED):
	return sprite(parent,Rect2(ICONS.find(kind)*40,98,40,38),x-8,y-8,tint)

func action(parent,caption,x,y,w,h,fn,fill=CLEAR,edge=CLEAR):
	var b=game.put(parent,Button.new(),x,y,w,h)
	b.name=caption
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal",style(fill,edge))
	b.add_theme_stylebox_override("hover",style("393347",GOLD))
	b.add_theme_stylebox_override("pressed",style("513829",GOLD))
	b.add_theme_stylebox_override("focus",style(CLEAR,GOLD))
	b.add_theme_stylebox_override("disabled",style(CLEAR))
	if fn.is_valid():b.pressed.connect(fn)
	return b

func link(parent,caption,kind,x,y,w,h,fn,tint=GOLD,px=17):
	var b=action(parent,caption,x,y,w,h,fn)
	icon(b,kind,13,h/2-10,GOLD)
	text(b,caption,50,0,w-50,h,px,tint)
	return b

func edit(parent,value,x,y,w,px,limit):
	var e=game.put(parent,LineEdit.new(),x,y,w*2,88)
	e.scale=Vector2(.5,.5)
	e.add_theme_stylebox_override("normal",style(CLEAR))
	e.add_theme_stylebox_override("focus",style("100f1d",GOLD))
	e.add_theme_font_override("font",face)
	e.add_theme_font_size_override("font_size",px*2)
	e.add_theme_color_override("font_color",Color(INK))
	e.max_length=limit
	e.text=str(value)
	e.text_submitted.connect(func(_v):e.release_focus())
	return e

func selector(parent,caption,x,y,w,offset=16,px=17,tint=INK):
	var b=action(parent,caption,x,y,w,44,Callable(),"29293d",EDGE)
	var l=text(b,caption,offset,0,w-offset-32,44,px,tint)
	l.name="Value"
	icon(b,"down",w-32,13)
	return b

func counter(parent,x,y,value,limit,adjust):
	var plate=panel(parent,x,y,282,44,"29293d",EDGE)
	var input=edit(plate,value,53,0,176,21,limit)
	input.alignment=HORIZONTAL_ALIGNMENT_CENTER
	for delta in [-1,1]:
		var more=delta>0
		line(plate,230 if more else 51,8,1,28)
		var b=action(plate,"More" if more else "Less",231 if more else 0,0,51,44,adjust.bind(delta))
		icon(b,"plus" if more else "minus",17 if more else 13,14 if more else 12,GOLD)
	return input

func open_choices(b,values,current,caption_for,choose,prefer_above=false):
	var h=16+44*values.size()
	var pos=get_global_transform().affine_inverse()*b.global_position
	var y=pos.y+48
	# Prefer opening upwards near the footer, unless the list is too tall.
	if (prefer_above or y+h>size.y-20) and pos.y>=h+8:y=pos.y-h-4
	y=min(y,size.y-h-4)
	var p=popup(b,pos.x,y,282,h,false)
	for i in values.size():
		var value=values[i]
		var caption=caption_for.call(value)
		var item=action(p,caption,8,8+i*44,266,44,func():
			close_popup()
			b.get_node("Value").text=caption
			choose.call(value))
		text(item,caption,11,0,220,44,17)
		if value==current:icon(item,"check",231,16,GOLD)
	focus_choices(p,values.find(current),1)

func popup(b,x,y,w,h,dim=true):
	opener=b
	overlay=game.put(self,ColorRect.new(),0,0,1280,720)
	overlay.color=Color("08081792" if dim else CLEAR)
	overlay.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			close_popup())
	return panel(overlay,x,y,w,h,"201f32","716985",10)

# Keep tab and arrow navigation inside the open menu.
func focus_choices(p,selected,stride,horizontal=false):
	var items=p.get_children().filter(func(n):return (n is Button or n is LineEdit) and n.focus_mode!=FOCUS_NONE)
	for i in items.size():
		var b=items[i]
		b.focus_previous=b.get_path_to(items[i-1])
		b.focus_next=b.get_path_to(items[(i+1)%items.size()])
		var offsets=[-stride,stride,-1,1] if horizontal else [-1,1,-stride,stride]
		for j in 4:
			var target=i+offsets[j]
			var neighbor=items[target] if target>=0 and target<items.size() else b
			b.set(["focus_neighbor_top","focus_neighbor_bottom","focus_neighbor_left","focus_neighbor_right"][j],b.get_path_to(neighbor))
	if p.is_visible_in_tree():items[max(0,selected)].grab_focus()

func close_popup():
	remove_child(overlay)
	overlay.queue_free()
	overlay=null
	if opener:opener.grab_focus()

func cancel():
	if overlay:
		close_popup()
		return
	var active=get_viewport().gui_get_focus_owner()
	if active is LineEdit:active.release_focus()
	else:leave()

func leave():
	game.menu()

func confirm_button(parent,x,y,w,h,fn,caption,danger,px):
	var b=action(parent,"Confirm",x,y,w,h,fn,"ff907b" if danger else GOLD)
	b.add_theme_stylebox_override("hover",style("ffac99" if danger else "ffcf75",INK))
	b.add_theme_stylebox_override("pressed",style("ea806d" if danger else "ed9e34",GOLD))
	text(b,caption,0,0,w,h,px,"171627",true)

func match_exit_caption():
	if game.mg and game.mg.authority:return "End session"
	return "Stop watching" if game.mine<0 else "Leave match"

func confirm_match_exit(b,from_battle=false):
	var caption=match_exit_caption()
	var message="AI will take over. You can only return as a spectator." if game.mg else "You’ll disconnect from this match."
	var title_x=0
	if game.mg and game.mg.authority:
		message="This will end the match and disconnect everyone."
		title_x=236
	elif game.mine<0:
		message="You’ll leave spectator mode. The match will continue."
		title_x=586
	var p=popup(b,364,237,552,246)
	sprite(p,Rect2(696,6,36,34),24,24,"ffffff",EXIT_ART)
	sprite(p,Rect2(title_x,50,210,44),72,19,"ffffff",EXIT_ART)
	var close=action(p,"Close",484,14,47,48,close_popup)
	icon(close,"close",17,18)
	line(p,28,75,496)
	fit(text(p,"",28,87,496,50,18),message,18)
	var back=action(p,"Cancel",28,162,226,56,close_popup,"ffbd4109","8f6936")
	text(back,"Cancel",0,0,226,56,20,GOLD,true)
	confirm_button(p,270,162,254,56,func():
		if from_battle and not game.mg:
			game.menu()
			return
		if not from_battle:close_popup()
		game.leave_room(),caption,true,20)
	focus_choices(p,1,1)

func standard_controls(fantasy,simultaneous,online):
	var entries={"Aim":"←   →","Adjust power":"↑   ↓","Fine adjustment":"Shift + arrows","Aim and power":"Drag","Change spell" if fantasy else "Change weapon":"Q   E","Cast" if fantasy else "Fire":"Space  /  Enter"}
	if not simultaneous:entries["Drive or aim"]="F"
	entries["Repair"]="R"
	if online:entries["Online chat"]="T"
	return entries

func show_control_rows(p,entries):
	var y=86
	for s in entries:
		text(p,s,28,y,210,41,18)
		right(p,entries[s],243,y,196,41,18,GOLD)
		y+=41
	focus_choices(p,0,1)

func room_chat_shortcut(key):
	if key==KEY_ESCAPE:
		cancel()
		return true
	if key!=KEY_T or overlay or get_viewport().gui_get_focus_owner() is LineEdit:return false
	game.chat_line.grab_focus()
	return true

func chat_fields(p,x,y,w,h,input_y):
	var log_view=game.put(p,RichTextLabel.new(),x,y,w*2,h*2)
	game.chat_log=log_view
	log_view.scale=Vector2(.5,.5)
	log_view.add_theme_font_override("normal_font",face)
	var bold=face.duplicate()
	bold.variation_embolden=1.1
	log_view.add_theme_font_override("bold_font",bold)
	log_view.add_theme_font_size_override("normal_font_size",36)
	log_view.add_theme_color_override("default_color",Color(INK))
	log_view.scroll_following=true
	log_view.selection_enabled=true
	log_view.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var input=edit(p,"",x-1,input_y,w-65,18,200)
	game.chat_line=input
	input.size.y=104
	input.placeholder_text="Type a message…"
	input.add_theme_color_override("font_placeholder_color",Color("a6a2bb"))
	input.add_theme_color_override("caret_color",Color(GOLD))
	for state in ["normal","focus"]:
		var border=style("100f1f",GOLD if state=="focus" else "49445e",14)
		border.set_border_width_all(2)
		border.content_margin_left=32
		border.content_margin_right=24
		input.add_theme_stylebox_override(state,border)
	input.text_submitted.connect(send_chat)
	return input

func send_chat(value):
	if value.strip_edges():
		game.send({t="chat",text=value})
		game.chat_line.clear()
	if is_visible_in_tree():game.chat_line.grab_focus()

func render_chat():
	empty_chat.visible=game.messages.is_empty()
	var log_view=game.chat_log
	log_view.visible=not empty_chat.visible
	if chat_history==game.messages:return
	# Keep text literal. Neither commander names nor messages are BBCode.
	var append=game.messages.size()==chat_history.size()+1 and game.messages.slice(0,-1)==chat_history
	if not append:log_view.clear()
	for i in range(chat_history.size() if append else 0,game.messages.size()):
		var entry=game.messages[i]
		var sender=entry.get("from","")
		if i:
			log_view.push_font_size(30)
			log_view.add_text("\n\n")
			log_view.pop()
		if sender:
			var color=entry.get("color",MUTED)
			for m in game.room.members:
				if m.name==sender:color=m.color
			log_view.push_color(Color(color).lightened(.32))
			log_view.push_bold()
			log_view.push_font_size(34)
			log_view.add_text(sender+"\n")
			log_view.pop()
			log_view.pop()
			log_view.pop()
		log_view.push_color(Color(INK if sender else MUTED))
		log_view.add_text(entry.text)
		log_view.pop()
	chat_history=game.messages.duplicate()
