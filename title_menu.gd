extends Control

# The FigCraft frames use 1280 × 720 coordinates. Each atlas cell has two
# pixels of padding at design size, with normal, hover and pressed columns.
const LOGO=preload("res://scenery/menu_title.png")
const ACTIONS=preload("res://scenery/menu_actions.png")
const ITEMS=["Quick Play","Continue","Custom Game","Multiplayer","Leaderboards","Settings","Quit"]

class Action extends BaseButton:
	var row:int
	var progress:String
	var progress_font:Font

	func _draw():
		var state=0
		if get_draw_mode() in [DRAW_PRESSED,DRAW_HOVER_PRESSED]:
			state=2
		elif has_focus():
			state=1
		var origin=Vector2(2+state*352,2+row*70)
		draw_texture_rect_region(ACTIONS,Rect2(Vector2.ZERO,size),Rect2(origin*2,size*2))
		if not progress.is_empty():
			var ink=Color("151324") if state==2 else Color("c5bdc6")
			draw_set_transform(Vector2(191,29),0,Vector2(.5,.5))
			draw_string(progress_font,Vector2.ZERO,progress,HORIZONTAL_ALIGNMENT_LEFT,236,24,ink)

var fade=GradientTexture1D.new()

func _init():
	size=Vector2(1280,720)
	scale=Vector2(1.2,1.2)
	mouse_filter=MOUSE_FILTER_IGNORE
	fade.gradient=Gradient.new()
	fade.gradient.offsets=PackedFloat32Array([0,.2,.4,.6,.8,1])
	fade.gradient.colors=PackedColorArray([Color("090918ff"),Color("0b0b1afc"),Color("0e0d1ced"),Color("110f20cb"),Color("14112445"),Color("15132400")])

func _draw():
	draw_texture_rect(fade,Rect2(0,0,729,720),false)
	draw_texture_rect(LOGO,Rect2(67,47,362,210),false)

func build(callbacks:Dictionary,progress:String):
	var y=253
	var buttons=[]
	for i in ITEMS.size():
		var caption=ITEMS[i]
		if caption=="Continue" and progress.is_empty():continue
		if caption=="Settings":
			var line=ColorRect.new()
			line.color=Color("efe5ff3b")
			line.position=Vector2(68,y+6)
			line.size=Vector2(348,1)
			line.mouse_filter=MOUSE_FILTER_IGNORE
			add_child(line)
			y+=14
		var b=Action.new()
		b.name=caption
		b.row=i
		b.position=Vector2(68,y)
		b.size=Vector2(348,66 if i==0 else 50)
		b.focus_mode=Control.FOCUS_ALL
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		if caption=="Continue":
			b.progress=progress
			var font=SystemFont.new()
			font.font_names=PackedStringArray(["Avenir Next","Segoe UI","Arial"])
			font.font_weight=700
			b.progress_font=FontVariation.new()
			b.progress_font.base_font=font
			b.progress_font.spacing_glyph=2
		b.pressed.connect(callbacks[caption])
		b.mouse_entered.connect(b.grab_focus)
		b.mouse_exited.connect(b.release_focus)
		add_child(b)
		buttons.append(b)
		y+=80 if i==0 else 54
	for i in buttons.size():
		buttons[i].focus_neighbor_top=buttons[i].get_path_to(buttons[i-1])
		buttons[i].focus_neighbor_bottom=buttons[i].get_path_to(buttons[(i+1)%buttons.size()])

func _unhandled_key_input(event):
	if get_viewport().gui_get_focus_owner()!=null:return
	if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_accept"):
		var first=get_node("Quick Play")
		if event.is_action_pressed("ui_up"):get_node("Quit").grab_focus()
		else:first.grab_focus()
		get_viewport().set_input_as_handled()
		if event.is_action_pressed("ui_accept"):first.pressed.emit()
