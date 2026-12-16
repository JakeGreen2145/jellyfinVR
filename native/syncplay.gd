extends Node

# Jellyfin SyncPlay uses HTTP for requests and the session socket for ordered
# group updates. Only the server can commit a transport change.
var ui
var api
var socket
var group=""
var title=""
var entry=""
var pending={}
var epoch=0
var clock_offset=0.0
var ping_timer=0.0
var ping_ms=20
var target_time=0.0
var expected_ms=0
var running=false
var debug=false
var participants=[]
var last_check=0.0

func post(action,payload=null):
	var result=await api.request("/SyncPlay/"+action,HTTPClient.METHOD_POST,payload)
	if result==null and api.token:ui.toast("SyncPlay "+action+" failed. "+api.error)
	return result!=null

func connect_group(id=""):
	leave()
	var generation=epoch
	var url=api.base.replace("https://","wss://").replace("http://","ws://")
	socket=WebSocketPeer.new()
	if socket.connect_to_url(url+"/socket?api_key="+api.token.uri_encode()+"&deviceId="+api.device.uri_encode())!=OK:
		leave()
		return false
	var limit=Time.get_ticks_msec()+7000
	while socket and socket.get_ready_state()==WebSocketPeer.STATE_CONNECTING and Time.get_ticks_msec()<limit:
		await get_tree().process_frame
	if generation!=epoch or !socket:return false
	if socket.get_ready_state()!=WebSocketPeer.STATE_OPEN:
		leave()
		return false
	await calibrate()
	if generation!=epoch:return false
	var ok=await post("Join",{"GroupId":id}) if id else await post("New",{"GroupName":api.username+" • VR"})
	limit=Time.get_ticks_msec()+5000
	while ok and generation==epoch and !group and Time.get_ticks_msec()<limit:
		await get_tree().process_frame
	if generation!=epoch:return false
	if !group:
		leave()
		return false
	await post("Ping",{"Ping":ping_ms})
	return generation==epoch and !group.is_empty()

func calibrate():
	var start=Time.get_unix_time_from_system()
	var sample=await api.request("/GetUtcTime")
	if sample and sample.has("RequestReceptionTime"):
		ping_ms=maxi(1,int((Time.get_unix_time_from_system()-start)*500))
		clock_offset=(stamp(sample.RequestReceptionTime)+stamp(sample.ResponseTransmissionTime)-start-Time.get_unix_time_from_system())/2.0

func stamp(value):
	var parts=value.trim_suffix("Z").split(".")
	return Time.get_unix_time_from_datetime_string(parts[0])+(float("0."+parts[1]) if parts.size()>1 else 0.0)

func finish_socket(peer):
	peer.close()
	var until=Time.get_ticks_msec()+350
	while peer.get_ready_state()==WebSocketPeer.STATE_CLOSING and Time.get_ticks_msec()<until:
		await get_tree().process_frame
		peer.poll()

func leave(notify=true):
	epoch+=1
	if group and notify and api.token:post("Leave")
	if socket:finish_socket(socket)
	socket=null
	group=""
	title=""
	entry=""
	participants=[]
	pending={}
	running=false
	if is_instance_valid(ui):ui.refresh_party()

func play(item):
	return await post("SetNewQueue",{"PlayingQueue":[item.Id],"PlayingItemPosition":0,"StartPositionTicks":0})

func ready_to_play(position=0):
	if !group or !entry or !ui.player:return
	if position==0 and !running and ui.player.get_time()<=0:
		var decoder=ui.player
		var limit=Time.get_ticks_msec()+3000
		while decoder==ui.player and group and decoder.get_time()<=0 and Time.get_ticks_msec()<limit:
			await get_tree().process_frame
		if decoder!=ui.player or !group or running:return
	ui.player.set_pause(true)
	ui.pause_button.text="Play"
	var now=Time.get_unix_time_from_system()+clock_offset
	post("Ready",{"PlaylistItemId":entry,"PositionTicks":maxi(0,position)*10000,"IsPlaying":false,"When":Time.get_datetime_string_from_unix_time(int(now))+".%03dZ"%int(fmod(now,1.0)*1000)})

func receive(message):
	var data=message.get("Data")
	var kind=message.get("MessageType","")
	if kind=="ForceKeepAlive":
		socket.send_text('{"MessageType":"KeepAlive"}')
		return
	if !(data is Dictionary):return
	if debug:print(api.device.left(3)," ",kind," ",data.get("Type",data.get("Command","")))
	if kind=="SyncPlayCommand":
		if group and data.get("GroupId",group)==group:
			pending=data
			if debug:print("delta ",stamp(data.When)-Time.get_unix_time_from_system()-clock_offset," ",entry==data.get("PlaylistItemId"))
		return
	if kind!="SyncPlayGroupUpdate":return
	var info=data.get("Data")
	match data.Type:
		"GroupJoined","GroupUpdate":
			group=info.GroupId
			title=info.GroupName
			participants=info.get("Participants",[])
			ui.refresh_party()
		"UserJoined","UserLeft":
			if data.Type=="UserJoined":participants.append(info)
			else:participants.erase(info)
			ui.refresh_party()
		"GroupLeft","NotInGroup","GroupDoesNotExist","CreateGroupDenied","JoinGroupDenied","SyncPlayIsDisabled":
			leave(false)
		"PlayQueue":
			var index=int(info.PlayingItemIndex)
			if index<0 or index>=info.Playlist.size():return
			var item=info.Playlist[index]
			if entry==item.PlaylistItemId:return
			entry=item.PlaylistItemId
			running=false
			var generation=epoch
			var media=await api.query("/Items/"+item.ItemId)
			if generation!=epoch or entry!=item.PlaylistItemId:return
			if !media:
				leave()
				ui.toast("This title is unavailable.")
				return
			ui.queue=[media]
			ui.go(["Player",media,info.get("StartPositionTicks",0)],false,ui.current[0]=="Player")

func _process(delta):
	if !socket:return
	socket.poll()
	if socket.get_ready_state()==WebSocketPeer.STATE_CLOSED:
		leave()
		ui.toast("SyncPlay disconnected")
		return
	while socket and socket.get_available_packet_count():
		var message=JSON.parse_string(socket.get_packet().get_string_from_utf8())
		if message is Dictionary:receive(message)
	if !socket or !group:return
	ping_timer+=delta
	if ping_timer>10:
		ping_timer=0
		socket.send_text('{"MessageType":"KeepAlive"}')
		calibrate()
	if !ui.player or !ui.started:return
	var now=Time.get_unix_time_from_system()+clock_offset
	if pending and pending.get("PlaylistItemId",entry)==entry and now>=stamp(pending.When):
		var command=pending
		if debug:print(api.device.left(3)," apply ",command.Command," ",ui.player.get_state())
		pending={}
		if command.Command=="Stop":
			entry=""
			running=false
			ui.back()
			return
		target_time=stamp(command.When)
		expected_ms=int(command.get("PositionTicks",0)/10000.0)
		running=command.Command=="Unpause"
		if running:expected_ms+=int((now-target_time)*1000)
		target_time=now
		ui.player.set_pause(!running)
		if abs(ui.player.get_time()-expected_ms)>120:
			ui.player.set_time(maxi(0,expected_ms),false)
		ui.pause_button.text="Pause" if running else "Play"
		ui.last_report=10
		last_check=now
		if command.Command=="Seek":ready_to_play(expected_ms)
	elif running and now-last_check>0.45 and !ui.player.is_playing():
		last_check=now
		ui.player.set_pause(false)
		ui.player.set_time(expected_ms+int((now-target_time)*1000),false)
	elif running and now-last_check>3 and ui.player.is_playing():
		last_check=now
		var position=expected_ms+int((now-target_time)*1000)
		if abs(ui.player.get_time()-position)>650:ui.player.set_time(position,false)
