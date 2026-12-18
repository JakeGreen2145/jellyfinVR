extends SceneTree
func _initialize():run.call_deferred()
func run():
	var main=load("res://main.tscn").instantiate()
	main.simulate=true
	root.add_child(main)
	main.head.position=Vector3(0,1.6,0)
	var api=main.api
	api.persist=false
	api.save("discrete",true)
	var ui=main.ui
	var clip=ui.offline.item_for(ProjectSettings.globalize_path("res://.tools/center.mkv"))
	var effect=AudioEffectCapture.new()
	AudioServer.add_bus_effect(0,effect)
	ui.go(["Player",clip,0])
	await create_timer(1.2).timeout
	assert(ui.player.decoded_channels()==6)
	ui.hide_controls()
	for angle in [0.0,1.57,-1.57]:
		main.head.rotation.y=angle
		await create_timer(0.35).timeout
		effect.clear_buffer()
		await create_timer(0.07).timeout
		var samples=effect.get_buffer(effect.get_frames_available())
		var power=Vector2.ZERO
		for frame in samples:power+=frame*frame
		print("tone at yaw ",angle," energy ",power)
		assert(power.length()>0)
		if angle>0:assert(power.y>2*power.x)
		elif angle<0:assert(power.x>2*power.y)
		else:assert(abs(power.x-power.y)<power.length()*0.15)
	main.head.rotation.y=0
	for count in [6,8]:
		var video=ui.offline.item_for(ProjectSettings.globalize_path("res://.tools/discrete%d.mkv"%count))
		ui.go(["Player",video,0])
		var order=[]
		for step in 108:
			await create_timer(0.05).timeout
			var peaks=ui.player.channel_peaks()
			for i in 8:
				if peaks[i]>0.006 and (order.is_empty() or order.back()!=i):order.append(i)
			if order.size()>=count:break
		print("Decoded ",ui.player.decoded_channels()," channels, routing ",order)
		assert(ui.player.decoded_channels()==count)
		assert(order==([0,1,6,7,2,3] if count==6 else [0,1,6,7,4,5,2,3]))
	var song=ui.offline.item_for(ProjectSettings.globalize_path("res://.tools/test.m4a"))
	ui.go(["Player",song,0])
	ui.visualize()
	var hand=XRHandTracker.new()
	hand.name="/user/hand_tracker/right"
	hand.has_tracking_data=true
	hand.hand_tracking_source=XRHandTracker.HAND_TRACKING_SOURCE_UNOBSTRUCTED
	for j in [XRHandTracker.HAND_JOINT_PALM,XRHandTracker.HAND_JOINT_WRIST,XRHandTracker.HAND_JOINT_THUMB_TIP,XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP]:
		hand.set_hand_joint_flags(j,XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID)
		hand.set_hand_joint_transform(j,Transform3D(Basis.IDENTITY,Vector3(0.16,1.37,-0.5)))
	XRServer.add_tracker(hand)
	for i in 4:
		ui.choose_visualizer(i)
		await create_timer(0.4).timeout
		for k in 34:
			var angle=k*0.11
			hand.set_hand_joint_transform(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP,Transform3D(Basis.IDENTITY,Vector3(0.3*cos(angle),1.6+0.16*sin(angle*2),-0.55)))
			await process_frame
		assert(main.effects.materials.back().get_shader_parameter("wand_a").w==1 and main.effects.trails[0].mesh.get_surface_count()==1)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.tools/bend7"+str(i)+".png")
	XRServer.remove_tracker(hand)
	ui.shutdown()
	await create_timer(0.4).timeout
	print("CONDUCT TEST COMPLETED")
	quit()
