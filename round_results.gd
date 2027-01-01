extends "res://arcade_menu.gd"

const SHEET=preload("res://scenery/results_actions.png")
const GREEN="88e3bc"
const COLUMNS=["SCORE","KILLS","WINS","CASH","WORTH"]
const ENDS=[490,584,674,824,984]

var content
var greedy
var primary
var help_button
var bold

func build(owner_game,final):
	configure(owner_game)
	greedy=game.rules.scoring=="greedy"
	bold=face.duplicate()
	bold.variation_embolden=1.1
	sprite(self,Rect2(0,0,1280,720),0,0,"ffffff",SHEET)
	content=game.put(self,Control.new(),100,52,1080,616)
	header(final)
	standings(final)
	footer(final)

func strong(parent,s,x,y,w,h,px,color=INK,center=false):
	var l=text(parent,"",x,y,w,h,px,color,center)
	l.add_theme_font_override("font",bold)
	fit(l,s,px)
	return l

func header(final):
	sprite(content,Rect2(420 if final else 0,720,440 if final else 400,64),30,16,"ffffff",SHEET)
	sprite(content,Rect2(0,788,36,28),549,35,"ffffff",SHEET)
	var survivors=game.live()
	var result="Round drawn"
	if survivors.size():
		result=", ".join(survivors.map(func(t):return t.name))+" survived"
		if survivors.size()>1 and bold.get_string_size(result,HORIZONTAL_ALIGNMENT_LEFT,-1,36).x>500:
			result="%d commanders survived"%survivors.size()
	strong(content,result,590,20,250,54,21)
	line(content,850,24,1,47)
	var total=int(game.rules.rounds)
	strong(content,"ROUND %d OF %d"%[game.number,total],887,14,157,42,19,"fff4dc",true)
	if total<=16:
		var step=160.0/total
		for i in total:meter(content,887+i*step,59,step-4,6,GOLD if i<game.number else "484359")
	else:
		meter(content,887,59,156,6,"484359")
		meter(content,887,59,156.0*game.number/total,6,GOLD)

func standings(final):
	var ranked=game.ranks()
	var teams={}
	if game.rules.teams!="none":
		for t in ranked:teams[t.team]=0
	var dense=ranked.size()>6 or teams.size()>5
	var top=102 if dense else 115
	sprite(content,Rect2(870,720+44*int(final),390,44),32,top-3,"ffffff",SHEET)
	help_button=action(content,"Ranking help",814,top-4,238,44,show_rules)
	right(help_button,"Ranked by "+("worth" if greedy else "score"),0,0,198,44,18,GOLD)
	sprite(help_button,Rect2(42,788,30,28),206,11,"ffffff",SHEET)

	var y=145 if dense else 165
	var bottom=480 if teams.is_empty() else (447 if teams.size()<=5 else 410)
	var height=min(68,int((bottom-y-43)/max(1,ranked.size())))
	var table=panel(content,36,y,1008,height*ranked.size()+43,"10101ef0","373449",10)
	strong(table,"RANK",8,0,70,39,15,MUTED,true)
	strong(table,"COMMANDER",98,0,220,39,15,MUTED)
	var active=4 if greedy else 0
	for j in COLUMNS.size():
		strong(table,COLUMNS[j],ENDS[j]-85,0,85,39,15,GOLD if j==active else MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var previous=[]
	var rank=0
	for i in ranked.size():
		var t=ranked[i]
		var value=game.worth(t)
		var key=[value if greedy else 0,t.score,t.kills]
		if key!=previous:rank=i+1
		previous=key
		if teams.size():teams[t.team]+=(value if greedy else t.score)
		add_row(table,i,height,t,rank,value,active)

	if teams.size():team_totals(teams)

func add_row(table,i,h,t,rank,value,active):
	var row=game.put(table,Control.new(),0,39+i*h,1008,h)
	var compact=h<44
	var px=16 if compact else 21
	if rank==1:
		sprite(row,Rect2(2,1152,992,70),8,0,"ffffff",SHEET).size.y=h-2
		meter(row,8,3,4,h-8,GOLD)
	elif i%2==0:panel(row,8,0,992,h-2,"201e32",CLEAR)
	strong(row,str(rank),8,0,70,h,px,GOLD if rank==1 else MUTED,true).name="Rank"
	var x=127 if compact else 183
	if compact:meter(row,98,(h-14)/2,14,14,t.color)
	else:unit(row,t,94,h/2-20)
	if game.rules.teams!="none":
		text(row,char(65+int(t.team))+"  ·",x,0,33,h,16,MUTED)
		x+=33
	strong(row,t.name,x,0,400-x,h,px).name="Commander"
	var values=[str(int(t.score)),str(int(t.kills)),str(int(t.wins)),game.dollars(t.money),game.dollars(value)]
	for j in values.size():
		var width=132 if j>=3 else 80
		var tint=GOLD if j==active else (GREEN if j==3 else INK)
		var label=right(row,"",ENDS[j]-width,0,width,h,px,tint)
		if j==active:label.add_theme_font_override("font",bold)
		fit(label,values[j],px)

func team_totals(teams):
	var ids=teams.keys()
	ids.sort()
	var y=416 if ids.size()>5 else 456
	sprite(content,Rect2(1060,940 if greedy else 895,200,40),31,y-1,"ffffff",SHEET)
	var step=min(236,int(834.0/min(5,ids.size())))
	var compact=ids.size()>=5
	for i in ids.size():
		var id=ids[i]
		var cell=panel(content,220+i%5*step,y+int(i/5)*40,step-10,36,"29263b","49465c")
		text(cell,("" if compact else "Team ")+char(65+int(id)),10,0,64,36,16)
		var amount=game.dollars(teams[id]) if greedy else str(int(teams[id]))
		var x=31 if compact else 72
		strong(cell,amount,x,0,step-x-20,36,17,GOLD).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

func show_rules():
	var p=popup(help_button,385,231,510,258)
	sprite(p,Rect2(42,788,30,28),25,28,"ffffff",SHEET)
	sprite(p,Rect2(340 if greedy else 0,1096,328,48),71,18,"ffffff",SHEET)
	var b=action(p,"Close",442,14,47,48,close_popup)
	icon(b,"close",17,18)
	line(p,28,75,454)
	var lines=["Higher scores rank first. If scores match,","the commander with more kills ranks higher."]
	if greedy:lines=["Worth includes cash and resale value.","Higher worth ranks first. Ties are decided","by score, then kills."]
	lines.append("Exact ties share a rank.")
	for i in lines.size():fit(text(p,"",30,90+i*34,450,34),lines[i],18)
	focus_choices(p,0,1)

func footer(final):
	if not final:
		var msg="Next up   ·   Round %d"%(game.number+1)
		if game.online:msg="Waiting for the "+game.era.merchant+"…"
		elif game.humans.is_empty():
			msg="Next round starts automatically"
			get_tree().create_timer(4).timeout.connect(advance_bots)
		sprite(content,Rect2(84,788,32,28),34,546,"ffffff",SHEET)
		text(content,msg,74,526,590,66,19,MUTED)
		if game.online or game.humans.is_empty():return
	elif not game.online:
		var again=action(content,"Play again",36,526,270,66,func():game.begin(game.players),"303456","757da7")
		sprite(again,Rect2(1060,824,216,52),27,7,"ffffff",SHEET)
	var caption=game.era.merchant
	var fn=game.shop
	var index=1 if game.era.unit=="siege" else 0
	if final:
		caption="Return to lobby" if game.mg else "Main menu"
		fn=game.return_lobby if game.mg else game.menu
		index=3 if game.mg else 2
	primary=action(content,caption,696,526,348,66,fn)
	primary.draw.connect(draw_primary.bind(primary,SHEET,816+70*index))

func advance_bots():
	if is_inside_tree() and game.screen=="score":game.shop()

func shortcut(k):
	if overlay and k==KEY_ESCAPE:
		close_popup()
		return true
	if not overlay and primary and k in [KEY_ENTER,KEY_KP_ENTER] and not get_viewport().gui_get_focus_owner():
		primary.pressed.emit()
		return true
	return false
