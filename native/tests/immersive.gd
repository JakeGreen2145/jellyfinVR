extends SceneTree
func _initialize():run.call_deferred()

func capture(name):
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	img.save_png("res://.tools/"+name+".png")
	return img

func run():
	var scene=load("res://main.tscn").instantiate()
	scene.simulate=true
	root.add_child(scene)
	scene.head.position=Vector3(0,1.6,0)
	await create_timer(0.6).timeout
	var api=scene.api
	api.persist=false
	var ui=scene.ui
	var folder=ProjectSettings.globalize_path("res://.tools")
	var disk=ui.offline
	ui.go(["Offline",false],true)
	scene.choose_room("Cinema")
	api.save("spill",true)
	var clip=disk.item_for(folder.path_join("test.mp4"))
	disk.open(clip)
	await create_timer(1.3).timeout
	assert(ui.player.is_playing())
	assert(!ui.controls.get_node("Projection").visible)
	ui.controls.get_node("Picture").pressed.emit()
	assert(ui.controls.get_node("Strength").visible)
	ui.hide_controls()
	assert(!ui.controls.get_node("Options").visible)
	await create_timer(0.3).timeout
	ui.toggle_play()
	ui.hide_controls()
	await create_timer(0.35).timeout
	assert(!ui.player.is_playing())
	scene.head.rotation.y=0.59
	var on=await capture("reactive")
	api.save("spill",false)
	await create_timer(0.15).timeout
	var off=await capture("unlit")
	assert(on.get_pixel(40,240)!=off.get_pixel(40,240) and !ui.controls.visible)
	scene.head.rotation.y=0
	ui.convert_stereo()
	await create_timer(0.45).timeout
	assert(scene.depth.render_target_update_mode==SubViewport.UPDATE_ALWAYS)
	var depth=scene.depth.get_texture().get_image()
	depth.save_png("res://.tools/depth.png")
	var low=1.0
	var high=0.0
	for x in range(0,192,4):
		for y in range(0,108,4):
			low=minf(low,depth.get_pixel(x,y).r)
			high=maxf(high,depth.get_pixel(x,y).r)
	print("Depth range ",low," ",high)
	assert(high-low>0.15)
	scene.screen.material_override.set_shader_parameter("preview_eye",0)
	await create_timer(0.1).timeout
	var left=await capture("left")
	scene.screen.material_override.set_shader_parameter("preview_eye",1)
	await create_timer(0.1).timeout
	var right=await capture("right")
	var changed=0
	for x in range(0,left.get_width(),3):
		for y in range(0,left.get_height(),3):
			if left.get_pixel(x,y)!=right.get_pixel(x,y):changed+=1
	print("Stereo sample differences ",changed)
	assert(changed>200)
	ui.toggle_play()
	ui.hide_controls()
	var start=Time.get_ticks_msec()
	for i in 90:await RenderingServer.frame_post_draw
	print("Stereo playback, 90 frames in ",Time.get_ticks_msec()-start," ms")
	ui.adjust_depth()
	ui.convert_stereo()
	await create_timer(0.1).timeout
	assert(scene.depth.render_target_update_mode==SubViewport.UPDATE_DISABLED)
	ui.back()
	disk.open(disk.item_for(folder.path_join("test.m4a")))
	await create_timer(1.3).timeout
	assert(ui.player.is_playing())
	ui.visualizer_mode=0
	ui.visualize()
	await create_timer(1.2).timeout
	assert(scene.effects.visible and !scene.screen.visible)
	print("Music levels ",scene.effects.energy)
	await capture("visualizer")
	assert(scene.effects.energy.x>0.02)
	for i in ui.VISUALIZERS.size():
		if i==1:
			scene.button("by_button",null)
			ui.controls.get_node("World").pressed.emit()
			assert(ui.controls.get_node("Worlds").visible)
			ui.choose_visualizer(i)
		elif i:scene.button("primary_click",null)
		await create_timer(0.35).timeout
		assert(scene.effects.active==i and scene.effects.visible and scene.effects.energy.x>0.02)
		var fixed=scene.effects.global_transform
		var front=await capture("world"+str(i))
		scene.head.position.x=0.35
		scene.head.rotation.y=PI
		await create_timer(0.16).timeout
		assert(scene.effects.global_transform.is_equal_approx(fixed))
		var rear=await capture("rear"+str(i))
		var lit=0
		var highlights=0
		for x in range(0,rear.get_width(),8):
			for y in range(0,rear.get_height(),8):
				if rear.get_pixel(x,y).get_luminance()>0.08:lit+=1
				if front.get_pixel(x,y).get_luminance()>0.55:highlights+=1
		print(ui.VISUALIZERS[i]," rear samples ",lit)
		assert(lit>30 and highlights>30 and front.get_data()!=rear.get_data())
		scene.head.position.x=0
		scene.head.rotation.y=0
	assert(api.settings.get_value("app","visualizer",0)==3)
	ui.toggle_play()
	await create_timer(0.75).timeout
	assert(scene.effects.energy.length()<0.03)
	scene.button("by_button",null)
	await create_timer(0.2).timeout
	assert(scene.screen.visible and !scene.effects.visible and ui.controls.visible)
	ui.back()
	await create_timer(0.6).timeout
	print("IMMERSIVE TEST COMPLETED")
	quit()
