extends Node3D

var screens=[]
var main
var moving
var pending=false
var dwell=0.0
var focus=-1
var candidate=-1
var volume=0.0

func release(src,session):
	var api=main.api
	if !api.token:return
	if src.get("LiveStreamId"):api.request("/LiveStreams/Close?liveStreamId="+src.LiveStreamId.uri_encode(),HTTPClient.METHOD_POST)
	if session:api.request("/Videos/ActiveEncodings?deviceId="+api.device+"&playSessionId="+session.uri_encode(),HTTPClient.METHOD_DELETE)

func add_channel(item):
	var ui=main.ui
	if pending or screens.size()>=2 or !ui.player or ui.playing.Type!="TvChannel":return
	pending=true
	var generation=ui.generation
	var token=ui.api.token
	var info=await ui.playback_info(item.Id)
	pending=false
	if !info or !info.get("MediaSources",[]):
		ui.toast("No additional tuner available")
		return
	var src=info.MediaSources[0]
	var session=info.get("PlaySessionId","")
	var path=src.get("TranscodingUrl","")
	if token!=ui.api.token:return
	if ui.generation!=generation or !path.begins_with("/") or path.begins_with("//"):
		release(src,session)
		return
	var node=MeshInstance3D.new()
	node.mesh=QuadMesh.new()
	node.mesh.size=Vector2(2.4,1.35)
	node.material_override=StandardMaterial3D.new()
	node.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	add_child(node)
	var side=-1 if screens and screens[0].side==1 else 1
	var basis=main.screen.global_basis.orthonormalized().rotated(Vector3.UP,side*1.18)
	node.global_transform=Transform3D(basis,main.anchor-basis.z*2.5)
	var player=VLCMediaPlayer.new()
	player.set_autoplay(false)
	ui.add_child(player)
	player.position=Vector2(-200,-200)
	player.size=Vector2(100,60)
	player.set_volume_db(-80)
	if !screens:volume=ui.player.get_volume_db()
	screens.append({"panel":node,"player":player,"src":src,"session":session,"name":item.Name,"side":side})
	player.error.connect(failed.bind(node))
	player.stopped.connect(failed.bind(node))
	player.set_media(VLCMedia.load_from_mrl(ui.api.base+path if "api_key=" in path else ui.api.stream(path)))
	player.play()

func failed(panel):
	for data in screens:
		if data.panel==panel:
			remove(data)
			main.ui.toast("Side channel ended")
			return

func remove(data):
	if moving==data.panel:moving=null
	screens.erase(data)
	data.player.stop_async()
	data.player.queue_free()
	data.panel.queue_free()
	release(data.src,data.session)
	focus=-1
	candidate=-1
	dwell=0
	if main.ui.player:main.ui.player.set_volume_db(volume)
	for other in screens:other.player.set_volume_db(-80)

func clear():
	for data in screens.duplicate():remove(data)

func aim(ray,down):
	if !is_instance_valid(moving):return false
	var pos=ray.global_position-ray.global_basis.z*2.5
	moving.global_position=pos
	moving.look_at(main.head.global_position,Vector3.UP,true)
	if down:moving=null
	return true

func step_volume():
	volume=0 if volume<=-24 else volume-4
	var active=main.ui.player if focus==-1 else screens[focus].player
	active.set_volume_db(volume)
	main.ui.toast("Lounge volume  %d dB"%volume)

func update(delta):
	if !screens:return
	var ui=main.ui
	if !ui.player:
		clear()
		return
	if focus==-1:volume=ui.player.get_volume_db()
	var direction=-main.head.global_basis.z
	var score=direction.dot(main.head.global_position.direction_to(main.screen.global_position))
	var best=-1
	for i in screens.size():
		var data=screens[i]
		data.panel.material_override.albedo_texture=data.player.get_texture()
		var weight=direction.dot(main.head.global_position.direction_to(data.panel.global_position))
		if weight>score:
			best=i
			score=weight
	if score<0.65:return
	if candidate!=best:
		candidate=best
		dwell=0
	dwell+=delta
	if dwell<0.32 or focus==best:return
	focus=best
	ui.player.set_volume_db(volume if best==-1 else -80)
	for i in screens.size():screens[i].player.set_volume_db(volume if best==i else -80)
