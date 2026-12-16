extends SceneTree
func _initialize():run.call_deferred()

func run():
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	var api=scene.api
	var ui=scene.ui
	api.persist=false
	var disk=ui.offline
	disk.root="user://art-test-"+Crypto.new().generate_random_bytes(8).hex_encode()
	DirAccess.make_dir_recursive_absolute(disk.root)
	var dir=ProjectSettings.globalize_path(disk.root)
	var src=ProjectSettings.globalize_path("res://.tools")
	DirAccess.copy_absolute(src.path_join("test.mp4"),dir.path_join("Clip.mp4"))
	DirAccess.copy_absolute(src.path_join("test.m4a"),dir.path_join("Record.m4a"))
	DirAccess.copy_absolute(src.path_join("test.jpg"),dir.path_join("Record.jpg"))
	disk.choose_folder(dir)
	await create_timer(2).timeout
	var covers=ui.body.find_children("OfflineArt","TextureRect",true,false)
	assert(covers.size()==3)
	for cover in covers:assert(cover.texture and cover.texture.get_width()>0)
	assert(!api.token and api.pending.is_empty())
	print("LOCAL COVERS ",covers.size())
	assert(await api.login("http://127.0.0.1:18341","test",""))
	api.can_download=true
	var item={"Id":"movie","Type":"Movie","MediaType":"Video","Name":"Screen test","Container":"mp4","RunTimeTicks":120000000}
	disk.download(item,false)
	assert(await disk.finished)
	await create_timer(0.6).timeout
	var saved=disk.saved()[0]
	var art=saved.Manifest.get_basename()+".art"
	assert(FileAccess.file_exists(art))
	ui.logout()
	api.base="http://127.0.0.1:1"
	api.local_art.cache.clear()
	api.settings.set_value("positions",saved.Id,3500)
	ui.go(["Offline",false],true)
	await create_timer(0.5).timeout
	covers=ui.body.find_children("OfflineArt","TextureRect",true,false)
	assert(covers.size()==2 and covers[0].texture and covers[1].texture)
	disk.toggle_manage()
	assert(disk.managing)
	assert(disk.remove_copy(saved) and !FileAccess.file_exists(art))
	for name in ["Clip.mp4","Record.m4a","Record.jpg"]:DirAccess.remove_absolute(dir.path_join(name))
	DirAccess.remove_absolute(dir)
	print("ARTWORK TEST COMPLETED")
	quit()
