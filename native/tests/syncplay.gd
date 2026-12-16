extends SceneTree

func _initialize():run.call_deferred()

func client(guest=false):
	var api=preload("res://server.gd").new()
	root.add_child(api)
	api.persist=false
	api.device=Crypto.new().generate_random_bytes(16).hex_encode()
	var other=guest and OS.has_environment("JELLYFIN_TEST_GUEST")
	var user=OS.get_environment("JELLYFIN_TEST_GUEST" if other else "JELLYFIN_TEST_USER")
	var password=OS.get_environment("JELLYFIN_TEST_GUEST_PASSWORD" if other else "JELLYFIN_TEST_PASSWORD")
	assert(await api.login(OS.get_environment("JELLYFIN_TEST_URL"),user,password))
	await api.query("/UserViews")
	var ui=preload("res://library.gd").new()
	ui.api=api
	root.add_child(ui)
	ui.start(false)
	ui.go(["Home"],true)
	ui.party.debug=true
	return ui

func run():
	var host=await client()
	var guest=await client(true)
	if OS.has_environment("JELLYFIN_TEST_GUEST"):assert(guest.api.uid!=host.api.uid)
	var movies=await host.api.query("/Items?recursive=true&includeItemTypes=Movie")
	assert(movies.Items.size()>0)
	assert(await host.party.connect_group())
	var groups=await guest.api.request("/SyncPlay/List")
	assert(groups.any(func(info):return info.GroupId==host.party.group))
	assert(await guest.party.connect_group(host.party.group))
	host.go(["Player",movies.Items[0],0])
	await create_timer(4).timeout
	print("ready ",host.started," ",guest.started)
	assert(host.started and guest.started)
	if !host.player.is_playing():host.toggle_play()
	await create_timer(2).timeout
	print("positions ",host.player.get_time()," ",guest.player.get_time())
	assert(host.player.is_playing() and guest.player.is_playing())
	assert(guest.party_badge.visible and guest.party.title==host.party.title)
	guest.controls.show()
	guest.idle=0
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.tools/syncplay.png")
	guest.toggle_play()
	await create_timer(1.4).timeout
	assert(!host.player.is_playing() and !guest.player.is_playing())
	host.seek_ms(12000)
	await create_timer(1.6).timeout
	print("seek ",host.player.get_time()," ",guest.player.get_time())
	assert(host.party.expected_ms==12000 and guest.party.expected_ms==12000)
	guest.toggle_play()
	await create_timer(2.2).timeout
	assert(host.player.is_playing() and guest.player.is_playing())
	print("resumed ",host.player.get_time()," ",guest.player.get_time())
	assert(host.player.get_time()>12500 and abs(host.player.get_time()-guest.player.get_time())<700)
	guest.party.leave()
	await create_timer(0.5).timeout
	assert(!guest.party.group and host.party.group)
	guest.go(["Home"],true)
	assert(await guest.party.connect_group(host.party.group))
	await create_timer(3).timeout
	print("late join ",host.player.get_time()," ",guest.player.get_time())
	assert(host.player.is_playing() and guest.player.is_playing())
	assert(abs(host.player.get_time()-guest.player.get_time())<700)
	host.logout()
	guest.logout()
	await create_timer(1.5).timeout
	print("SYNCPLAY TEST COMPLETED")
	quit()
