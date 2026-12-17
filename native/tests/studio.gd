extends SceneTree
func _initialize():run.call_deferred()

func run():
	var main=load("res://main.tscn").instantiate()
	main.simulate=true
	root.add_child(main)
	main.head.position=Vector3(0,1.6,0)
	var s=main.studio
	var ui=main.ui
	var api=main.api
	api.persist=false
	api.base="http://127.0.0.1:18341"
	api.uid="local"
	api.token="test"
	await create_timer(0.35).timeout
	ui.go(["Settings"],true)
	s.menu()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.tools/studio7.png")
	s.toggle_mixed()
	await create_timer(0.08).timeout
	assert(s.mixed and !main.room.visible and main.screen.visible)
	s.save_wall()
	var saved=main.screen.transform
	s.ceiling()
	assert(main.screen.global_basis.z.is_equal_approx(Vector3.DOWN))
	s.restore_wall()
	assert(main.screen.transform.is_equal_approx(saved))
	s.toggle_mixed()
	main.head.rotation.z=0.45
	s.align(true)
	assert(main.screen.global_basis.is_equal_approx(main.head.global_basis))
	main.head.rotation.z=0
	s.align(false)
	await create_timer(0.08).timeout
	print("Placement passed")
	var hand=XRHandTracker.new()
	hand.name="/user/hand_tracker/right"
	hand.has_tracking_data=true
	hand.hand_tracking_source=XRHandTracker.HAND_TRACKING_SOURCE_UNOBSTRUCTED
	for j in [0,1,5,10]:
		hand.set_hand_joint_flags(j,XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID)
		hand.set_hand_joint_transform(j,Transform3D(Basis.IDENTITY,Vector3(0.16,1.37,-0.5)))
	XRServer.add_tracker(hand)
	s.sample()
	assert(s.pinch[0])
	XRServer.remove_tracker(hand)
	s.hand_sample(1,Vector3(-0.2,1.4,-0.5),Vector3(-0.2,1.4,-0.5))
	assert(s.gesture())
	s.fingers[1].x=-0.38
	assert(s.gesture() and main.screen.scale.x>1.3)
	s.sample()
	s.gesture()
	main.recenter()
	print("Tracking passed")
	var pack=await s.Packs.download(s,api.base+"/afterglow")
	assert(pack and s.Packs.valid(pack))
	s.select_pack(pack)
	assert(main.room.get_child_count()>15 and main.effects.tempo==0.72)
	var bad=pack.duplicate(true)
	bad.furniture[0][1]=500
	assert(!s.Packs.valid(bad))
	s.select_pack({})
	print("Pack passed")
	var detect=preload("res://projection.gd")
	assert(detect.detect({"Name":"beach_VR180_SBS"})==Vector2i(1,1))
	assert(detect.detect({"Name":"trip.360","Video3DFormat":"HalfTopAndBottom"})==Vector2i(2,2))
	assert(detect.detect({"Name":"Film 1980"})==Vector2i.ZERO)
	var meta=FileAccess.open("user://layout-test.mp4",FileAccess.WRITE)
	meta.big_endian=true
	meta.store_32(13)
	meta.store_buffer("st3d".to_ascii_buffer())
	meta.store_32(0)
	meta.store_8(1)
	meta.store_32(28)
	meta.store_buffer("equi".to_ascii_buffer())
	meta.store_64(0)
	meta.store_32(0)
	meta.store_32(1073741824)
	meta.store_32(1073741824)
	meta.close()
	assert(detect.detect({"Name":"Ocean"},"user://layout-test.mp4")==Vector2i(1,2))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://layout-test.mp4"))
	var clip=ui.offline.item_for(ProjectSettings.globalize_path("res://.tools/test.mp4"))
	clip.Name="Trip VR180 SBS"
	api.save("surround",1)
	ui.go(["Player",clip,0])
	await create_timer(1.25).timeout
	ui.hide_controls()
	await create_timer(0.3).timeout
	assert(main.dome.visible and ui.stereo==1 and s.sound.speakers.size()==6)
	var decoded=s.sound.mix(PackedVector2Array([Vector2.ONE,Vector2(1,-1)]))
	assert(decoded[2][0].x>decoded[1][0].x and decoded[4][1].x>0)
	api.save("surround",2)
	await create_timer(0.25).timeout
	assert(s.sound.speakers.size()==8 and s.sound.capture.get_pushed_frames()>0)
	assert(s.sound.speakers[2].global_position.is_equal_approx(main.screen.global_position))
	s.wrist.show()
	s.wrist.global_position=Vector3(0,1.37,-0.4)
	s.hand_sample(0,s.wrist.global_position,s.wrist.global_position)
	assert(s.gesture())
	await create_timer(0.3).timeout
	assert(!ui.player.is_playing())
	ui.toggle_play()
	ui.hide_controls()
	await create_timer(0.2).timeout
	s.sleep_time=22
	await create_timer(0.12).timeout
	assert(main.dome.material_override.get_shader_parameter("brightness")<0.5)
	s.sleep_time=0.05
	await create_timer(0.5).timeout
	assert(!ui.player.is_playing())
	print("Audio, panorama and timer passed")
	var audio=ui.offline.item_for(ProjectSettings.globalize_path("res://.tools/test.m4a"))
	ui.go(["Player",audio,0])
	ui.visualize()
	await create_timer(0.5).timeout
	main.effects.conduct([Vector3(0,1,-2),null],0.01)
	main.effects.conduct([Vector3(0.1,1,-2),null],0.01)
	assert(main.effects.trails[0].mesh.get_surface_count()==1)
	assert(main.effects.materials.back().get_shader_parameter("wand_a").w==1)
	print("Trails passed")
	var channel={"Id":"channel","Name":"Sports","MediaType":"Video","Type":"TvChannel"}
	ui.go(["Player",channel,0])
	await create_timer(0.8).timeout
	await s.lounge.add_channel({"Id":"two","Name":"Two"})
	await s.lounge.add_channel({"Id":"three","Name":"Three"})
	await create_timer(1.2).timeout
	assert(s.lounge.screens.size()==2 and ui.player.is_playing())
	for data in s.lounge.screens:assert(data.player.is_playing() and data.panel.material_override.albedo_texture)
	main.head.rotation.y=1.18
	await create_timer(0.65).timeout
	assert(s.lounge.focus==0 and ui.player.get_volume_db()<-50)
	var previous=s.lounge.volume
	ui.volume()
	assert(s.lounge.volume!=previous and ui.player.get_volume_db()<-50)
	s.lounge.moving=s.lounge.screens[1].panel
	s.lounge.aim(main.head,true)
	assert(!s.lounge.moving)
	ui.go(["Settings"],true)
	assert(s.lounge.screens.is_empty())
	print("Lounge passed")
	main.head.rotation.y=0
	var host=s.social
	var second=load("res://main.tscn").instantiate()
	second.simulate=true
	root.add_child(second)
	second.api.persist=false
	second.api.base=api.base
	second.api.uid="local"
	second.api.token="test"
	second.ui.go(["Settings"],true)
	var guest=second.studio.social
	assert(host.host())
	assert(guest.join("127.0.0.1",host.invite.left(20)+"00000000000000000000"))
	await create_timer(1.0).timeout
	assert(!host.seats and !guest.seats)
	assert(guest.join("127.0.0.1",host.invite))
	await create_timer(1.5).timeout
	assert(host.seats and guest.seats)
	host.gesture=1.4
	var samples=PackedVector2Array()
	samples.resize(960)
	samples.fill(Vector2.ONE*0.001)
	host.transmit(samples,48000)
	await create_timer(0.45).timeout
	assert(guest.voice_packets>0 and guest.seats[0].limbs[1].position.y>0)
	var movie={"Name":"Shared film","Type":"Movie","MediaType":"Video","Id":"1234567890abcdef1234567890abcdef"}
	ui.go(["Player",movie,0])
	await create_timer(2.8).timeout
	assert(second.ui.playing.get("Id")==movie.Id and second.ui.player.is_playing())
	ui.toggle_play()
	await create_timer(1.4).timeout
	assert(!second.ui.player.is_playing())
	second.ui.shutdown()
	guest.leave()
	host.leave()
	ui.shutdown()
	await create_timer(0.4).timeout
	print("STUDIO TEST COMPLETED")
	quit()
