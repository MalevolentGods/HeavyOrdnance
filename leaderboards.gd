extends "res://arcade_menu.gd"

const SKY=preload("res://scenery/leaderboards_sky.png")
const SHEET=preload("res://scenery/leaderboards_actions.png")
const SOURCES=["Local","MG Connect","Custom Server"]
const EMPTY=["Finish a local campaign to record your best score.","Finish an MG Connect match to record your best score.","Finish a campaign on this server to set a score."]
const MEDALS=[GOLD,"d3dcf0","eda980"]

var sources=[]
var records
var help_button
var bold

func build(owner_game):
	configure(owner_game)
	bold=face.duplicate()
	bold.variation_embolden=1.1
	for i in SOURCES.size():
		var b=action(self,SOURCES[i],76,227+100*i,326,92,select_board.bind(i))
		sprite(b,Rect2(2,2+92*i,322,88),2,2,"ffffff",SHEET)
		sources.append(b)
	help_button=action(self,"How scores work",73,546,332,52,show_help)
	sprite(help_button,Rect2(660,204,30,30),5,12,"ffffff",SHEET)
	text(help_button,"How scores work",42,0,270,52,18)
	link(self,"Back","back",48,621,130,62,game.menu,INK,21)
	select_board(game.board_index)

func _draw():
	draw_texture_rect(SKY,Rect2(Vector2.ZERO,size),false)

func select_board(index):
	game.board_index=index
	for i in sources.size():
		sources[i].get_child(0).texture.region.position.x=656 if i==index else 4
	if records:
		remove_child(records)
		records.queue_free()
	records=game.put(self,Control.new(),446,143,776,462)
	sprite(records,Rect2(658,48*index,300,44),62,13,"ffffff",SHEET)
	var entries=[game.leaders,game.mg_leaders,game.remote][index]
	if entries==null or entries.is_empty():
		show_empty(index,entries==null)
		return
	text(records,"RANK",22,70,72,38,15,MUTED,true)
	text(records,"COMMANDER",116,70,310,38,15,MUTED)
	right(records,"SCORE",430,70,160,38,15,GOLD)
	right(records,"KILLS",640,70,88,38,15,MUTED)
	for i in min(10,entries.size()):
		add_entry(i,entries[i])

func add_entry(i,entry):
	var row=game.put(records,Control.new(),17,107+i*34,742,32)
	if i==0:sprite(row,Rect2(2,340,742,32),0,0,"ffffff",SHEET)
	elif i%2==0:panel(row,0,0,742,32,"27263a",CLEAR,5)
	var rank=text(row,str(i+1),5,0,72,32,19,MEDALS[i] if i<3 else MUTED,true)
	rank.add_theme_font_override("font",bold)
	var commander=text(row,"",99,0,310,32,19)
	commander.name="Commander"
	if i==0:commander.add_theme_font_override("font",bold)
	fit(commander,entry.name,19)
	var score=right(row,"",413,0,160,32,19,GOLD)
	score.add_theme_font_override("font",bold)
	fit(score,game.group_digits(entry.score),19)
	fit(right(row,"",623,0,88,32,19,INK),str(int(entry.kills)),19)

func show_empty(index,offline):
	sprite(records,Rect2(810,197,120,84),327,99,"ffffff",SHEET)
	sprite(records,Rect2(407 if offline else 2,280,400,48),188,196,"ffffff",SHEET)
	var hint="Connect through Multiplayer to see its top scores." if offline else EMPTY[index]
	text(records,hint,28,245,720,44,18,MUTED,true)
	if not offline:return
	var b=action(records,"Open server",241,311,294,56,game.mg_menu.bind(true),"302733","a77939")
	sprite(b,Rect2(705,204,36,36),19,12,"ffffff",SHEET)
	text(b,"Custom server",68,0,184,56,20,GOLD)
	sprite(b,Rect2(755,204,24,32),254,12,"ffffff",SHEET)

func show_help():
	var p=popup(help_button,348,188,584,344)
	sprite(p,Rect2(660,204,30,30),25,25,"ffffff",SHEET)
	sprite(p,Rect2(658,148,300,44),73,18,"ffffff",SHEET)
	var b=action(p,"Close",516,14,47,48,close_popup)
	icon(b,"close",17,18)
	line(p,28,75,528)
	text(p,"Local and MG Connect",30,90,524,36,18,GOLD)
	var lines=["Each board saves the best campaign score for","each commander on this device. Higher scores","rank first. More kills break a tie."]
	for i in lines.size():fit(text(p,"",30,128+28*i,524,30),lines[i],18)
	text(p,"Custom Server",30,236,524,36,18,GOLD)
	fit(text(p,"",30,271,524,36),"The last connected server supplies its own rankings.",18)
	focus_choices(p,0,1)

func shortcut(k):
	if k==KEY_ESCAPE:
		cancel()
		return true
	if overlay or k not in [KEY_UP,KEY_DOWN]:return false
	var focus=get_viewport().gui_get_focus_owner()
	if focus and not sources.has(focus):return false
	select_board(wrapi(game.board_index+(1 if k==KEY_DOWN else -1),0,sources.size()))
	sources[game.board_index].grab_focus()
	return true
