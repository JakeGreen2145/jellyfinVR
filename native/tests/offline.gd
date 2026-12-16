extends SceneTree

func _initialize():run.call_deferred()

func capture(name):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.tools/"+name+".png")

func run():
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	var ui=scene.ui
	var api=scene.api
	var disk=ui.offline
	api.persist=false
	api.device=Crypto.new().generate_random_bytes(16).hex_encode()
	disk.root="user://testing-"+api.device
	DirAccess.make_dir_recursive_absolute(disk.root)
	assert(await api.login(OS.get_environment("JELLYFIN_TEST_URL"),OS.get_environment("JELLYFIN_TEST_USER"),OS.get_environment("JELLYFIN_TEST_PASSWORD")))
	await api.query("/UserViews")
	var list=await api.query("/Items?recursive=true&includeItemTypes=Movie")
	var movie=await api.query("/Items/"+list.Items[0].Id)
	print("test policy ",api.can_download," ",api.can_convert," container ",movie.Container)
	assert(api.can_download and api.can_convert)
	ui.go(["Download",movie])
	api.can_download=false
	disk.download(movie,true)
	assert(!disk.request)
	api.can_download=true
	api.can_convert=false
	disk.download(movie,true)
	assert(!disk.request)
	api.can_convert=true
	ui.notice.queue_free()
	await process_frame
	disk.choose(4,true)
	disk.choose(5,false)
	await capture("quality")
	disk.download(movie,true)
	assert(disk.request)
	assert(await disk.finished)
	assert(disk.saved().size()==1)
	var item=disk.saved()[0]
	if OS.has_environment("EXPORT_TEST_CLIPS"):
		DirAccess.copy_absolute(item.LocalFile,"res://.tools/both.mp4")
	print("TRANSCODE ",ProjectSettings.globalize_path(item.LocalFile))
	disk.download(movie,false)
	assert(await disk.finished)
	assert(disk.saved().size()==2)
	disk.download(movie,false)
	disk.cancel()
	assert(disk.saved().size()==2)
	var count=2
	if OS.has_environment("TEST_SERIES"):
		var series=await api.query("/Items?recursive=true&includeItemTypes=Series")
		var show=series.Items[0]
		var dest=[show.Name,"/Items?parentId="+show.Id,0,"Series"]
		await disk.prepare_show(dest)
		assert(ui.current[0]=="Download" and ui.current[1].Episodes.size()==2)
		disk.choose(3,true)
		disk.choose(0,false)
		disk.download(ui.current[1],true)
		assert(await disk.finished)
		assert(disk.saved().size()==4)
		for entry in disk.saved():
			if "480p" in entry.Quality and OS.has_environment("EXPORT_TEST_CLIPS"):
				DirAccess.copy_absolute(entry.LocalFile,"res://.tools/height.mp4")
		disk.resolution=0
		disk.bitrate=4
		disk.download(movie,true)
		assert(await disk.finished)
		assert(disk.saved().size()==5)
		for entry in disk.saved():
			if "Auto height" in entry.Quality and OS.has_environment("EXPORT_TEST_CLIPS"):
				DirAccess.copy_absolute(entry.LocalFile,"res://.tools/rate.mp4")
		count=5
	await create_timer(0.3).timeout
	ui.logout()
	api.base="http://127.0.0.1:1"
	ui.go(["Offline",false],true)
	assert(!api.token and disk.entries.size()==count)
	await capture("downloads")
	disk.open(item)
	await create_timer(1.5).timeout
	assert(ui.player.is_playing() and ui.player.get_time()>300)
	ui.back()
	assert(ui.current[0]=="Offline")
	disk.choose_folder(ProjectSettings.globalize_path(disk.root))
	assert(disk.entries.size()==count)
	disk.open(disk.entries[0])
	await create_timer(1.5).timeout
	assert(ui.player.is_playing() and ui.player.get_time()>300)
	ui.back()
	assert(disk.remove_copy(item))
	assert(disk.saved().size()==count-1)
	for entry in disk.saved():assert(disk.remove_copy(entry))
	assert(DirAccess.get_files_at(disk.root).is_empty())
	DirAccess.remove_absolute(disk.root)
	assert(api.pending.is_empty())
	await create_timer(0.5).timeout
	print("OFFLINE TEST COMPLETED")
	quit()
