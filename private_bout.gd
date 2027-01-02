extends RefCounted

# One ENet peer per exhibition. No scene RPCs or remote object deserialization.
const Frames=preload("res://bout_frames.gd")
const PORT=27420
const VERSION=2
enum { HELLO, LOAD, READY, HELD, PRESS, FRAME, SOUND }
const KEYS=[KEY_A,KEY_D,KEY_W,KEY_S,KEY_T,KEY_G,KEY_J,KEY_K,KEY_Q,KEY_E,KEY_R,KEY_F]
var peer=ENetMultiplayerPeer.new()
var host=false
var remote=0
var error=""
var loading=false
var ready=false
var waiting=0.
var held=0
var stale=0.
var frames=Frames.new()
var sequence=0
var ack=0
var action_budget=8.
var intermission=0.
var last_banner="LOADING OPPONENT"
var snapshot_tick=0

static func valid_ip(ip:String):
	var parts=ip.split(".")
	return parts.size()==4 and ip.is_valid_ip_address() and parts[0]=="100" and int(parts[1])>=64 and int(parts[1])<=127

static func local_ip():
	for iface in IP.get_local_interfaces():
		if not str(iface.friendly).to_lower().begins_with("tailscale") and not str(iface.name).to_lower().begins_with("tailscale"): continue
		for addr in iface.addresses:
			if valid_ip(addr): return addr
	return ""

func open(server:bool,ip:String):
	host=server
	var local=local_ip()
	if not valid_ip(ip):
		error="Use the host’s Tailscale IPv4 address (100.x.x.x)."
		return
	peer.peer_connected.connect(connected)
	peer.peer_disconnected.connect(disconnected)
	if local=="" or (host and ip!=local):
		error="Connect Tailscale on this computer and try again."
		return
	peer.set_bind_ip(local)
	var result
	if host:
		result=peer.create_server(PORT,1)
	else:
		result=peer.create_client(ip,PORT)
	if result!=OK: error="Could not open UDP %d. Check Tailscale and try again." % PORT

func connected(id):
	remote=id
	waiting=0.
	if not host: send(HELLO,PackedByteArray([VERSION]))

func disconnected(_id):
	error="Opponent disconnected."

func close():
	if remote and error=="" and peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		peer.disconnect_peer(remote)
		peer.host.flush()
	peer.close()

func send(kind,data=PackedByteArray(),reliable=true):
	if remote==0 or error!="": return
	peer.set_target_peer(remote)
	peer.transfer_channel=1 if kind==SOUND else 0
	peer.transfer_mode=MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	var packet=PackedByteArray([kind])
	packet.append_array(data)
	peer.put_packet(packet)

func poll(dt,a=null):
	if error!="": return
	peer.poll()
	if peer.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED:
		error="Connection lost. Check Tailscale and try again."
		return
	if remote or not host:
		waiting+=dt
		if waiting>(10. if ready else 30.):
			error="Connection timed out. Check the IP and UDP %d." % PORT
			return
	stale+=dt
	if stale>.25: held=0
	action_budget=minf(8.,action_budget+dt*24.)
	for i in mini(128,peer.get_available_packet_count()):
		var sender=peer.get_packet_peer()
		var p=peer.get_packet()
		if sender!=remote or p.is_empty() or p.size()>1400: continue
		waiting=0.
		if not loading:
			if p.size()!=2 or p[1]!=VERSION:
				error="Use the same Scrapbook build on both computers."
				return
			if host and p[0]==HELLO:
				send(LOAD,PackedByteArray([VERSION]))
				loading=true
			elif not host and p[0]==LOAD:
				loading=true
			continue
		if not a or error!="": continue
		if host:
			if p[0]==READY and not ready:
				ready=true
				a.begin_round()
			elif ready and p[0]==HELD and p.size()==6:
				var n=p.decode_u32(1)
				if n>ack and n-ack<=600:
					ack=n
					held=p[5]&63
					stale=0.
			elif ready and p[0]==PRESS:
				receive_press(a,p)
		elif p[0]==FRAME:
			if frames.accept(a,p.slice(1)):
				ready=true
		elif p[0]==SOUND and p.size()>1 and p.size()<32:
			a.audio.cue(p.slice(1).get_string_from_ascii())

# Reliable button edges can outlive the exchange they came from. Never
# reinterpret a late punch as a transition, or apply it to a new round.
func receive_press(a,p):
	if p.size()!=10 or action_budget<1. or p[1]>=KEYS.size(): return
	if p[2]!=a.round_no or p[3]!=a.ground.state: return
	var age=snapshot_tick-p.decode_u32(6)
	if age<0 or age>18: return
	if a.ground.sub!=0 and p[5]!=a.ground.lock_round: return
	action_budget-=1.
	action(a,-1,KEYS[p[1]],p[4],minf(age/60.,.10))

static func controls():
	var bits=0
	for i in 4:
		if Input.is_physical_key_pressed(KEYS[i]): bits|=1<<i
	if Input.is_key_pressed(KEY_SHIFT): bits|=16
	if Input.is_key_pressed(KEY_SPACE): bits|=32
	return bits

static func motion(bits,angle):
	return Vector3(((bits>>1)&1)-(bits&1),0,((bits>>3)&1)-((bits>>2)&1)).normalized().rotated(Vector3.UP,angle)

func input_event(a,e):
	if e is InputEventKey:
		press(a,e.physical_keycode if e.physical_keycode else e.keycode,controls())
	elif e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		press(a,KEY_J if e.button_index==MOUSE_BUTTON_LEFT else KEY_K,controls())

func press(a,key,bits):
	if not ready or a.banner!="" or key not in KEYS: return
	if host: action(a,1,key,bits)
	else:
		var packet=PackedByteArray([KEYS.find(key),a.round_no,a.ground.state,bits,a.ground.lock_round])
		packet.resize(9)
		packet.encode_u32(5,frames.tick)
		send(PRESS,packet)

func action(a,side,key,bits,delay=0.):
	if a.banner!="" or a.ended: return
	if a.ground.handle(a,key,side,delay): return
	var id=[KEY_J,KEY_K,KEY_Q,KEY_E,KEY_R,KEY_F].find(key)
	if id==5 and bits&16: id=6
	a.ground.fighter(a,side).request(id,bool(bits&32))

func tick(a,dt,bits):
	poll(dt,a)
	if error!="":
		if not a.ended:
			a.banner="DISCONNECTED\nENTER / MENU"
			a.ended=true
		a.frame(dt)
		return false
	if not ready: return false
	if not host:
		sequence+=1
		var data=PackedByteArray()
		data.resize(5)
		data.encode_u32(0,sequence)
		data[4]=bits
		send(HELD,data,false)
		frames.render(a,dt,sequence,motion(bits,a.angle))
		return false
	if a.banner!="" and not a.ended:
		intermission+=dt
		if intermission>=3.:
			intermission=0.
			a.begin_round()
	return true

func publish(a):
	snapshot_tick+=1
	var changed=last_banner!=a.banner
	if snapshot_tick%2==0 or changed:
		send(FRAME,frames.capture(a,snapshot_tick,ack),changed)
	last_banner=a.banner
