extends SceneTree
func _initialize():run.call_deferred()

func run():
	var scene=load("res://main.tscn").instantiate()
	scene.simulate=true
	root.add_child(scene)
	scene.head.position=Vector3(0,1.6,0)
	await create_timer(0.7).timeout
	assert(scene.pointer.visible)
	assert(scene.last.distance_to(Vector2(800,450))<1)
	var viewport=scene.panel
	var point=Vector2(1050,312)
	scene.last=point
	var motion=InputEventMouseMotion.new()
	motion.position=point
	viewport.push_input(motion,true)
	scene.click(MOUSE_BUTTON_LEFT,true)
	scene.click(MOUSE_BUTTON_LEFT,false)
	await process_frame
	assert(is_instance_valid(scene.ui.keyboard))
	scene.ui.type_key("x")
	assert(scene.ui.field.text.ends_with("x"))
	scene.ui.type_key("Delete")
	scene.ui.type_key("Done")
	assert(!scene.ui.keyboard)
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	img.resize(960,540)
	img.save_png("res://.tools/theater.png")
	scene.grip_step(1,Vector3.FORWARD,0,0.25)
	scene.grip_step(1,Vector3(0.3,0,-1).normalized(),0,0.1)
	assert(scene.screen.position.x>0.5)
	scene.grip_step(2,Vector3.FORWARD,0.4,0.1)
	scene.grip_step(2,Vector3.FORWARD,0.6,0.1)
	assert(is_equal_approx(scene.screen.scale.x,1.5))
	scene.grip_step(0,Vector3.FORWARD,0,0.1)
	scene.recenter()
	await RenderingServer.frame_post_draw
	assert(is_equal_approx(scene.screen.scale.x,1.0))

	var ui=scene.ui
	var row=scene.row
	scene.api.persist=false
	assert(await scene.api.login("http://127.0.0.1:18341","test",""))
	ui.go(["Home"],true)
	await create_timer(0.6).timeout
	var result=await scene.api.query("/Items?recursive=true")
	var entries=result.Items
	var cover=Button.new()
	cover.set_meta("pull_row",["Continue Watching",entries,5])
	scene.begin_pull(cover,scene.anchor+Vector3.FORWARD*0.45)
	assert(!scene.pull_step(scene.anchor+Vector3.FORWARD*0.40))
	assert(scene.pull_step(scene.anchor+Vector3.FORWARD*0.30))
	assert(row.visible and row.center_index==5)
	cover.free()
	row.dismiss()
	ui.row_requested.emit("Continue Watching",entries)
	assert(row.visible and row.cards.size()==7)
	var fixed=row.cards[3].global_position
	scene.head.position.x=0.08
	scene.head.rotation.x=-0.22
	await create_timer(0.5).timeout
	assert(row.cards[3].global_position.is_equal_approx(fixed))
	await capture("shelf")
	row.browse_stick(0.97)
	assert(row.cards[-1].get_meta("index")==entries.size()-1)
	var target=row.cards[3]
	assert(row.point(scene.head.position,scene.head.position.direction_to(target.global_position),0.05))
	row.select_focused()
	await create_timer(0.35).timeout
	assert(row.visible and ui.current[0]=="Details")
	assert(ui.history.size()==1)
	assert(row.point(scene.head.position,scene.head.position.direction_to(row.cards[2].global_position),0.05))
	row.select_focused()
	await create_timer(0.35).timeout
	assert(ui.history.size()==1)
	await capture("compare")
	var movie=await scene.api.query("/Items/movie")
	movie.Chapters=[]
	for i in 10:
		movie.Chapters.append({"Name":"Scene %d"%(i+1),"StartPositionTicks":i*10000000,"ImageTag":"test"})
	ui.go(["Player",movie,0])
	assert(!row.visible)
	await create_timer(1.4).timeout
	assert(ui.player.is_playing())
	ui.cycle_projection()
	await create_timer(0.2).timeout
	assert(scene.dome.visible and !scene.screen.visible)
	await capture("hemisphere")
	ui.cycle_projection()
	ui.cycle_stereo()
	await create_timer(0.2).timeout
	assert(scene.dome.visible and !scene.dome.material_override.get_shader_parameter("hemisphere"))
	assert(scene.dome.material_override.get_shader_parameter("stereo")==1)
	ui.cycle_projection()
	ui.stereo=0
	ui.hide_controls()
	ui.chapters_requested.emit()
	assert(row.visible and row.chapter_mode and ui.player.is_playing())
	await create_timer(0.65).timeout
	await capture("chapters")
	assert(row.point(scene.head.position,scene.head.position.direction_to(row.cards[6].global_position),0.05))
	row.select_focused()
	await create_timer(0.45).timeout
	assert(!row.visible and ui.player.get_time()>=5900)
	ui.playing.Chapters=[]
	scene.toggle_chapters()
	assert(row.items.size()==7 and row.caption_text=="Timeline")
	scene.button("by_button",null)
	assert(!row.visible and ui.player.is_playing())
	ui.stop_media()
	ui.logout()
	await create_timer(0.35).timeout
	print("THEATER TEST COMPLETED")
	quit()

func capture(name):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.tools/"+name+".png")
