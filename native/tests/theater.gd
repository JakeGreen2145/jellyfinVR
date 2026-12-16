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
	print("THEATER TEST COMPLETED")
	quit()