extends Node3D

const Packs=preload("res://worlds.gd")
const TIMES=[0,15,30,45,60,90]
const SAMPLE="https://raw.githubusercontent.com/JakeGreen2145/jellyfinVR/vr/native/afterglow.json"
var main
var ui
var overlay
var sound=preload("res://surround.gd").new()
var lounge=preload("res://lounge.gd").new()
var social=preload("res://screening.gd").new()
var mixed=false
var reclined=false
var sleep_time=0.0
var sleep_index=0
var hand_ray=Node3D.new()
var fingers=[null,null]
var pinch=[false,false]
var stretching=false
var wrist=Label3D.new()
var aiming=false
var selected=0
var edge=false
var mic_badge

func setup(app):
	main=app
	ui=main.ui
	ui.studio=self
	social.main=app
	lounge.main=app
	for node in [sound,lounge,social,hand_ray,wrist]:add_child(node)
	wrist.font_size=42
	wrist.pixel_size=0.00062
	wrist.outline_size=16
	wrist.hide()
	mic_badge=ui.button(ui,"●   Mute mic",1284,623,262,64,social.mute,true)
	mic_badge.z_index=20
	mic_badge.hide()
	apply_pack()

func opened():return is_instance_valid(overlay) and !overlay.is_queued_for_deletion()

func close():
	if opened():
		ui.hide_keys()
		overlay.hide()
		overlay.queue_free()
		overlay=null
		ui.idle=0

func frame(title):
	close()
	overlay=ui.box(ui.page,0,0,1600,900,ui.bg)
	overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	ui.label(overlay,title,90,52,1070,78,44,ui.ink,true)
	ui.button(overlay,"Done",1260,57,240,66,close,true)
	return overlay

func action(text,x,y,fn,enabled=false):
	return ui.button(overlay,text,90+x*475,199+y*110,450,86,fn,enabled)

var status_line

func tile(col,row,symbol,title,detail,fn,active=false):
	var b=ui.button(overlay,"",82+col*486,213+row*117,458,100,fn)
	var color=ui.accent if ui.bg.get_luminance()<0.5 else ui.ink
	if active:b.add_theme_stylebox_override("normal",ui.style(ui.surface.lerp(ui.accent,0.15),17,ui.accent,2))
	ui.box(b,21,22,56,56,Color(color,0.11),18)
	var icon=ui.pic(b,33,34,32,32,true)
	icon.texture=ui.Symbols.get_icon(symbol)
	icon.modulate=color
	ui.label(b,title,96,12,350,42,23,ui.ink,true)
	return ui.label(b,detail,96,51,350,35,19,ui.muted)

func menu():
	frame("VR studio")
	var room=ui.api.settings.get_value("app","room","Void")
	if room!="Void" and preload("res://scenery.gd").ROOMS.has(room):
		var photo=ui.pic(overlay,0,0,1600,510)
		photo.texture=load("res://rooms/"+preload("res://scenery.gd").ROOMS[room][0]+".jpg")
		overlay.move_child(photo,0)
		photo.modulate.a=0.35
		var shade=ui.wash(overlay,0,0,1600,510,Color(ui.bg,0.29),ui.bg,true)
		overlay.move_child(shade,1)
	else:ui.wash(overlay,0,0,1600,600,Color(ui.accent,0.085),Color(ui.violet,0),true)
	for i in 3:ui.label(overlay,["Sound & space","Screen placement","Viewing options"][i],85+486*i,142,450,54,26,ui.ink,true)
	var enabled=ui.api.settings.get_value("app","discrete",true)
	status_line=tile(0,0,"Audio","Spatial audio",sound.describe() if enabled else "Off  ·  Stereo output",func():ui.api.save("discrete",!enabled);menu(),enabled)
	tile(0,1,"Passthrough","Passthrough","On  ·  Show virtual room" if mixed else "See your surroundings",toggle_mixed,mixed)
	tile(0,2,"Community","Community rooms","Install or switch presets",community)
	tile(0,3,"Private","Private theater","Manage screening" if social.invite else "Host or join friends",social_menu,social.invite!="")
	tile(1,0,"Recenter","Recenter","Bring screen in front of you",func():close();main.recenter())
	tile(1,1,"Save","Save position","Remember this wall",save_wall)
	tile(1,2,"Follow","Restore position","Recall saved placement" if ui.api.settings.has_section_key("app","wall") else "Save a position first",restore_wall)
	tile(1,3,"Studio","Distance",str(ui.api.settings.get_value("app","distance",2.3))+" m  ·  Change",cycle_distance)
	tile(2,0,"Follow","Level screen" if reclined else "Follow head tilt","Return to horizon" if reclined else "Align to your posture",align.bind(!reclined),reclined)
	tile(2,1,"Ceiling","Ceiling screen","Watch lying down",ceiling)
	tile(2,2,"Sleep","Sleep timer",str(ceili(sleep_time/60.0))+" min  ·  Change" if sleep_time else "Off  ·  Set duration",cycle_sleep,sleep_time>0)
	if ui.player and ui.playing.Type=="TvChannel":tile(2,3,"Live TV","Sports lounge","Add up to two channels",channels)
	elif ui.player and ui.playing.get("MediaType")=="Audio":tile(2,3,"Visualizer","Visualizer",ui.VISUALIZERS[ui.visualizer_mode],func():close();ui.visualize())
	else:
		var spill=ui.api.settings.get_value("app","spill",true)
		tile(2,3,"Visualizer","Screen lighting","On  ·  Follows picture" if spill else "Off",func():ui.api.save("spill",!spill);menu(),spill)
	ui.box(overlay,86,712,1429,1,Color(ui.ink,0.16))
	ui.label(overlay,"Grip to move     ·     Hold both grips to resize     ·     Tap grip to recenter",86,732,1429,48,23,ui.ink,true)
	ui.label(overlay,"With hands, pinch to select or stretch with both hands. Raise your left palm for playback controls.",86,782,1429,48,21,ui.muted)

func cycle_distance():
	var distances=[1.8,2.3,3.0]
	var current=ui.api.settings.get_value("app","distance",2.3)
	ui.api.save("distance",distances[(distances.find(current)+1)%3])
	main.place(-main.screen.global_basis.z.normalized(),main.screen.scale.x)
	menu()

func toggle_mixed():
	var xr=XRServer.find_interface("OpenXR")
	if !main.simulate:
		if !xr or !xr.is_initialized():return
		if mixed:
			if xr.is_passthrough_enabled():xr.stop_passthrough()
			xr.set_environment_blend_mode(XRInterface.XR_ENV_BLEND_MODE_OPAQUE)
		elif XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND in xr.get_supported_environment_blend_modes():
			if !xr.set_environment_blend_mode(XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND):
				ui.toast("Runtime declined passthrough")
				return
		elif !xr.is_passthrough_supported() or !xr.start_passthrough():
			ui.toast("Passthrough unavailable on this runtime")
			return
	mixed=!mixed
	main.get_viewport().transparent_bg=mixed
	menu()

func save_wall():
	ui.api.save("wall",main.screen.global_transform)
	ui.toast("Position saved in this tracking space")

func restore_wall():
	var pose=ui.api.settings.get_value("app","wall",null)
	if !(pose is Transform3D) or !pose.is_finite() or pose.origin.distance_to(main.head.global_position)>8:
		ui.toast("Save a nearby wall position first")
		return
	close()
	main.screen.global_transform=pose
	main.row.update_pose(main.screen,main.anchor)

func orient(basis):
	close()
	main.anchor=main.head.global_position
	main.screen.global_transform=Transform3D(basis.scaled(Vector3.ONE*main.screen.scale.x),main.anchor-basis.z*ui.api.settings.get_value("app","distance",2.3))
	main.row.update_pose(main.screen,main.anchor)

func align(enabled):
	reclined=enabled
	close()
	if enabled:orient(main.head.global_basis)
	else:main.recenter()

func ceiling():
	reclined=true
	var right=main.head.global_basis.x.slide(Vector3.UP).normalized()
	if right.length()<0.5:right=Vector3.RIGHT
	orient(Basis(right,Vector3.DOWN.cross(right),Vector3.DOWN))

func cycle_sleep():
	sleep_index=(sleep_index+1)%TIMES.size()
	sleep_time=TIMES[sleep_index]*60.0
	menu()

func community():
	frame("Community environments")
	ui.label(overlay,"Install a preset from an HTTPS link. Presets can place furniture and tune a music world.",90,148,1440,56,25,ui.muted)
	var url=ui.edit(overlay,"Preset URL",SAMPLE,90,227,1110)
	ui.button(overlay,"Install",1220,227,280,64,install.bind(url),true)
	var list=ui.api.settings.get_value("app","packs",[])
	for i in list.size():
		var pack=list[i]
		if Packs.valid(pack):
			ui.button(overlay,pack.title+"   ·   "+pack.room+"   /   "+ui.VISUALIZERS[int(pack.world)],90,329+78*i,1060,65,select_pack.bind(pack))
			ui.button(overlay,"Remove",1178,329+78*i,320,65,remove_pack.bind(i))
	ui.button(overlay,"Use built-in environment",90,762,470,66,select_pack.bind({}))

func install(field):
	var current=overlay
	var pack=await Packs.download(self,field.text.strip_edges())
	if !opened() or overlay!=current:return
	if !pack:
		ui.toast("Could not load this preset")
		return
	var list=ui.api.settings.get_value("app","packs",[]).filter(func(p):return p.title!=pack.title)
	list.push_front(pack)
	ui.api.save("packs",list.slice(0,5))
	community()

func remove_pack(i):
	var list=ui.api.settings.get_value("app","packs",[])
	if list[i]==ui.api.settings.get_value("app","active_pack",{}):select_pack({})
	list.remove_at(i)
	ui.api.save("packs",list)
	community()

func select_pack(pack):
	close()
	ui.api.save("active_pack",pack)
	main.room.build(ui.api.settings.get_value("app","room","Void"))
	apply_pack()
	if pack:
		ui.api.save("visualizer",int(pack.world))
		if ui.player and ui.playing.get("MediaType")=="Audio":ui.choose_visualizer(int(pack.world))

func apply_pack():
	var pack=ui.api.settings.get_value("app","active_pack",{})
	if !Packs.valid(pack):pack={}
	if pack:
		main.room.build(pack.room)
		Packs.decorate(main.room,pack)
	main.effects.tempo=pack.get("tempo",1.0)
	main.effects.tint=pack.get("tint",1.0)
	main.effects.scale=Vector3.ONE*pack.get("spread",1.0)

func social_menu():
	frame("Private theater")
	if social.invite:
		var hosting=social.server.is_listening()
		ui.label(overlay,"Hosting  ·  "+local_address() if hosting else "Guest",90,172,1400,64,29,ui.ink,true)
		ui.label(overlay,social.invite if hosting else "Voice is off until you enable it.",90,249,1400,69,32,ui.accent,true)
		action("Mute microphone" if social.mic else "Enable microphone",0,2,func():social.speak();social_menu(),social.mic!=null)
		action("Wave",1,2,func():social.gesture=1.8;close())
		action("Leave",2,2,func():social.leave();social_menu())
		ui.label(overlay,"Guests connected   ·   "+str(social.seats.size()),90,556,1400,60,26,ui.muted)
	else:
		ui.label(overlay,"Use the same Jellyfin server and local network. Only share the invitation with your guests.",90,151,1440,65,25,ui.muted)
		var ip=ui.edit(overlay,"Host IP address","",90,246,475)
		var code=ui.edit(overlay,"Invitation code","",587,246,910,true)
		action("Host screening",0,2,func():
			if social.host():social_menu()
			else:ui.toast("Port 24967 is busy"))
		action("Join screening",1,2,func():
			if social.join(ip.text.strip_edges(),code.text.strip_edges()):close()
			else:ui.toast("Check the host IP and invitation"))
	ui.label(overlay,"The host shares their current library video. In SyncPlay, Jellyfin controls playback and group access.",90,685,1420,94,24,ui.muted,false,true)

func local_address():
	for address in IP.get_local_addresses():
		if address.begins_with("192.168.") or address.begins_with("10."):return address
	return "Share your LAN IP"

func channels(start=0):
	var current=frame("Sports lounge")
	for i in lounge.screens.size():
		var data=lounge.screens[i]
		ui.button(overlay,"Move   ·   "+data.name,90+i*710,155,460,66,func():close();lounge.moving=data.panel)
		ui.button(overlay,"Close",565+i*710,155,200,66,func():lounge.remove(data);channels())
	ui.label(overlay,"Look toward a screen to hear it. To move a side screen, point and select to place it.",90,237,1420,52,24,ui.muted)
	if lounge.screens.size()==2:return
	var response=await ui.api.query("/LiveTv/Channels?startIndex=%d&limit=12"%start)
	if !opened() or overlay!=current:return
	if !response:
		ui.toast("Could not list live channels")
		return
	var items=response.get("Items",[]).slice(0,12)
	for i in items.size():
		var item=items[i]
		ui.button(overlay,item.Name,90+475*(i%3),314+98*(i/3),447,78,func():close();lounge.add_channel(item))
	if start:ui.button(overlay,"Previous",90,744,300,66,channels.bind(start-12))
	if response.get("TotalRecordCount",0)>start+12:ui.button(overlay,"Next",1180,744,300,66,channels.bind(start+12))

func tip(side):
	if fingers[side]!=null:return fingers[side]
	var hand=main.hands[side]
	return hand.global_position if hand.get_is_active() else null

func hand_sample(side,index,thumb):
	fingers[side]=index
	pinch[side]=index!=null and index.distance_to(thumb)<(0.037 if pinch[side] else 0.021)

func sample():
	wrist.hide()
	for side in 2:
		var tracker=XRServer.get_tracker("/user/hand_tracker/"+("left" if side else "right"))
		if !tracker or !tracker.has_tracking_data or tracker.hand_tracking_source==XRHandTracker.HAND_TRACKING_SOURCE_CONTROLLER:
			hand_sample(side,null,null)
			continue
		var joints=[XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP,XRHandTracker.HAND_JOINT_THUMB_TIP,XRHandTracker.HAND_JOINT_WRIST,XRHandTracker.HAND_JOINT_PALM]
		if !joints.all(func(j):return tracker.get_hand_joint_flags(j)&XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID):
			hand_sample(side,null,null)
			continue
		var pose=main.head.get_parent().global_transform*XRServer.get_reference_frame()
		var points=joints.map(func(j):return pose*tracker.get_hand_joint_transform(j))
		hand_sample(side,points[0].origin,points[1].origin)
		if side and ui.player and points[2].origin.y>main.head.global_position.y-0.4 and -points[3].basis.y.dot(points[3].origin.direction_to(main.head.global_position))>0.45:
			wrist.global_position=points[2].origin+Vector3.UP*0.08
			wrist.look_at(main.head.global_position,Vector3.UP,true)
			wrist.text="−10 s      "+("Pause" if ui.player.is_playing() else "Play")+"      +30 s"
			wrist.show()

func gesture():
	aiming=false
	if pinch[0] and pinch[1]:
		var gap=fingers[0].distance_to(fingers[1])
		main.grip_step(2,Vector3.FORWARD,gap,0)
		stretching=true
		return true
	if stretching:
		if pinch[0] or pinch[1]:return true
		stretching=false
		main.grip_step(0,Vector3.FORWARD,0,0)
	if fingers[0]==null and fingers[1]==null:
		edge=false
		return false
	selected=1 if fingers[0]==null or pinch[1] else 0
	var point=fingers[selected]
	if wrist.visible and !selected and wrist.global_position.distance_to(point)<0.17:
		var x=wrist.to_local(point).x
		if pinch[0] and !edge:
			if abs(x)<0.046:ui.toggle_play()
			else:ui.jump(30000 if x>0 else -10000)
		edge=pinch[0]
		return true
	edge=false
	aiming=true
	hand_ray.global_position=point
	var shoulder=main.head.to_global(Vector3(-0.16 if selected else 0.16,-0.23,0))
	hand_ray.look_at(point+shoulder.direction_to(point),main.head.global_basis.y)
	return false

func update(delta):
	mic_badge.visible=social.mic!=null and !opened()
	sample()
	var video=ui.player and ui.playing.get("MediaType")=="Video" and ui.playing.Type!="TvChannel"
	sound.update(main,ui.player if video else null)
	if opened() and is_instance_valid(status_line) and ui.api.settings.get_value("app","discrete",true):status_line.text=sound.describe()
	lounge.update(delta)
	if main.effects.visible:
		var points=[null,null]
		for i in 2:
			var pos=tip(i)
			if pos!=null:points[i]=pos+main.head.global_position.direction_to(pos)*1.5
		main.effects.conduct(points,delta)
	if sleep_time>0:
		sleep_time=maxf(0,sleep_time-delta)
		if !sleep_time:
			sleep_index=0
			if ui.player and ui.player.is_playing():ui.toggle_play()
			ui.visualizing=false
			ui.toast("Sleep timer finished")
	var brightness=clampf(sleep_time/60.0,0.12,1.0) if sleep_time and ui.player and !ui.controls.visible else 1.0
	for node in [main.screen,main.dome]:node.material_override.set_shader_parameter("brightness",brightness)
