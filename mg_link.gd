extends RefCounted
# The service only relays WebRTC signaling. An ordered data channel carries
# bounded, compressed Heavy Ordnance messages between the host and each guest.
const ORIGIN="wss://mg.distributed-authoring-nexus.com"
const GAME="heavy-ordnance"
const PROTOCOL=2
const CHUNK=8192
const LIMIT=1048576
const TIMEOUT=25000
signal invited(code)
signal connected(id)
signal received(id,msg)
signal lost(id)
signal failed(reason)
signal status(text)
var origin=ORIGIN
var relay_only=false
var socket
var links={}
var hosting=false
var grant=""
var seed_hex=""
var code=""
var sent=false
var retry=0
var expires=0
var bytes_sent=0
var max_queue=0

static func clean_code(value):
	var raw=value.strip_edges().to_upper().trim_prefix("MG-").replace("-","")
	return raw if raw.length()==20 and raw.is_valid_hex_number(false) and not raw.begins_with("+") else ""

func host(token):
	hosting=true
	grant=token
	seed_hex=Crypto.new().generate_random_bytes(16).hex_encode()
	open()

func join(invite):
	code=clean_code(invite)
	if not code:
		failed.emit("Paste the complete MG invite code.")
		return
	open()

func open():
	retry=0
	sent=false
	expires=Time.get_ticks_msec()+TIMEOUT
	socket=WebSocketPeer.new()
	if socket.connect_to_url(origin+"/v1")!=OK:
		signal_lost(0)

func write(data):
	if socket and socket.get_ready_state()==WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify(data))

func signal_lost(reason):
	socket=null
	expires=0
	if hosting and code:
		status.emit("Invites offline. Relaunch to host." if reason==4003 else "Invites offline. Reconnecting…")
		if reason!=4003:retry=Time.get_ticks_msec()+3000
	elif not links.has("host") or not links.host.ready:
		match reason:
			4003:failed.emit("Close any other hosted room or sign in again from MG Launcher.")
			4004:failed.emit("Check the invite. The room may be full or closed.")
			4008:failed.emit("Too many attempts. Try again in a minute.")
			_:failed.emit("MG Connect is unavailable. Try again later.")

func drop(id):
	var link=links.get(id)
	if link==null:return
	links.erase(id)
	link.channel.close()
	link.pc.close()
	if hosting:write({peer=id,end=true})
	lost.emit(id)

func close():
	retry=0
	if socket:socket.close()
	socket=null
	for link in links.values():
		link.channel.close()
		link.pc.close()
	links.clear()
	grant=""

func description(kind,sdp,id):
	if links.has(id) and links[id].pc.set_local_description(kind,sdp)==OK:
		write({peer=id,sdp={type=kind,sdp=sdp}})

func candidate(mid,index,value,id):
	if relay_only and not value.contains(" typ relay"):return
	write({peer=id,candidate={sdpMid=mid,sdpMLineIndex=index,candidate=value}})

func setup(id,ice):
	if links.size()>=7 or links.has(id):
		write({peer=id,end=true})
		return
	var pc=WebRTCPeerConnection.new()
	if pc.initialize({"iceServers":ice})!=OK:
		failed.emit("WebRTC unavailable. Reinstall a compatible build.")
		return
	var channel=pc.create_data_channel("mg1",{negotiated=true,id=0,ordered=true})
	if not channel:
		pc.close()
		failed.emit("Could not open the MG Connect data channel.")
		return
	links[id]={pc=pc,channel=channel,ready=false,until=Time.get_ticks_msec()+TIMEOUT,buffer=PackedByteArray(),start=Time.get_ticks_msec(),packets=0}
	pc.session_description_created.connect(description.bind(id))
	pc.ice_candidate_created.connect(candidate.bind(id))
	if hosting and pc.create_offer()!=OK:drop(id)

func handle(m):
	if hosting and m.has("code"):
		expires=0
		var raw=m.code
		var first=code.is_empty()
		code="MG-"+raw.left(4)+"-"+raw.substr(4,4)+"-"+raw.substr(8,4)+"-"+raw.substr(12,4)+"-"+raw.right(4)
		if first:invited.emit(code)
		status.emit("Invites online")
		return
	var id=m.get("peer","") if hosting else "host"
	if m.has("ice"):
		expires=0
		setup(id,m.ice)
	elif m.has("left"):
		if links.has(m.left) and not links[m.left].ready:drop(m.left)
	elif links.has(id):
		var pc=links[id].pc
		if m.has("sdp"):
			if pc.set_remote_description(m.sdp.type,m.sdp.sdp)!=OK:drop(id)
		elif m.get("candidate") is Dictionary:
			var c=m.candidate
			if c.get("candidate") is String and c.get("sdpMid") is String and c.get("sdpMLineIndex") is float:
				pc.add_ice_candidate(c.sdpMid,int(c.sdpMLineIndex),c.candidate)

func send(id,msg):
	if not links.has(id) or not links[id].ready:return
	var channel=links[id].channel
	if channel.get_ready_state()!=WebRTCDataChannel.STATE_OPEN:return
	var data=JSON.stringify(msg).to_utf8_buffer()
	var queued=channel.get_buffered_amount()
	max_queue=max(max_queue,queued)
	if data.size()>LIMIT or queued>LIMIT:
		drop(id)
		return
	data=data.compress(FileAccess.COMPRESSION_DEFLATE)
	for offset in range(0,data.size(),CHUNK):
		var packet=PackedByteArray([int(offset+CHUNK>=data.size())])
		packet.append_array(data.slice(offset,offset+CHUNK))
		if channel.put_packet(packet)!=OK:
			drop(id)
			return
		bytes_sent+=packet.size()

func drain(id,link):
	for i in min(128,link.channel.get_available_packet_count()):
		var now=Time.get_ticks_msec()
		if now-link.start>=1000:
			link.start=now
			link.packets=0
		link.packets+=1
		if hosting and link.packets>120:
			drop(id)
			return
		var packet=link.channel.get_packet()
		var limit=16384 if hosting else LIMIT
		if packet.size()<2 or packet.size()>CHUNK+1 or packet[0]>1 or link.buffer.size()+packet.size()-1>limit:
			drop(id)
			return
		link.buffer.append_array(packet.slice(1))
		if packet[0]==1:
			var raw=link.buffer.decompress_dynamic(limit,FileAccess.COMPRESSION_DEFLATE)
			link.buffer.clear()
			var msg=JSON.parse_string(raw.get_string_from_utf8())
			if not msg is Dictionary or not msg.get("t") is String:
				drop(id)
				return
			received.emit(id,msg)
			if not links.has(id):return

func poll():
	var now=Time.get_ticks_msec()
	if retry and now>=retry:open()
	if socket:
		socket.poll()
		if socket.get_ready_state()==WebSocketPeer.STATE_OPEN:
			if not sent:
				sent=true
				write({op="host",game=GAME,seed=seed_hex,token=grant} if hosting else {op="join",game=GAME,code=code})
			while socket and socket.get_available_packet_count():
				var m=JSON.parse_string(socket.get_packet().get_string_from_utf8())
				if m is Dictionary:handle(m)
		if socket and (socket.get_ready_state()==WebSocketPeer.STATE_CLOSED or (expires and now>=expires)):
			signal_lost(socket.get_close_code())
	for id in links.keys():
		if not links.has(id):continue
		var link=links[id]
		link.pc.poll()
		link.channel.poll()
		var state=link.pc.get_connection_state()
		var channel_state=link.channel.get_ready_state()
		if state in [WebRTCPeerConnection.STATE_FAILED,WebRTCPeerConnection.STATE_CLOSED] or channel_state>=WebRTCDataChannel.STATE_CLOSING:
			drop(id)
		elif link.ready and state==WebRTCPeerConnection.STATE_DISCONNECTED:
			if not link.until:link.until=now+7000
			elif now>=link.until:drop(id)
		elif channel_state==WebRTCDataChannel.STATE_OPEN:
			link.until=0
			if not link.ready:
				link.ready=true
				connected.emit(id)
			if links.has(id):drain(id,link)
		elif now>=link.until:drop(id)
