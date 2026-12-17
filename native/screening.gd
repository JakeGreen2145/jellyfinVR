extends Node3D

# LAN transport for a private screening or an optional presence channel
# alongside SyncPlay. The invitation pins the host certificate before the
# client sends any data. No Jellyfin token leaves its own client.
const PORT=24967
var main
var server=TCPServer.new()
var options
var certificate=""
var invite=""
var peers=[]
var seats={}
var next_id=1
var mic
var capture
var tick=0.0
var clock=0.0
var loading=""
var serial=0
var gesture=0.0
var voice_packets=0

func host():
	leave()
	if server.listen(PORT)!=OK:return false
	var crypto=Crypto.new()
	var key=crypto.generate_rsa(2048)
	var cert=crypto.generate_self_signed_certificate(key,"CN=theater.local,O=VR,C=US")
	var path="user://session-"+str(get_instance_id())+".crt"
	if !cert or cert.save(path)!=OK:
		leave()
		return false
	certificate=FileAccess.get_file_as_string(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	next_id=1
	options=TLSOptions.server(key,cert)
	invite=certificate.sha256_text().left(20)+crypto.generate_random_bytes(10).hex_encode()
	return true

func join(address,code):
	leave()
	if !address.is_valid_ip_address() or code.length()!=40 or !code.is_valid_hex_number():return false
	var tcp=StreamPeerTCP.new()
	if tcp.connect_to_host(address,PORT)!=OK:return false
	invite=code
	register(tcp,0)
	return true

func register(tcp,id):
	peers.append({"tcp":tcp,"id":id,"tls":null,"wire":null,"ready":false,"sent":false,"until":Time.get_ticks_msec()+10000,"pem":PackedByteArray()})

func leave():
	serial+=1
	loading=""
	mute()
	server.stop()
	for peer in peers:peer.tcp.disconnect_from_host()
	peers.clear()
	for seat in seats.values():seat.root.queue_free()
	seats.clear()
	invite=""
	options=null

func _exit_tree():leave()

func mute():
	if !mic:return
	mic.stop()
	var index=AudioServer.get_bus_index(mic.bus)
	mic.queue_free()
	mic=null
	capture=null
	if index>0:AudioServer.remove_bus(index)

func speak():
	if mic:
		mute()
		return
	if !invite:return
	if OS.get_name()=="Android" and !"android.permission.RECORD_AUDIO" in OS.get_granted_permissions():
		OS.request_permission("android.permission.RECORD_AUDIO")
		main.ui.toast("Allow microphone access, then enable voice")
		return
	mic=AudioStreamPlayer.new()
	var index=AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index,"Voice"+str(get_instance_id()))
	capture=AudioEffectCapture.new()
	AudioServer.add_bus_effect(index,capture)
	AudioServer.set_bus_mute(index,true)
	mic.bus=AudioServer.get_bus_name(index)
	mic.stream=AudioStreamMicrophone.new()
	add_child(mic)
	mic.play()

func poll_peer(p):
	var tcp=p.tcp
	tcp.poll()
	if !p.ready and Time.get_ticks_msec()>p.until:return false
	if tcp.get_status()==StreamPeerTCP.STATUS_CONNECTING:return true
	if tcp.get_status()!=StreamPeerTCP.STATUS_CONNECTED:return false
	if !p.tls:
		tcp.set_no_delay(true)
		if server.is_listening():
			if tcp.put_data(certificate.to_utf8_buffer())!=OK:return false
			p.tls=StreamPeerTLS.new()
			if p.tls.accept_stream(tcp,options)!=OK:return false
		else:
			var n=tcp.get_available_bytes()
			if n+p.pem.size()>4096:return false
			if !n:return true
			if n:
				var received=tcp.get_data(n)
				if received[0]!=OK:return false
				p.pem.append_array(received[1])
			if p.pem.get_string_from_utf8().sha256_text().left(20)!=invite.left(20):return true
			var cert=X509Certificate.new()
			if cert.load_from_string(p.pem.get_string_from_utf8())!=OK:return false
			p.tls=StreamPeerTLS.new()
			if p.tls.connect_to_stream(tcp,"theater.local",TLSOptions.client(cert))!=OK:return false
	p.tls.poll()
	if p.tls.get_status()==StreamPeerTLS.STATUS_HANDSHAKING:return true
	if p.tls.get_status()!=StreamPeerTLS.STATUS_CONNECTED:return false
	if !p.wire:
		p.wire=PacketPeerStream.new()
		p.wire.stream_peer=p.tls
		if !p.id:p.wire.put_packet(invite.right(20).to_utf8_buffer())
	for i in 24:
		if p.wire.get_available_packet_count()==0:break
		var packet=p.wire.get_packet()
		if !p.ready:
			if p.id:
				if !Crypto.new().constant_time_compare(packet,invite.right(20).to_utf8_buffer()):return false
				p.wire.put_packet(PackedByteArray([1]))
			elif packet!=PackedByteArray([1]):return false
			p.ready=true
			continue
		if packet.size()<2 or packet.size()>2048:continue
		if p.id:
			packet[0]=p.id
			if packet[1] not in [1,2]:continue
			send(packet,p)
		receive(packet)
	return true

func send(packet,skip=null):
	for p in peers:
		if p.ready and p!=skip:p.wire.put_packet(packet)

func shape(parent,pos,size,tint):
	var part=MeshInstance3D.new()
	part.mesh=SphereMesh.new()
	part.mesh.radial_segments=20
	part.mesh.rings=10
	part.scale=size
	part.position=pos
	var fabric=ShaderMaterial.new()
	fabric.shader=preload("res://avatar.gdshader")
	fabric.set_shader_parameter("fabric",tint)
	part.material_override=fabric
	parent.add_child(part)
	return part

func joint(parent,pos):
	var node=Node3D.new()
	parent.add_child(node)
	node.position=pos
	return node

func segment(part,a,b):
	var axis=b-a
	part.position=(a+b)*0.5
	part.basis=Basis(Quaternion(Vector3.UP,axis.normalized())) if axis.length()>0.0001 else Basis.IDENTITY
	part.scale=Vector3(0.089,axis.length()+0.066,0.089)

func avatar(id):
	if seats.has(id):return seats[id]
	var rig=Node3D.new()
	add_child(rig)
	var index=0
	while seats.values().any(func(other):return other.slot==index):index+=1
	rig.position=Vector3((1+index/2)*0.96*(-1 if index%2 else 1),-0.08,0.3)
	var tint=Color.from_hsv(fmod(id*0.38+0.5,1),0.63,0.95)
	var ink=Color("20223b")
	var band=tint.lightened(0.35)
	var face=joint(rig,Vector3.ZERO)
	var limbs=[face]
	var arms=[]
	shape(rig,Vector3(0,-0.44,0.24),Vector3(0.72,1.32,0.23),ink)
	shape(rig,Vector3(0,-0.69,0),Vector3(0.66,0.2,0.76),ink)
	shape(rig,Vector3(0,-0.39,0),Vector3(0.43,0.62,0.32),tint.darkened(0.36))
	shape(rig,Vector3(0,-0.2,0),Vector3(0.48,0.19,0.3),tint)
	shape(rig,Vector3(0,-0.13,0),Vector3(0.18,0.16,0.17),ink)
	shape(face,Vector3.ZERO,Vector3(0.26,0.3,0.27),band)
	shape(face,Vector3(0,0.012,-0.068),Vector3(0.29,0.163,0.218),ink)
	shape(face,Vector3(0,0.019,-0.094),Vector3(0.288,0.104,0.18),Color("090f24"))
	for signum in [1,-1]:
		shape(face,Vector3(signum*0.128,0,0.012),Vector3(0.06,0.132,0.106),ink)
		shape(face,Vector3(signum*0.155,0,0.012),Vector3(0.02,0.072,0.072),band)
		shape(face,Vector3(signum*0.054,0.018,-0.178),Vector3(0.024,0.044,0.018),Color("6debfa"))
		shape(rig,Vector3(signum*0.108,-0.56,-0.21),Vector3(0.192,0.19,0.62),ink)
		shape(rig,Vector3(signum*0.295,-0.43,-0.08),Vector3(0.105,0.13,0.58),ink)
		var palm=joint(rig,Vector3(signum*0.25,-0.35,-0.25))
		limbs.append(palm)
		shape(palm,Vector3.ZERO,Vector3(0.083,0.104,0.055),band)
		for i in 4:
			shape(palm,Vector3((i-1.5)*0.019,0.056,0),Vector3(0.018,0.078-abs(i-1)*0.01,0.022),band)
		shape(palm,Vector3(-signum*0.04,0.012,0),Vector3(0.033,0.057,0.035),band)
		arms.append([shape(rig,Vector3.ZERO,Vector3.ONE*0.01,tint),shape(rig,Vector3.ZERO,Vector3.ONE*0.01,tint.darkened(0.2))])
	var voice=AudioStreamPlayer3D.new()
	voice.stream=AudioStreamGenerator.new()
	voice.stream.mix_rate=16000
	voice.stream.buffer_length=0.3
	rig.add_child(voice)
	voice.play()
	seats[id]={"slot":index,"root":rig,"voice":voice,"limbs":limbs,"arms":arms,"last":Time.get_ticks_msec()}
	return seats[id]

func receive(packet):
	var id=packet[0]
	if packet[1]==3 and !server.is_listening() and id==0:
		var state=JSON.parse_string(packet.slice(2).get_string_from_utf8())
		if state is Array and state.size()==3 and state[0] is String and state[0].length()==32 and state[0].is_valid_hex_number() and typeof(state[1]) in [TYPE_INT,TYPE_FLOAT] and state[2] is bool:follow(state)
		return
	if packet[1]==1 and packet.size()==38:
		var seat=avatar(id)
		seat.last=Time.get_ticks_msec()
		for i in 3:
			var v=Vector3(packet.decode_float(2+i*12),packet.decode_float(6+i*12),packet.decode_float(10+i*12))
			if !v.is_finite():continue
			if i==0:seat.limbs[i].rotation=v
			else:
				var side=1 if i==1 else -1
				var shoulder=Vector3(side*0.185,-0.21,0)
				var hand=shoulder+(v-shoulder).limit_length(0.71)
				seat.limbs[i].position=hand
				seat.limbs[i].rotation.x=clampf(hand.y*3,-1.5,0)
				var elbow=shoulder.lerp(hand,0.5)+Vector3(side*0.09,-0.12,0.08)
				segment(seat.arms[i-1][0],shoulder,elbow)
				segment(seat.arms[i-1][1],elbow,hand)
	elif packet[1]==2 and seats.has(id):
		var playback=seats[id].voice.get_stream_playback()
		var samples=PackedVector2Array()
		for i in mini(playback.get_frames_available(),(packet.size()-2)/2):
			samples.append(Vector2.ONE*(packet.decode_s16(2+2*i)/32768.0))
		if samples:
			playback.push_buffer(samples)
			voice_packets+=1

func follow(state):
	var ui=main.ui
	if ui.party.group or loading or !ui.api.token:return
	if ui.playing.get("Id")!=state[0]:
		loading=state[0]
		var current=serial
		var item=await ui.api.query("/Items/"+loading)
		if current!=serial:return
		loading=""
		if item and item.get("Id")==state[0] and item.get("MediaType")=="Video" and item.Type!="TvChannel" and !ui.party.group:
			ui.go(["Player",item,maxi(0,int(state[1]))*10000],false,ui.player!=null)
	elif ui.started:
		if abs(ui.player.get_time()-state[1])>900:ui.seek_ms(state[1])
		if ui.player.is_playing()!=state[2]:ui.toggle_play()

func transmit(frames,rate):
	var packet=PackedByteArray([0,2])
	var count=mini(960,int(frames.size()*16000.0/rate))
	packet.resize(2+count*2)
	for i in count:packet.encode_s16(2+2*i,clampi(int(frames[int(i*rate/16000.0)].x*32767),-32768,32767))
	send(packet)

func _process(delta):
	if !invite:return
	if server.is_listening() and server.is_connection_available():
		var tcp=server.take_connection()
		if peers.size()<6 and next_id<256:
			register(tcp,next_id)
			next_id+=1
		else:tcp.disconnect_from_host()
	for p in peers.duplicate():
		if !poll_peer(p):
			p.tcp.disconnect_from_host()
			peers.erase(p)
			if !server.is_listening():
				leave()
				main.ui.toast("Private theater disconnected")
				return
	for id in seats.keys():
		if Time.get_ticks_msec()-seats[id].last>2500:
			seats[id].root.queue_free()
			seats.erase(id)
	if !peers:
		if mic:capture.clear_buffer()
		return
	if mic:
		var rate=AudioServer.get_mix_rate()
		while capture.get_frames_available()>=int(rate*0.02):transmit(capture.get_buffer(int(rate*0.02)),rate)
	tick+=delta
	clock+=delta
	gesture=maxf(0,gesture-delta)
	if tick<0.05:return
	tick=0
	var ui=main.ui
	global_transform=Transform3D(main.screen.global_basis.orthonormalized(),main.anchor)
	var packet=PackedByteArray([0,1])
	packet.resize(38)
	var pose=[(global_basis.inverse()*main.head.global_basis).get_euler()]
	for i in 2:
		var tip=main.studio.tip(i)
		var pos=to_local(tip) if tip!=null else Vector3(0.25 if i==0 else -0.25,-0.35,-0.25)
		if gesture and !i:pos=Vector3(0.4+0.12*sin(gesture*17),0.24,-0.2)
		pose.append(pos)
	for i in 9:packet.encode_float(2+4*i,pose[i/3][i%3])
	send(packet)
	if clock>0.75 and server.is_listening() and !ui.party.group and ui.started and ui.playing.get("MediaType")=="Video" and ui.playing.Type!="TvChannel" and !ui.api.local_path(ui.playing):
		clock=0
		send(PackedByteArray([0,3])+JSON.stringify([ui.playing.Id,ui.player.get_time(),ui.player.is_playing()]).to_utf8_buffer())
