extends SceneTree

func _initialize():run.call_deferred()

func capture(name):
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.tools/"+name+".png")

func run():
	var scene=load("res://main.tscn").instantiate()
	scene.simulate=true
	root.add_child(scene)
	var ui=scene.ui
	var row=scene.row
	var room=scene.room
	var api=scene.api
	api.persist=false
	scene.head.position=Vector3(0,1.6,0)
	await create_timer(0.6).timeout
	assert(await api.login("http://127.0.0.1:18341","test",""))
	ui.go(["Home"],true)
	var items=(await api.query("/Items?recursive=true")).Items
	await create_timer(0.6).timeout
	for key in room.NAMES:
		scene.choose_room(key)
		assert(room.mode==key and (room.get_child_count()==0)==(key=="Void"))
		if key!="Void":
			var material=room.materials.panorama
			assert(material.get_shader_parameter("photograph").get_width()>=4096)
			assert(material.get_shader_parameter("relief").get_size()==Vector2(512,256))
		scene.head.rotation.y=1.96 if key=="Cinema" else 0.72
		await capture(key.replace(" ",""))
	scene.head.rotation.y=0
	scene.choose_room("Living room")
	ui.store_shelf([])
	row.browse("Movies",items)
	for i in 5:
		row.focus_index=i
		assert(row.grab())
	assert(ui.saved_shelf().size()==5)
	row.open_personal()
	assert(row.personal)
	row.focus_index=0
	assert(row.grab())
	row.drag(scene.anchor,scene.anchor.direction_to(row.cards[3].global_position))
	row.drop()
	assert(ui.saved_shelf()[3].Id==items[0].Id)
	api.uid="other"
	assert(ui.saved_shelf().is_empty())
	api.uid="local"
	row.open_personal()
	scene.head.rotation.x=-0.19
	await capture("watchlist")
	ui.shelve(items[0],true)
	assert(ui.saved_shelf().size()==4)
	row.dismiss()
	scene.head.rotation.x=0
	var photos=items.duplicate(true)
	for item in photos:item.Type="Photo"
	ui.queue=photos
	ui.go(["Photo",photos[3]])
	ui.gallery_requested.emit(3)
	await capture("gallery")
	assert(room.frames.size()==7 and !scene.screen.visible)
	assert(room.photo_hit(scene.anchor,Vector3.FORWARD)==3)
	assert(room.frames[3].get_child(4).visible)
	scene.head.position.x=0.45
	scene.step_gallery(1)
	assert(scene.gallery_index==4)
	scene.step_gallery(3)
	assert(scene.gallery_index==7)
	scene.button("by_button",null)
	assert(room.mode=="Living room" and scene.screen.visible)
	scene.head.position.x=0
	ui.go(["Read",{"Id":"book","Type":"Book","Name":"A journey","Container":"txt"}])
	await create_timer(0.6).timeout
	assert(ui.pages.size()>1)
	ui.hold_requested.emit()
	assert(scene.book_held and ui.handheld and is_instance_valid(ui.leaf))
	scene.place_book(Vector3(0.2,1.4,-0.55))
	assert(scene.screen.position.is_equal_approx(Vector3(0.2,1.4,-0.55)))
	scene.head.rotation.x=-0.16
	await capture("reader")
	scene.mode_input(scene.head,false,Vector2.RIGHT)
	assert(ui.page_number==1)
	scene.mode_input(scene.head,false,Vector2.ZERO)
	scene.mode_input(scene.head,false,Vector2.LEFT)
	assert(ui.page_number==0)
	scene.button("by_button",null)
	assert(!scene.book_held and !ui.handheld)
	ui.go(["Home"],true)
	var albums=items.duplicate(true)
	for album in albums:
		album.Type="MusicAlbum"
		album.IsFolder=true
	row.browse("Albums",albums)
	assert(row.sleeves)
	row.focus_index=0
	row.select_focused()
	assert(ui.current[3]=="MusicAlbum")
	await create_timer(0.4).timeout
	var tracks=items.duplicate(true)
	for item in tracks:
		item.Type="Audio"
		item.MediaType="Audio"
		item.Artists=["Voyager"]
	row.browse("Records",tracks)
	assert(row.sleeves and row.cards[0].mesh.size.x==row.cards[0].mesh.size.y)
	row.focus_index=1
	row.select_focused()
	await create_timer(1.2).timeout
	assert(ui.player.is_playing() and ui.playing.Id==tracks[1].Id)
	assert(ui.player.get_time()>300 and ui.player.get_time()<3000)
	print("Audio-only position ",ui.player.get_time())
	ui.deck_requested.emit()
	assert(scene.deck and row.visible and is_instance_valid(ui.mixer_pause))
	await capture("music")
	ui.mixer_pause.pressed.emit()
	await create_timer(0.4).timeout
	assert(!ui.player.is_playing())
	ui.mixer_pause.pressed.emit()
	row.focus_index=2
	row.select_focused()
	await create_timer(1.1).timeout
	assert(ui.playing.Id==tracks[2].Id and ui.player.is_playing() and scene.deck)
	assert(ui.player.get_time()>250)
	ui.logout()
	await create_timer(0.5).timeout
	print("SPACES TEST COMPLETED")
	quit()
