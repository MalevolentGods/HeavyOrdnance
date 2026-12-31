extends RefCounted
const Link=preload("res://mg_link.gd")
const Room=preload("res://mg_room.gd")
var link=Link.new()
var authority
var player_name=""
var ticket=""
var invite=""
var seq=0
var match_id=0
var waiting={}
var rejected={}
var commands=[]
var closing=0
var closed=false
signal message(data)
signal ended(reason)
signal status(text)

func _init():
	link.invited.connect(_invited)
	link.connected.connect(_connected)
	link.lost.connect(_lost)
	link.received.connect(_received)
	link.status.connect(_status)
	link.failed.connect(finish)

func host(grant,commander):
	player_name=commander
	authority=Room.new()
	authority.outbound.connect(_outbound)
	link.host(grant)

func join(code,commander,token):
	player_name=commander
	invite=Link.clean_code(code)
	ticket=token
	link.join(code)

func _invited(code):
	invite=code
	authority.create(code,player_name)

func _status(text):
	status.emit(text)

func _connected(id):
	waiting[id]=Time.get_ticks_msec()+10000
	if not authority:
		link.send(id,{t="hello",protocol=Link.PROTOCOL,name=player_name,token=ticket})

func _lost(id):
	waiting.erase(id)
	rejected.erase(id)
	if closing:return
	if authority:authority.leave(id)
	elif not closed:finish("Lost contact with the host. Rejoin if the room is still open.")

func _received(id,data):
	if closing or rejected.has(id):return
	if authority:
		if not authority.peers.has(id) and not waiting.has(id):return
		waiting.erase(id)
		authority.command(id,data)
		if not authority.peers.has(id):rejected[id]=Time.get_ticks_msec()+500
	else:
		if data.t=="reject" or data.t=="closed":
			finish(str(data.get("msg","Session ended.")).left(160))
			return
		if data.t=="welcome" and not waiting.has(id):return
		if waiting.has(id):
			if data.t!="welcome" or data.get("protocol")!=Link.PROTOCOL or not data.get("token") is String or not data.get("id") is float:
				finish("Incompatible multiplayer versions. Update the older game.")
				return
			waiting.erase(id)
		_deliver(data)

func _outbound(id,data):
	if id==Room.HOST:_deliver(data.duplicate(true))
	else:link.send(id,data)

func _deliver(data):
	if data.t=="welcome":ticket=data.token
	if data.t=="gameStart":match_id=data.matchId
	message.emit(data)

func send(data):
	if closing or closed:return
	seq+=1
	data.seq=seq
	data.matchId=match_id
	if authority:commands.append(data)
	else:link.send("host",data)

func poll():
	if closed:return
	link.poll()
	if closed:return
	var now=Time.get_ticks_msec()
	for id in rejected.keys():
		if now>=rejected[id]:link.drop(id)
	for id in waiting.keys():
		if now>=waiting[id]:link.drop(id)
	if closing and now>=closing:
		finish("Session ended." if authority else "You left the room.")
		return
	if authority and not closing:
		for m in commands:authority.command(Room.HOST,m)
		commands.clear()

func leave():
	if closing:return
	if authority:authority.broadcast({t="closed",msg="The host ended the session."})
	else:send({t="leaveRoom"})
	closing=Time.get_ticks_msec()+350

func finish(reason):
	if closed:return
	close()
	ended.emit(reason)

func close():
	closed=true
	link.close()
	if authority:
		authority.free()
		authority=null
