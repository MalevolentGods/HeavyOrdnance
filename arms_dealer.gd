extends "res://arcade_menu.gd"

const MODERN=preload("res://scenery/dealer_modern.png")
const FANTASY=preload("res://scenery/dealer_fantasy.png")
const SHEET=preload("res://scenery/dealer_actions.png")
const GREEN="88e3bc"
const DARK="151324"
const HEADINGS=["Equipment","Spells & gear","Filter equipment","Filter by school","Auto Defense","Ward Ritual","End session","Leave match"]

# Each 1.5× FigCraft atlas has six columns of previews, titles and thumbnails.
# Keep its order independent of the catalog and the current match filters.
const EQUIPMENT=[
	"missile","babynuke","nuke","leapfrog","funky","mirv",
	"deathhead","napalm","hotnapalm","tracer","smoke","babyroller",
	"roller","heavyroller","riotcharge","riotblast","riotbomb","heavyriot",
	"babydigger","digger","heavydigger","babysandhog","sandhog","heavyhog",
	"dirtclod","dirt","ton","liquiddirt","dirtcharge","disrupter",
	"plasma","laser","heat","ballistic","horizontal","vertical",
	"lazy","parachute","battery","mag","shield","force",
	"heavy","supermag","autodefense","fuel","trigger",
]
const SPELLS=[
	"fork","wall","mirror","frost","ember","breath",
	"phoenix","meteor","lance","hail","glacier","spark",
	"chain","storm","ray","rock","worm","rift",
	"quake","gale","squall","updraft","tempest","leech",
	"bones","plague","reap","echo","prism","void",
	"mend","unravel","heat","ballistic","horizontal","vertical",
	"lazy","parachute","battery","mag","shield","force",
	"heavy","supermag","autodefense","fuel","trigger",
]

var player
var fantasy=false
var atlas
var groups={}
var rows={}
var selected=""
var filter_button
var inventory
var balance
var score
var detail
var preview
var title_image
var category
var description
var pack
var owned
var buy
var sell
var prepare
var feedback
var exit_button
var ready_button
var defense_panel
var previous_stock={}
var bold
var spaced

func build(owner_game,customer):
	configure(owner_game)
	player=customer
	bold=face.duplicate()
	bold.variation_embolden=1.12
	spaced=bold.duplicate()
	spaced.spacing_glyph=2
	fantasy=game.era.unit=="siege"
	atlas=item_atlas(fantasy)
	build_header()
	build_catalog()
	build_details()
	build_footer()
	apply_filter(groups.keys()[0])

func _draw():
	draw_texture_rect(FANTASY if fantasy else MODERN,Rect2(Vector2.ZERO,size),false)

func heading(parent,caption,x,y):
	var i=HEADINGS.find(caption)
	sprite(parent,Rect2(260*(i%4),48*int(i/4),260,48),x-4,y-2,"ffffff",SHEET)

func right(parent,caption,x,y,w,h,px,color):
	var l=text(parent,caption,x,y,w,h,px,color)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	return l

func fit(l,caption,px):
	l.text=caption
	var font=l.get_theme_font("font")
	while px>12 and font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px*2).x>l.size.x:px-=1
	l.add_theme_font_size_override("font_size",px*2)
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func build_header():
	var x=630 if fantasy else 535
	panel(self,x,34,1040-x,77,"151325ed","635467",9)
	if not fantasy:
		var idx=game.db.TEAM_COLORS.find_custom(func(c):return c.hex==player.color)
		if idx>=0:sprite(self,Rect2(80*idx,0,80,48),549,48)
		else:panel(self,565,56,42,30,player.color,CLEAR)
	fit(text(self,"",649,38,217,36),player.name,21)
	score=text(self,"",649,68,217,34,16,MUTED)
	line(self,878,47,1,50)
	var caption=text(self,"BALANCE",899,41,134,28,14,MUTED)
	caption.add_theme_font_override("font",spaced)
	balance=text(self,"",898,59,134,45,28,GREEN)
	balance.add_theme_font_override("font",bold)

static func item_atlas(magic):
	return load("res://scenery/dealer_fantasy_items.png" if magic else "res://scenery/dealer_modern_items.png")

func item_texture(id,region):
	return stock_texture(atlas,fantasy,id,region)

static func stock_texture(sheet,magic,id,region):
	var idx=(SPELLS if magic else EQUIPMENT).find(id)
	if idx<0:return null
	var tex=AtlasTexture.new()
	tex.atlas=sheet
	tex.region=Rect2((Vector2(352*(idx%6),208*int(idx/6))+region.position)*1.5,region.size*1.5)
	return tex

func image(parent,x,y,w,h):
	var n=game.put(parent,TextureRect.new(),x,y,w,h)
	n.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	n.mouse_filter=MOUSE_FILTER_IGNORE
	return n

func build_catalog():
	var p=panel(self,58,143,654,448,"181827fa","494157",12)
	heading(p,"Spells & gear" if fantasy else "Equipment",25,16)
	line(p,24,65,606)
	filter_button=selector(p,"Filter",374,11,256,53)
	filter_button.pressed.connect(choose_filter)
	icon(filter_button,"sliders",15,10,GOLD)
	text(p,"ITEM",110,69,190,39,14,MUTED).add_theme_font_override("font",spaced)
	text(p,"PACK",309,69,66,39,14,MUTED,true).add_theme_font_override("font",spaced)
	text(p,"PAID" if fantasy else "OWNED",386,69,82,39,14,MUTED,true).add_theme_font_override("font",spaced)
	right(p,"PRICE",472,69,112,39,14,MUTED).add_theme_font_override("font",spaced)
	inventory=game.put(p,ScrollContainer.new(),24,105,620,330)
	inventory.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	inventory.follow_focus=true
	var bar=inventory.get_v_scroll_bar()
	bar.custom_minimum_size.x=7
	bar.add_theme_stylebox_override("scroll",style("343345"))
	for state in ["grabber","grabber_highlight","grabber_pressed"]:
		bar.add_theme_stylebox_override(state,style("878095" if state=="grabber" else GOLD))
	var list=VBoxContainer.new()
	list.add_theme_constant_override("separation",0)
	inventory.add_child(list)
	var all_items="All schools" if fantasy else "All equipment"
	groups[all_items]=[]
	for id in game.catalog:
		if not game.available(id):continue
		var item=game.catalog[id]
		var group=item.get("school",item.family)
		if not groups.has(group):groups[group]=[]
		groups[group].append(id)
		groups[all_items].append(id)
		var b=action(list,id,0,0,606,55,select_item.bind(id))
		b.custom_minimum_size=Vector2(606,55)
		image(b,10,9,58,36).texture=item_texture(id,Rect2(288,162,58,36))
		fit(text(b,"",86,0,196,54),item.name,18)
		text(b,str(int(game.quantity(id))),285,0,66,54,17,MUTED,true)
		var count=text(b,"",362,0,82,54,18,INK,true)
		var cost=right(b,"",448,0,112,54,18,GOLD)
		line(b,12,54,580)
		var edge=game.put(b,ColorRect.new(),0,7,4,40)
		edge.mouse_filter=MOUSE_FILTER_IGNORE
		edge.color=Color(GOLD)
		rows[id]={button=b,count=count,cost=cost,edge=edge,arrow=icon(b,"next",575,17,GOLD)}

func apply_filter(group):
	filter_button.get_node("Value").text=group
	var ids=groups[group]
	for id in rows:rows[id].button.visible=ids.has(id)
	inventory.scroll_vertical=0
	select_item(ids[0] if ids.size() else "")

func select_item(id):
	selected=id
	for k in rows:
		var active=k==id
		var row=rows[k]
		row.edge.visible=active
		row.arrow.visible=active
		row.button.add_theme_stylebox_override("normal",style("392c30","a47a44") if active else style(CLEAR))
	notify("Paid stock excludes free casts." if fantasy else "",MUTED)
	if selected:
		var item=game.catalog[id]
		preview.texture=item_texture(id,Rect2(0,0,352,156))
		title_image.texture=item_texture(id,Rect2(0,158,282,50))
		if not title_image.texture:
			# New catalog entries remain usable before the artwork is updated.
			detail.get_node("Fallback").text=item.name
		detail.get_node("Fallback").visible=not title_image.texture
		category.text=item.get("school",item.family)
		description.text=item.desc+"."
		var prefix=""
		if fantasy:prefix="%s  ·  Lv %d  ·  "%["Spell" if game.guns.has(id) else "Gear",item.level]
		pack.text=prefix+("%d fuel" if id=="fuel" else "%d")%game.quantity(id)+" per pack"
	refresh()

func build_details():
	detail=panel(self,738,143,484,448,"181827fa","494157",12)
	sprite(detail,Rect2(2,172,436,160),24,24,"ffffff",SHEET)
	preview=image(detail,67,26,352,156)
	title_image=image(detail,20,199,282,50)
	text(detail,"",24,199,276,48,24).name="Fallback"
	category=right(detail,"",304,200,156,42,17,GOLD)
	description=text(detail,"",24,247,436,61,18,MUTED)
	description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	description.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	line(detail,24,312,436)
	pack=text(detail,"",24,317,300,48,17)
	owned=right(detail,"",327,317,57,48,18,GREEN)
	text(detail,"paid" if fantasy else "owned",393,317,71,48,17,MUTED)
	sell=action(detail,"Sell",24,372,180,52,order.bind(false),"2c2430","926939")
	buy=action(detail,"Buy",220,372,240,52,order.bind(true))
	buy.add_theme_stylebox_override("hover",style("ffe083",GOLD))
	buy.add_theme_stylebox_override("pressed",style("ff922b",GOLD))
	var normal=StyleBoxTexture.new()
	var tex=AtlasTexture.new()
	tex.atlas=SHEET
	tex.region=Rect2(932,480,480,104)
	normal.texture=tex
	buy.add_theme_stylebox_override("normal",normal)
	for b in [sell,buy]:
		b.add_theme_stylebox_override("disabled",style("212034",EDGE))
		text(b,"",0,0,b.size.x,52,19,INK,true).name="Caption"
	buy.get_node("Caption").add_theme_font_override("font",bold)
	if rows.is_empty():
		description.text="No equipment is available under these rules."
		sell.hide()
		buy.hide()

func build_footer():
	if game.online:
		exit_button=action(self,"Leave",58,621,138,62,leave)
		sprite(exit_button,Rect2(506,178,40,38),-4,14,"ffffff",SHEET)
		text(exit_button,"Leave",43,0,94,62,21)
	else:
		var save=action(self,"Save campaign",58,621,216,62,func():
			game.save_game()
			notify("Campaign saved"))
		sprite(save,Rect2(458,178,40,38),-4,13,"ffffff",SHEET)
		text(save,"Save campaign",41,0,175,62,21)
	var x=210 if game.online else 292
	prepare=action(self,"Prepare",x,621,220,62,show_defense)
	line(prepare,0,17,1,28)
	icon(prepare,"sliders",25,19,GOLD)
	text(prepare,game.gear.autodefense.name,65,0,155,62,20)
	feedback=right(self,"",517,621,333,62,16,GREEN)
	ready_button=action(self,"Ready for battle",874,621,348,66,game.finish_shopping)
	ready_button.draw.connect(draw_primary.bind(ready_button,SHEET,100))

func notify(message,color=GREEN):
	fit(feedback,message,17)
	feedback.add_theme_color_override("font_color",Color(color))

func order(purchase):
	if not selected or (buy if purchase else sell).disabled:return
	game.trade(player,selected,purchase)
	if not game.online:refresh()

# Only acknowledged inventory changes produce receipts. Updating in place
# also preserves scroll, keyboard focus and open dialogs on network updates.
func refresh():
	var round_text="Round %d of %d   ·   Score %s"%[game.number+1,game.rules.rounds,game.group_digits(player.score)]
	fit(score,round_text,16)
	fit(balance,game.dollars(player.money),28)
	prepare.visible=player.bag.get("autodefense",0)>0
	for id in rows:
		var qty=int(game.paid(player,id))
		var price=game.price(id)
		var delta=qty-previous_stock.get(id,qty)
		if delta:
			var total=abs(delta)/float(game.quantity(id))*(price if delta>0 else floor(price*.8))
			notify("%s %d × %s   ·   %s%s"%["Bought" if delta>0 else "Sold",abs(delta),game.catalog[id].name,"−" if delta>0 else "+",game.dollars(total)])
		previous_stock[id]=qty
		fit(rows[id].count,str(qty),18)
		fit(rows[id].cost,game.dollars(price),18)
	if not selected:return
	var amount=game.paid(player,selected)
	var cost=game.price(selected)
	fit(owned,str(int(amount)),18)
	var single=selected=="autodefense" and amount>0
	buy.disabled=single or player.money<cost
	sell.disabled=amount<game.quantity(selected)
	var buy_label="Buy   "+game.dollars(cost)
	if buy.disabled:buy_label="Already owned" if single else "Not enough cash"
	for b in [buy,sell]:
		var l=b.get_node("Caption")
		var caption="Sell" if sell.disabled else "Sell   "+game.dollars(floor(cost*.8))
		fit(l,buy_label if b==buy else caption,19)
		l.add_theme_color_override("font_color",Color("a09bb2" if b.disabled else (DARK if b==buy else GOLD)))
		b.mouse_default_cursor_shape=CURSOR_ARROW if b.disabled else CURSOR_POINTING_HAND
	if overlay and is_instance_valid(defense_panel) and defense_panel.get_parent()==overlay:refresh_defense()

func dialog(button,caption,w,h,symbol_x):
	var p=popup(button,(1280-w)/2,(720-h)/2,w,h)
	sprite(p,Rect2(symbol_x-6,178,40,38),24,23,"ffffff",SHEET)
	heading(p,caption,77,22)
	line(p,28,75,w-56)
	var dismiss=action(p,"Close",w-68,14,47,48,close_popup)
	icon(dismiss,"close",17,18)
	return p

func choose_filter():
	var h=116+64*ceili(groups.size()/2.0)
	var p=dialog(filter_button,"Filter by school" if fantasy else "Filter equipment",578,h,560)
	var current=filter_button.get_node("Value").text
	for i in groups.size():
		var group=groups.keys()[i]
		var b=action(p,group,28+268*(i%2),99+64*int(i/2),254,52,func():
			close_popup()
			apply_filter(group),"29293d",EDGE)
		text(b,group,17,0,174,52)
		right(b,str(groups[group].size()),189,0,47,52,16,GOLD)
	focus_choices(p,1+groups.keys().find(current),2,true)

func show_defense():
	if not prepare.visible:return
	var p=dialog(prepare,game.gear.autodefense.name,563,483,608)
	defense_panel=p
	text(p,"Starting shield",28,90,255,42)
	text(p,"",295,90,235,42,17,GOLD).name="Shield"
	var shields=[""]
	for id in game.gear:
		if game.gear[id].family=="Shields":shields.append(id)
	for i in shields.size():
		var id=shields[i]
		var b=action(p,id if id else "None",28+173*(i%3),138+58*int(i/3),162,46,configure_defense.bind("shield",id),"29293d",EDGE)
		b.add_theme_stylebox_override("disabled",style("181727",EDGE))
		text(b,game.gear[id].name if id else "None",0,0,162,46,17,GOLD,true).name="Caption"
	text(p,game.gear.parachute.name,28,269,300,46)
	var chute=action(p,"Parachute",339,269,196,46,func():
		configure_defense("parachute",not player.chute_on),"181727",EDGE)
	text(chute,"",30,0,115,46,18,GOLD).name="Value"
	icon(chute,"down",161,14,GOLD)
	text(p,"Fall damage threshold",28,330,304,46)
	panel(p,339,330,196,46,"29293d",EDGE)
	text(p,"",398,330,78,46,19,INK,true).name="Threshold"
	for delta in [-1,1]:
		var more=delta>0
		var b=action(p,"More" if more else "Less",482 if more else 339,330,53,46,func():
			configure_defense("threshold",clampi(int(player.threshold)+delta,0,100)))
		icon(b,"plus" if more else "minus",17 if more else 14,15 if more else 13,GOLD)
	var done=action(p,"Done",28,405,507,50,close_popup,GOLD,GOLD)
	done.add_theme_stylebox_override("hover",style("ffe083",GOLD))
	done.add_theme_stylebox_override("pressed",style("ff922b",GOLD))
	text(done,"Done",0,0,507,50,19,DARK,true).add_theme_font_override("font",bold)
	refresh_defense()
	focus_choices(p,1,3,true)

func configure_defense(id,value):
	game.equip(player,id,value)
	if not game.online:refresh_defense()

func refresh_defense():
	var p=defense_panel
	var active=player.auto_shield
	if not active or not player.bag.get(active,0):active=""
	p.get_node("Shield").text=game.gear[active].name if active else "None"
	for id in game.gear:
		if game.gear[id].family!="Shields":continue
		var b=p.get_node(id)
		b.disabled=not player.bag.get(id,0)
		b.get_node("Caption").add_theme_color_override("font_color",Color(DIM if b.disabled else GOLD))
	p.get_node("Parachute/Value").text="On" if player.chute_on else "Off"
	p.get_node("Threshold").text=str(int(player.threshold))

func leave():
	if not game.online:return
	var host=game.mg!=null and game.mg.authority!=null
	var caption="End session" if host else "Leave match"
	var p=dialog(exit_button,caption,480,239,512)
	text(p,"Everyone will be disconnected." if host else "You’ll disconnect from this match.",28,89,426,44,19)
	var back=action(p,"Cancel",28,160,180,52,close_popup,"ffbd4109","8f6936")
	text(back,"Cancel",0,0,180,52,19,GOLD,true)
	var accept_button=action(p,"Confirm",222,160,229,52,func():
		close_popup()
		game.leave_room(),"ff907b")
	text(accept_button,caption,0,0,229,52,19,DARK,true)
	focus_choices(p,1,1)

# Committing to a match is final. Keep the order visible behind the
# waiting prompt without letting Tab or the wheel reach the catalog.
func wait_for_players():
	if overlay:close_popup()
	for node in find_children("*","Control",true,false):node.focus_mode=FOCUS_NONE
	var shade=game.put(self,ColorRect.new(),0,0,1280,720)
	shade.color=Color("080817a8")
	shade.mouse_force_pass_scroll_events=false
	var p=panel(shade,401,240,478,241,"201f32","716985",10)
	sprite(p,Rect2(602,178,40,38),24,23,"ffffff",SHEET)
	sprite(p,Rect2(740,188,300,48),73,20,"ffffff",SHEET)
	line(p,28,75,422)
	text(p,"Waiting for the other commanders…",28,89,422,44,20)
	exit_button=action(p,"Leave",28,161,422,52,leave,"29293d",EDGE)
	text(exit_button,"Leave match",0,0,422,52,19,GOLD,true)
