extends SceneTree
var ui
func _initialize(): run.call_deferred()
func snap(file):
	await create_timer(0.45).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		img.resize(960,540)
		img.save_png("res://.tools/"+file+".png")

func run():
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	ui=scene.ui
	var api=scene.api
	api.settings=ConfigFile.new()
	api.persist=false
	api.base=""
	api.username=""
	assert(ui.home_sections({})==ui.Upstream.HOME)
	assert(ui.home_sections({"homesection0":"nextup"}).slice(0,2)==["smalllibrarytiles","nextup"])
	assert(ui.home_sections({"homesection0":"folders"})[0]=="smalllibrarytiles")
	for name in ui.PALETTES:
		ui.palette(name)
		assert(ui.ink!=ui.bg)
	ui.palette("Dark")
	await snap("login")
	ui.vr=true
	ui.show_keys(ui.page.get_children().filter(func(c):return c is LineEdit)[0])
	await snap("keys")
	ui.hide_keys()
	ui.vr=false
	assert(await api.login("http://127.0.0.1:18341","test",""))
	ui.go(["Home"],true)
	await snap("home")
	ui.go(["Movies","/Items?parentId=library",0])
	await snap("movies")
	var item=await api.query("/Items/movie")
	ui.open_item(item,[item])
	await snap("details")
	await ui.toggle(item,"IsFavorite")
	await create_timer(0.3).timeout
	ui.go(["Player",item,10000000])
	await create_timer(2.0).timeout
	assert(ui.player.is_playing())
	print("PLAY ",ui.player.get_time()," / ",ui.player.get_length()," ",ui.player.get_state())
	await snap("video")
	ui.track(0)
	ui.track(2)
	ui.toggle_play()
	await create_timer(0.25).timeout
	ui.seek(500)
	ui.toggle_play()
	await create_timer(0.7).timeout
	assert(ui.player.get_time()>5000)
	print("SEEK ",ui.player.get_time())
	ui.back()
	await create_timer(0.25).timeout
	ui.go(["Settings"],true)
	await snap("settings")
	ui.go(["Search"],true)
	ui.query_text="test"
	ui.go(["Search",0],false,true)
	await snap("search")
	var book={"Id":"book","Name":"Story","Type":"Book","Container":"txt"}
	ui.go(["Read",book])
	await create_timer(0.4).timeout
	assert(ui.reader.text.begins_with("Chapter"))
	ui.go(["Photo",{"Id":"photo","Type":"Photo","Name":"Picture"}])
	await snap("photo")
	ui.go(["Player",{"Id":"audio","Name":"Track","MediaType":"Audio","Type":"Audio"},0])
	await create_timer(1.3).timeout
	assert(ui.player.is_playing())
	ui.stop_media()
	ui.go(["Settings"],true)
	ui.apply_theme("Light")
	await snap("light")
	ui.logout()
	await create_timer(3.1).timeout
	print("TEST COMPLETED")
	quit()