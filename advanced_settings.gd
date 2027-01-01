extends "res://arcade_menu.gd"

const MODERN=preload("res://scenery/settings_modern.png")
const FANTASY=preload("res://scenery/settings_fantasy.png")
const SETTINGS=preload("res://scenery/settings_actions.png")
const SECTIONS=["Match", "Battlefield", "Ballistics", "Arms & economy", "Music & chatter"]
const FIELDS=[
	["rounds", "format", "order", "teams", "scoring"],
	["terrain", "walls", "windMode", "environment", "hostile"],
	["gravity", "drag", "tunneling", "suspend"],
	["startingCash", "arms", "interest", "market", "computersBuy"],
	["music", "taunts", "talkChance"]
]
const TIMER=[0,15,30,45,60,90]
const STEPS={"rounds": 1, "gravity": 5, "drag": 1, "suspend": 5, "talkChance": 5, "interest": 1, "arms": 1, "startingCash": 5000}
const PERCENT=["gravity","suspend","interest","talkChance"]
const TITLES={
	"rounds":"Rounds",
	"format":"Firing mode",
	"order":"Turn order",
	"teams":"Teams",
	"scoring":"Scoring",
	"terrain":"Terrain",
	"walls":"Walls",
	"windMode":"Wind",
	"environment":"Environment",
	"hostile":"Hazard damage",
	"gravity":"Gravity",
	"drag":"Air resistance",
	"tunneling":"Shell penetration",
	"suspend":"Suspended dirt",
	"startingCash":"Starting cash",
	"arms":"Arms level",
	"interest":"Bank interest",
	"market":"Free market",
	"computersBuy":"Bot purchases",
	"music":"Menu music",
	"taunts":"Tank chatter",
	"talkChance":"Chatter chance",
	"turnTime":"Turn timer"
}
const FANTASY_TITLES={"arms": "Magic level", "tunneling": "Spell penetration", "taunts": "Crew chatter"}
const HELP={
	"rounds":"Play between 1 and 1,000 rounds.",
	"hostile":"Let lightning and meteors deal damage.",
	"gravity":"Stronger gravity pulls shots down faster.",
	"drag":"Higher resistance slows shots in flight.",
	"tunneling":"Let shots burrow into the ground before exploding.",
	"suspend":"Chance that dirt stays suspended after a blast.",
	"startingCash":"Set above $0 to shop before the first round.",
	"arms":"Highest equipment tier available in the shop.",
	"interest":"Earn interest on unspent cash after each round.",
	"market":"Let demand change prices between rounds.",
	"computersBuy":"Allow bots to buy equipment.",
	"music":"Saved on this device.",
	"talkChance":"How often players speak when chatter is on."
}
const CHOICE_HELP={
	"format":{
		"sequential":"Players take turns firing one shot at a time.",
		"volley":"Everyone aims first, then all shots fire together.",
		"simultaneous":"Players aim and fire in real time."
	},
	"order":{
		"random":"Shuffle the order after everyone has fired.",
		"round-robin":"Take turns in a fixed rotation.",
		"winners-first":"Players with higher rankings go first.",
		"losers-first":"Players with lower rankings go first."
	},
	"teams":{
		"none":"Every player fights for themselves.",
		"standard":"Win when only your team remains.",
		"corporate":"Teammates share a single cash balance.",
		"vicious":"The last team standing fights among itself."
	},
	"scoring":{
		"standard":"Earn points for damage, kills and round wins.",
		"basic":"Earn points for kills and round wins.",
		"greedy":"Rank by cash and inventory value before points."
	},
	"terrain":{
		"random":"Pick a new landscape at random each round.",
		"hills":"Fight across rolling hills.",
		"mountains":"Use high peaks for cover.",
		"flat":"Fight on level ground."
	},
	"walls":{
		"open":"Shots can leave either side of the battlefield.",
		"concrete":"Shots stop when they hit a wall.",
		"padded":"Shots lose speed when they bounce.",
		"bounce":"Shots bounce without losing speed.",
		"spring":"Shots gain speed when they bounce.",
		"wrap":"Shots reappear on the opposite side.",
		"random":"Choose a random wall type each round.",
		"erratic":"Wall behavior can change between shots."
	},
	"windMode":{
		"changing":"Wind can shift between turns.",
		"constant":"Wind stays steady for the whole round.",
		"none":"Wind has no effect on shots."
	},
	"environment":{
		"clear":"No lightning or meteors.",
		"lightning":"Lightning strikes at random spots.",
		"meteors":"Meteors fall across the battlefield.",
		"random":"Choose a random hazard or clear skies each round."
	},
	"taunts":{
		"off":"Hide all battlefield speech bubbles.",
		"computers":"Only bots show speech bubbles.",
		"all":"All players can show speech bubbles."
	},
}

var section=-1
var tabs=[]
var card
var fields={}
var reset
var values
var defaults
var hosting=false
var fantasy=false
var timer_available=false

func build(owner_game):
	configure(owner_game)
	hosting=not game.room.is_empty()
	timer_available=hosting and game.mg!=null
	defaults=game.default_rules()
	defaults.turnTime=45
	defaults.music="on"
	# Room messages replace game.room. Keep pending edits together while the
	# host processes them, without changing the local campaign or its era.
	values=defaults.duplicate()
	values.merge(game.room.settings if hosting else game.rules,true)
	values.music="on" if game.music_enabled else "off"
	fantasy=values.era=="Fantasy"

	var left=panel(self,58,143,332,448,"181827fa","494157",12)
	title_art(left,0,25,16)
	line(left,24,65,284)
	for i in SECTIONS.size():
		var caption="Magic & economy" if i==3 and fantasy else SECTIONS[i]
		var tab=action(left,caption,17,80+i*69,298,58,show_section.bind(i))
		tab.draw.connect(func():
			if tab.has_focus() and section==i:
				tab.draw_rect(Rect2(-9,8,4,42),Color(INK)))
		var highlight=sprite(tab,Rect2(3,99,298,58),0,0,"ffffff",SETTINGS)
		var symbol=sprite(tab,Rect2(320+i*44,108,44,44),11,9,GOLD,SETTINGS)
		var label=text(tab,caption,63,0,229,58,20)
		tabs.append({button=tab,highlight=highlight,symbol=symbol,label=label})
	show_section(0)
	reset=action(self,"Reset section",50,621,240,62,confirm_reset)
	sprite(reset,Rect2(540,108,44,44),7,12,GOLD,SETTINGS)
	text(reset,"Reset section",50,0,185,62,21)
	var done=action(self,"Done",874,621,348,66,leave)
	done.draw.connect(draw_primary.bind(done,SETTINGS,162))

func _unhandled_key_input(event):
	if get_viewport().gui_get_focus_owner()!=null or overlay:return
	if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_accept"):
		tabs[section].button.grab_focus()
		get_viewport().set_input_as_handled()

func _draw():
	draw_texture_rect(FANTASY if fantasy else MODERN,Rect2(Vector2.ZERO,size),false)

func title_art(parent,index,x,y):
	sprite(parent,Rect2(index%4*264,int(index/4)*48,264,48),x-4,y-2,"ffffff",SETTINGS)

func show_section(index):
	if section==index:return
	section=index
	for i in tabs.size():
		var active=i==index
		var tab=tabs[i].button
		var empty=StyleBoxEmpty.new()
		tab.add_theme_stylebox_override("focus",empty if active else style(CLEAR,GOLD))
		tab.add_theme_stylebox_override("hover",empty if active else style("393347",GOLD))
		tab.add_theme_stylebox_override("pressed",empty if active else style("513829",GOLD))
		tabs[i].highlight.visible=active
		tabs[i].symbol.modulate=Color("151324" if active else GOLD)
		tabs[i].label.add_theme_color_override("font_color",Color("151324" if active else INK))
	if card:
		remove_child(card)
		card.queue_free()
	fields.clear()
	card=panel(self,412,143,810,448,"181827fa","494157",12)
	title_art(card,6 if fantasy and index==3 else index+1,25,16)
	line(card,24,65,762)
	icon(card,values.era,679,24,GOLD)
	text(card,values.era,713,10,90,46,17,MUTED)
	if timer_available:text(card,"MG Connect",558,10,114,46,16,GOLD)
	var keys=FIELDS[index].duplicate()
	if timer_available and index==0:keys.append("turnTime")
	var gap={3:99,4:86,5:73,6:61}[keys.size()]
	var y={3:105,4:94,5:83,6:75}[keys.size()]
	for i in keys.size():
		if i>0:line(card,24,y-int((gap-46)/2),762)
		build_field(keys[i],y)
		y+=gap
	refresh()

func build_field(key,y):
	var caption=FANTASY_TITLES.get(key,TITLES[key]) if fantasy else TITLES[key]
	var label=text(card,caption,24,y-1,466,29,19)
	var hint=text(card,"",24,y+24,474,24,15,MUTED)
	hint.add_theme_font_override("font",face.base_font)
	var unavailable=text(card,"—",504,y+1,282,44,18,DIM,true)
	var input
	var control
	if key in STEPS:
		input=counter(card,504,y+1,"",12,adjust.bind(key))
		control=input.get_parent()
		input.focus_entered.connect(func():
			input.text=str(int(values[key]))
			input.select_all.call_deferred())
		input.focus_exited.connect(commit_number.bind(key,input))
	elif key in CHOICE_HELP or key=="turnTime":
		input=selector(card,caption,504,y+1,282)
		input.pressed.connect(choose.bind(key,input))
		control=input
	else:
		input=action(card,caption,664,y+1,122,44,toggle.bind(key))
		input.draw.connect(draw_switch.bind(key,input))
		text(input,"",13,0,38,44,17).name="State"
		control=input
	fields[key]={label=label,hint=hint,unavailable=unavailable,input=input,control=control}

func draw_switch(key,b):
	var on=values[key]=="on"
	b.draw_style_box(style(GOLD,GOLD,16) if on else style("454358","646078",16),Rect2(59,6,63,32))
	b.draw_circle(Vector2(105 if on else 76,22),11,Color("151324" if on else "dfddec"),true,-1,true)

func why_disabled(key):
	if key=="order" and values.format=="simultaneous":return "No turns in simultaneous mode."
	if key=="hostile" and values.environment=="clear":return "Choose lightning, meteors or random to enable."
	if key=="talkChance" and values.taunts=="off":return "Enable chatter to adjust the chance."
	return ""

func refresh():
	for key in fields:
		var field=fields[key]
		var value=values[key]
		var note=why_disabled(key)
		field.control.visible=note.is_empty()
		field.unavailable.visible=not note.is_empty()
		field.label.add_theme_color_override("font_color",Color(INK if note.is_empty() else MUTED))
		var input=field.input
		if key in STEPS:
			if not input.has_focus():input.text=number_label(key,value)
		elif key in CHOICE_HELP or key=="turnTime":
			input.get_node("Value").text=choice_label(value)
		else:
			var state=input.get_node("State")
			state.text="On" if value=="on" else "Off"
			state.add_theme_color_override("font_color",Color(GOLD if value=="on" else MUTED))
			input.queue_redraw()
		if not note.is_empty():field.hint.text=note
		elif key=="turnTime":field.hint.text="Time each player has to fire." if value else "Play without a time limit."
		elif key in CHOICE_HELP:field.hint.text=CHOICE_HELP[key].get(value,"")
		else:field.hint.text=HELP[key]

func choice_label(value):
	if value is int or value is float:return "%d seconds"%value if value else "Off"
	if value=="round-robin":return "Round robin"
	if value=="winners-first":return "Winners first"
	if value=="losers-first":return "Losers first"
	if value=="none":return "Off"
	if value=="computers":return "Bots only"
	if value=="all":return "Everyone"
	return value.capitalize()

func choose(key,b):
	var options=TIMER if key=="turnTime" else game.db.RULES[key].choices
	open_choices(b,options,values[key],choice_label,func(value):apply_changes({key:value}))

func toggle(key):
	apply_changes({key:"off" if values[key]=="on" else "on"})

func number_label(key,value):
	var digits=str(int(value))
	if key=="startingCash":
		for i in range(digits.length()-3,0,-3):digits=digits.insert(i,",")
		return "$"+digits
	return digits+"%" if key in PERCENT else digits

func commit_number(key,input):
	var digits=input.text.strip_edges().trim_prefix("$").trim_suffix("%").replace(",","")
	if digits.is_valid_int():set_number(key,int(digits))
	input.text=number_label(key,values[key])

func adjust(delta,key):
	set_number(key,int(values[key])+delta*STEPS[key])

func set_number(key,value):
	var spec=game.db.RULES[key]
	apply_changes({key:clampi(value,int(spec.min),int(spec.max))})

func apply_changes(changes):
	var patch={}
	for key in changes:
		var value=changes[key]
		if values[key]==value:continue
		values[key]=value
		if key=="music":
			game.music_enabled=value=="on"
			game.update_music()
			game.write_save(game.MUSIC_SAVE,game.music_enabled)
		else:patch[key]=value
	if not patch.is_empty():
		if hosting:game.send({t="settings",settings=patch})
		else:game.rules.merge(patch,true)
	refresh()

func confirm_reset():
	var p=popup(reset,408,250,464,220)
	title_art(p,7,26,21)
	text(p,"Restore the defaults in this section?",26,72,420,34,18)
	text(p,"Your other settings will stay the same.",26,103,420,26,16,MUTED)
	var cancel_button=action(p,"Cancel",26,151,199,46,close_popup,"29293d",EDGE)
	text(cancel_button,"Cancel",0,0,199,46,18,INK,true)
	var confirm=action(p,"Reset",239,151,199,46,reset_section,GOLD,GOLD)
	confirm.add_theme_stylebox_override("hover",style("ffdb86",INK))
	confirm.add_theme_stylebox_override("pressed",style("ff9523",INK))
	confirm.add_theme_stylebox_override("focus",style(CLEAR,INK))
	text(confirm,"Reset",0,0,199,46,18,"151324",true)
	focus_choices(p,0,2,true)

func reset_section():
	close_popup()
	var changes={}
	for key in fields:changes[key]=defaults[key]
	apply_changes(changes)

func leave():
	game.leave_settings()
