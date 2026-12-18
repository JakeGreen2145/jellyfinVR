extends "res://widgets.gd"

var party=preload("res://syncplay.gd").new()
var studio
var party_badge
var auto_next=false

func refresh_party():
	if is_instance_valid(party_badge):
		party_badge.visible=!party.group.is_empty()
		party_badge.text=party.title+"  ·  "+str(party.participants.size())+"  ·  Leave"

func leave_party():
	party.leave()
	toast("Left SyncPlay")

func seek_ms(ms):
	if party.group and player:party.post("Seek",{"PositionTicks":maxi(0,int(ms))*10000})
	elif player and player.is_seekable():player.set_time(int(ms),false)

var queue=[]
var player
var playing={}
var controls
var timeline
var timestamp
var mixer
var mixer_pause

func show_mixer(enable):
	if is_instance_valid(mixer):mixer.queue_free()
	if !enable:
		controls.show()
		return
	controls.hide()
	mixer=box(page,0,0,1600,900,bg)
	ui_mixer_contents()

func ui_mixer_contents():
	var art=pic(mixer,62,62,596,596)
	api.art(art,playing,720)
	label(mixer,"NOW PLAYING",739,86,750,66,37,accent,true)
	label(mixer,playing.Name,731,165,815,178,70,ink,true,true)
	label(mixer,", ".join(playing.get("Artists",[])),737,352,760,85,44,muted)
	button(mixer,"Previous",735,500,230,130,advance.bind(-1),false,false,38)
	mixer_pause=button(mixer,"Pause",978,500,302,130,toggle_play,true,false,46)
	button(mixer,"Next",1294,500,222,130,advance.bind(1),false,false,38)
	button(mixer,"Full player",62,713,392,122,func():emit_signal("deck_requested"),false,false,37)
	button(mixer,"Volume",471,713,334,122,volume,false,false,37)
	button(mixer,"−10 s",821,713,310,122,jump.bind(-10000),false,false,37)
	button(mixer,"+30 s",1147,713,369,122,jump.bind(30000),false,false,37)

var pause_button
var last_report=0.0
var idle=0.0
var session_id=""
var source_id=""
var live_id=""
var started=false
var transcode=false
var resume_ms=0
var stereo=0
var visualizing=false
var visualizer_mode=0
const VISUALIZERS=preload("res://visualizer.gd").MODES
var depth_amount=0.014
var projection=0
var archive
var pages=[]
var page_number=0
var reader
signal leaf_turned(step)
var handheld=false
var leaf
var binding
var hold_button

func set_book_layout(enabled):
	handheld=enabled
	if is_instance_valid(hold_button):hold_button.text="Put down" if enabled else "Hold book"
	page.add_theme_stylebox_override("panel",style(Color("eee4cf") if enabled else bg,0))
	turn_page(0)

var page_counter
var slideshow=false
var slide_timer=0.0

func back(): pass
func go(_dest,_root=false,_replace=false): pass

func playback_info(id,profile={}):
	if !profile:profile={"Name":"Jellyfin VR lounge","MaxStreamingBitrate":3000000,"TranscodingProfiles":[{"Container":"ts","Type":"Video","VideoCodec":"h264","AudioCodec":"aac","Protocol":"hls","Context":"Streaming","MaxAudioChannels":"2","MinSegments":2,"BreakOnNonKeyFrames":true}]}
	return await api.request("/Items/"+id+"/PlaybackInfo?userId="+api.uid,HTTPClient.METHOD_POST,{"UserId":api.uid,"DeviceProfile":profile,"EnableDirectPlay":false,"EnableDirectStream":false,"EnableTranscoding":true,"AutoOpenLiveStream":true,"MaxStreamingBitrate":profile.MaxStreamingBitrate})

func play_item(item,ticks,convert=false):
	playing=item
	transcode=convert
	session_id=Crypto.new().generate_random_bytes(16).hex_encode()
	source_id=item.Id
	var audio=item.get("MediaType")=="Audio"
	stereo=0
	projection=0
	if vr and !audio:
		var layout=preload("res://projection.gd").detect(item,api.local_path(item))
		projection=layout.x
		stereo=layout.y
	var live=item.Type=="TvChannel"
	var g=generation
	box(page,0,0,1600,900,Color.BLACK)
	var status=label(page,"Opening stream…",300,400,1000,72,29,Color.WHITE)
	status.horizontal_alignment=1
	if audio:
		api.art(pic(page,0,0,1600,900),item,1280)
		box(page,0,0,1600,900,Color(0,0,0,0.81))
		api.art(pic(page,580,102,440,440,true),item,720)
		label(page,item.Name,100,560,1400,68,40,Color.WHITE,true).horizontal_alignment=1
		label(page,", ".join(item.get("Artists",[])),100,628,1400,52,25,Color.LIGHT_GRAY).horizontal_alignment=1
	auto_next=audio or item.Type=="Episode"
	player=put(page,VLCMediaPlayer.new(),0,0,1600,900)
	if vr and !audio and !live:studio.sound.update(studio.main,player)
	if vr and audio:player.bus=&"JellyfinFX"
	player.set_autoplay(false)
	player.set_stretch_mode(TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	player.playing.connect(on_playing.bind(g,status))
	player.error.connect(on_error.bind(g))
	player.stopped.connect(on_end.bind(g))
	controls=put(page,Control.new(),0,0,1600,900)
	wash(controls,0,0,1600,270,Color(0,0,0,0.92),Color.TRANSPARENT,true)
	button(controls,"‹ Back",32,15,130,59,back)
	label(controls,item.Name,191,15,430 if vr else 650,59,27,Color.WHITE,true)
	var auto_btn=button(controls,"Auto-next on" if auto_next else "Auto-next off",851,15,222,59,toggle_auto)
	auto_btn.name="Auto"
	if vr and !live:
		button(controls,"Chapters",629,15,200,59,func():emit_signal("chapters_requested"))
	if vr and audio:
		visualizer_mode=clampi(api.settings.get_value("app","visualizer",0),0,VISUALIZERS.size()-1)
		button(controls,"Visualizer",47,107,241,62,visualize)
		var modes=box(controls,47,180,415,418,Color(bg,0.96),18)
		modes.name="Worlds"
		label(modes,"Choose a world",24,12,370,56,25,ink,true)
		for i in VISUALIZERS.size():
			button(modes,VISUALIZERS[i],20,78+i*68,375,58,choose_visualizer.bind(i))
		label(modes,"Click the stick to switch while listening",22,354,370,42,18,muted)
		modes.hide()
		var selector=button(controls,VISUALIZERS[visualizer_mode]+"  ›",303,107,320,62,func():modes.visible=!modes.visible)
		selector.name="World"
		button(controls,"Music deck",1090,15,215,59,func():emit_signal("deck_requested"))
	if vr and !audio:
		button(controls,"Picture",1090,15,215,59,toggle_picture).name="Picture"
		box(controls,986,91,319,362,Color(bg,0.97),26).name="Options"
		label(controls,"Projection & depth",1014,107,276,46,23,ink,true).name="LensTitle"
		button(controls,["Flat screen","180°","360°"][projection],1006,166,279,59,cycle_projection).name="Projection"
		button(controls,["2D","Side by side","Top / bottom"][stereo],1006,237,279,59,cycle_stereo).name="Stereo"
		button(controls,"2D to 3D",1006,308,279,59,convert_stereo).name="Convert"
		button(controls,"Depth  "+depth_label(),1006,379,279,59,adjust_depth).name="Strength"
		toggle_picture()
	button(controls,"Hide controls",1325,15,228,59,hide_controls)
	party_badge=button(controls,"",34,200 if audio else 101,510,62,leave_party)
	refresh_party()
	wash(controls,0,559,1600,341,Color.TRANSPARENT,Color(0,0,0,0.98),true)
	box(controls,28,708,1544,171,Color(bg,0.9),27)
	timeline=put(controls,HSlider.new(),52,727,1220,42)
	timeline.mouse_filter=MOUSE_FILTER_STOP
	timeline.max_value=1000
	timeline.add_theme_stylebox_override("grabber_area",style(accent,5))
	timeline.value_changed.connect(seek)
	timestamp=label(controls,"",1290,721,285,54,22,ink)
	pause_button=button(controls,"Pause",305,789,176,70,toggle_play,true)
	round_button(controls,"Previous",62,789,70,advance.bind(-1))
	button(controls,"−10 s",148,789,141,70,jump.bind(-10000))
	button(controls,"+30 s",497,789,141,70,jump.bind(30000))
	round_button(controls,"Next",654,789,70,advance.bind(1))
	if vr:button(controls,"Studio",746,789,154,70,studio.menu,false,true)
	button(controls,"Audio",915,789,139,70,track.bind(0),false,true)
	button(controls,"Subtitles",1069,789,175,70,track.bind(2),false,true)
	button(controls,"Speed",1259,789,134,70,speed,false,true)
	button(controls,"Volume",1408,789,149,70,volume,false,true)
	idle=0
	last_report=0
	var sources=item.get("MediaSources",[])
	if sources: source_id=sources[0].get("Id",item.Id)
	var path=("/Audio/" if audio else "/Videos/")+item.Id+"/stream?static=true&mediaSourceId="+source_id
	if convert or live:
		var profile={"Name":"Jellyfin VR","MaxStreamingBitrate":6000000,"TranscodingProfiles":[{"Container":"ts","Type":"Video","VideoCodec":"h264","AudioCodec":"aac","Protocol":"hls","Context":"Streaming","MaxAudioChannels":"8" if vr and !live else "2","MinSegments":2,"BreakOnNonKeyFrames":true}]}
		var info=await playback_info(item.Id,profile)
		if g!=generation:return
		if !info or !info.get("MediaSources",[]) or !info.MediaSources[0].get("TranscodingUrl"):
			on_error(g)
			return
		var src=info.MediaSources[0]
		source_id=src.Id
		live_id=src.get("LiveStreamId","")
		session_id=info.get("PlaySessionId",session_id)
		path=src.TranscodingUrl
		if !path.begins_with("/"):
			on_error(g)
			return
		transcode=true
	var local=api.local_path(item)
	var media
	if local:
		media=VLCMedia.load_from_file(ProjectSettings.globalize_path(local))
	else:
		var url=api.base+path if "api_key=" in path else api.stream(path)
		media=VLCMedia.load_from_mrl(url)
	if !media:
		on_error(g)
		return
	# The bundled VLC MP4 demuxer can deliver an entire audio-only M4A to
	# the audio callbacks before the playback clock advances. Let avformat
	# pace audio, with automatic detection for formats it cannot open.
	if audio:media.add_option(":demux=avformat,any")
	resume_ms=int(ticks/10000.0)
	if !local and !transcode:
		for stream in item.get("MediaStreams",[]):
			if stream.get("IsExternal",false) and stream.Type=="Subtitle" and stream.get("IsTextSubtitleStream",false):
				var sub=api.stream("/Videos/%s/%s/Subtitles/%d/Stream.srt"%[item.Id,source_id,stream.Index])
				media.add_subtitle(VLCSubtitle.load_from_mrl(sub),false)
	player.set_media(media)
	player.play()

func toggle_auto():
	auto_next=!auto_next
	controls.get_node("Auto").text="Auto-next on" if auto_next else "Auto-next off"

func on_playing(g,status):
	if g!=generation or !player:return
	status.hide()
	if !started:
		started=true
		if resume_ms>0:player.set_time(resume_ms,false)
		report("")
		if party.group:party.ready_to_play(resume_ms)
	pause_button.text="Pause"

func on_error(g):
	if g!=generation or !player:return
	visualizing=false
	controls.show()
	toast("Playback failed. Check server permissions, codecs and network access.")

func on_end(g):
	if g!=generation or !player or !started:return
	if !auto_next or !advance(1,true):back()

func advance(delta,automatic=false):
	if party.group and player:return false
	for i in queue.size():
		if queue[i].Id!=playing.Id:continue
		if i+delta<0 or i+delta>=queue.size():break
		var next=queue[i+delta]
		if next.Type=="Photo":
			go(["Photo",next],false,true)
		else:
			var continuous=auto_next
			var keep_visualizer=visualizing and next.get("MediaType")=="Audio"
			go(["Player",next,0],false,true)
			auto_next=continuous
			if keep_visualizer:visualize()
			controls.get_node("Auto").text="Auto-next on" if auto_next else "Auto-next off"
		return true
	if !automatic:toast("End of queue")
	return false

func next_visualizer():
	choose_visualizer((visualizer_mode+1)%VISUALIZERS.size())

func choose_visualizer(index):
	visualizer_mode=index
	controls.get_node("Worlds").hide()
	api.save("visualizer",visualizer_mode)
	controls.get_node("World").text=VISUALIZERS[visualizer_mode]+"  ›"

	if !visualizing:visualize()

func visualize():
	controls.get_node("Worlds").hide()
	visualizing=true
	hide_controls()

func depth_label():
	return "Low" if depth_amount<0.01 else ("High" if depth_amount>0.02 else "Medium")

func adjust_depth():
	depth_amount=0.014 if depth_amount<0.01 else (0.024 if depth_amount<0.02 else 0.007)
	controls.get_node("Strength").text="Depth  "+depth_label()

func convert_stereo():
	projection=0
	stereo=0 if stereo==3 else 3
	controls.get_node("Stereo").text="2D"
	controls.get_node("Convert").text="Disable 3D" if stereo==3 else "2D to 3D"
	controls.get_node("Projection").text="Flat screen"
	if stereo==3:hide_controls()

func cycle_stereo():
	controls.get_node("Convert").text="2D to 3D"
	stereo=(stereo+1)%3
	controls.get_node("Stereo").text=["2D","Side by side","Top / bottom"][stereo]
	if stereo!=0:hide_controls()

func cycle_projection():
	if stereo==3:convert_stereo()
	projection=(projection+1)%3
	controls.get_node("Projection").text=["Flat screen","180°","360°"][projection]
	if projection!=0:hide_controls()

func toggle_picture():
	for key in ["Options","LensTitle","Projection","Stereo","Convert","Strength"]:
		var node=controls.get_node(key)
		node.visible=!node.visible

func hide_controls():
	if controls.has_node("Options") and controls.get_node("Options").visible:toggle_picture()
	controls.hide()

func report(suffix):
	if !player:return
	if api.local_path(playing):
		var pos=maxi(0,player.get_time())
		api.settings.set_value("positions",playing.Id,0 if player.get_length()-pos<2500 else pos)
		if player.get_length()>0:api.settings.set_value("lengths",playing.Id,player.get_length())
		if api.persist:api.settings.save("user://preferences.cfg")
		return
	if !api.token:return
	var data={"ItemId":playing.Id,"MediaSourceId":source_id,"PlaySessionId":session_id,"PositionTicks":maxi(0,player.get_time())*10000,"IsPaused":player.get_state()==VLCMediaPlayer.STATE_PAUSED,"CanSeek":player.is_seekable(),"PlayMethod":"Transcode" if transcode else "DirectPlay"}
	api.request("/Sessions/Playing"+suffix,HTTPClient.METHOD_POST,data)

func stop_media():
	visualizing=false
	if player:
		if started:report("/Stopped")
		if live_id and api.token:api.request("/LiveStreams/Close?liveStreamId="+live_id.uri_encode(),HTTPClient.METHOD_POST)
		live_id=""
		if transcode and api.token:api.request("/Videos/ActiveEncodings?deviceId="+api.device+"&playSessionId="+session_id,HTTPClient.METHOD_DELETE)
		started=false
		var old=player
		player=null
		old.stop_async()
		old.queue_free()
	playing={}

func toggle_play():
	if party.group and player:
		party.post("Pause" if player.is_playing() else "Unpause")
		return
	if player:
		var pause=player.is_playing()
		player.set_pause(pause)
		pause_button.text="Play" if pause else "Pause"
		decorate(pause_button,pause_button.text,22)
		if !visualizing:controls.show()
		idle=0
		last_report=10

func seek(value):
	if player and player.is_seekable():seek_ms(player.get_length()*value/1000.0)

func jump(ms):
	if player and player.is_seekable():seek_ms(player.get_time()+ms)

func track(kind):
	if !player:return
	var list=player.get_tracklist(kind,false)
	if !list or !list.tracklist_count():
		toast("No tracks available")
		return
	var tracks=list.get_tracks()
	var i=0
	for n in tracks.size():
		if tracks[n].is_selected():i=n+1
	if i==tracks.size() and kind==2:
		player.unselect_track_type(kind)
		toast("Subtitles off")
		return
	var choice=tracks[i%tracks.size()]
	player.select_track(choice)
	toast(choice.get_name()+"  "+choice.get_language())

func speed():
	if party.group:return
	if !player:return
	var rate=player.get_rate()+0.25
	if rate>2:rate=0.5
	player.set_rate(rate)
	toast("Playback speed  %.2f×"%rate)

func volume():
	if !player:return
	if studio and studio.lounge.screens:
		studio.lounge.step_volume()
		return
	var db=player.get_volume_db()
	db=0 if db<=-24 else db-4
	player.set_volume_db(db)
	toast("Volume  %d dB"%db)

func _input(event):
	if event.is_action_pressed("ui_cancel"): back()
	if !player or visualizing or is_instance_valid(mixer):return
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventMouseMotion and event.relative.length()>(14 if vr else 3) and (!vr or projection==0)):
		idle=0
		controls.show()
	if event is InputEventKey and event.pressed and !event.echo:
		match event.keycode:
			KEY_SPACE: toggle_play()
			KEY_LEFT: jump(-10000)
			KEY_RIGHT: jump(30000)

func _process(delta):
	if slideshow and playing.get("Type")=="Photo":
		slide_timer+=delta
		if slide_timer>6:
			slide_timer=0
			if !advance(1,true):slideshow=false
	if !player:return
	idle+=delta
	last_report+=delta
	if player.is_playing() and idle>5 and !(studio and studio.opened()) and playing.get("MediaType")!="Audio":controls.hide()
	if started and last_report>10:
		last_report=0
		report("/Progress")
	if is_instance_valid(mixer_pause):
		mixer_pause.text="Pause" if player.is_playing() else "Play"
	if controls.visible:
		var time_ms=party.expected_ms if party.group and !party.running else player.get_time()
		timestamp.text=duration(time_ms/1000.0)+"  /  "+duration(player.get_length()/1000.0)
		if !Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): timeline.set_value_no_signal(time_ms*1000.0/maxi(1,player.get_length()))

func photo(item):
	playing=item
	slide_timer=0
	box(page,0,0,1600,900,Color.BLACK)
	api.art(pic(page,0,0,1600,805,true),item,1920)
	button(page,"‹ Back",32,815,145,62,back)
	label(page,item.Name,206,815,510,62,26,Color.WHITE,true)
	if vr:button(page,"Gallery",730,815,208,62,func():emit_signal("gallery_requested",maxi(0,queue.find(item))))
	button(page,"Previous",965,815,166,62,advance.bind(-1))
	button(page,"Stop" if slideshow else "Slideshow",1146,815,205,62,toggle_slides,true)
	button(page,"Next",1366,815,168,62,advance.bind(1))

func toggle_slides():
	slideshow=!slideshow
	photo_refresh()

func photo_refresh():
	go(["Photo",playing],false,true)

func close_book():
	handheld=false
	if archive:
		archive.close()
		archive=null
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://reading.zip"))
	pages=[]

func read_book(item):
	playing=item
	button(page,"‹ Back",35,18,143,62,back)
	label(page,item.Name,203,18,875,62,26,ink,true)
	button(page,"Previous",1100,18,171,62,turn_page.bind(-1))
	if vr:hold_button=button(page,"Hold book",852,18,212,62,func():emit_signal("hold_requested"))
	page_counter=label(page,"",1280,18,141,62,21,muted)
	page_counter.horizontal_alignment=1
	button(page,"Next",1430,18,131,62,turn_page.bind(1))
	scroll_area(100)
	var g=generation
	var message=label(body,"Loading book…",121,90,1360,92,28,muted)
	pages=[]
	var format=str(item.get("Container","")).to_lower()
	if format in ["pdf","mobi","azw","azw3","cbr"]:
		book_fallback(message,item)
		return
	var local=api.local_path(item)
	var bytes
	if local:
		var input=FileAccess.open(local,FileAccess.READ)
		if input and input.get_length()<=134217728:bytes=input.get_buffer(input.get_length())
	else:bytes=await api.request("/Items/"+item.Id+"/Download",HTTPClient.METHOD_GET,null,true)
	if generation!=g:return
	if !bytes:
		message.text="Download unavailable. Check access and the 128 MiB size limit."
		return
	archive=null
	if bytes.slice(0,2).get_string_from_ascii()=="PK":
		var tmp="user://reading.zip"
		var file=FileAccess.open(tmp,FileAccess.WRITE)
		file.store_buffer(bytes)
		file.close()
		archive=ZIPReader.new()
		if archive.open(tmp)==OK:
			var pictures=[]
			for path in archive.get_files():
				match path.get_extension().to_lower():
					"xhtml","html","htm":pages.append(path)
					"jpg","jpeg","png","webp":pictures.append(path)
			var spine=epub_spine()
			if spine:pages=spine
			else:
				if !pages:pages=pictures
				pages.sort_custom(func(a,b):return a.naturalnocasecmp_to(b)<0)
	elif str(item.get("Container","")).to_lower() in ["txt","text"]:
		var contents=bytes.get_string_from_utf8()
		while contents.length()>980:
			var cut=contents.rfind(" ",980)
			if cut<480:cut=980
			pages.append(contents.left(cut))
			contents=contents.substr(cut)
		if contents:pages.append(contents)
	if !pages:
		book_fallback(message,item)
		return
	message.queue_free()
	page_number=clampi(api.settings.get_value("books",item.Id,0),0,pages.size()-1)
	turn_page(0)

func book_fallback(message,item):
	if api.local_path(item):
		message.text="This format needs another reader."
		return
	message.text="This format needs another reader. Open the item in Jellyfin Web to download it."
	var link=api.base+"/web/index.html#!/details?id="+item.Id.uri_encode()+"&serverId="+api.server_id.uri_encode()
	button(body,"Open in Jellyfin Web",121,219,342,68,OS.shell_open.bind(link),true)

func epub_spine():
	var package=""
	for path in archive.get_files():
		if path.get_extension().to_lower()=="opf":
			package=path
			break
	if !package:return []
	var parser=XMLParser.new()
	if parser.open_buffer(archive.read_file(package))!=OK:return []
	var manifest={}
	var order=[]
	while parser.read()==OK:
		if parser.get_node_type()!=XMLParser.NODE_ELEMENT:continue
		var tag=parser.get_node_name().get_slice(":",parser.get_node_name().count(":"))
		if tag=="item":
			var href=parser.get_named_attribute_value_safe("href").get_slice("#",0).uri_decode()
			manifest[parser.get_named_attribute_value_safe("id")]=package.get_base_dir().path_join(href).simplify_path()
		elif tag=="itemref":
			var id=parser.get_named_attribute_value_safe("idref")
			if manifest.has(id) and manifest[id] in pages:order.append(manifest[id])
	return order

func turn_page(step):
	if !pages:return
	var old_index=page_number
	page_number=clampi(page_number+step,0,pages.size()-1)
	if handheld and old_index!=page_number:leaf_turned.emit(step)
	api.settings.set_value("books",playing.Id,page_number)
	if api.persist:api.settings.save("user://preferences.cfg")
	page_counter.text="%d / %d"%[page_number+1,pages.size()]
	if is_instance_valid(reader):reader.queue_free()
	if is_instance_valid(leaf):leaf.queue_free()
	if is_instance_valid(binding):binding.queue_free()
	var path=pages[page_number]
	var text=path
	if archive:
		var bytes=archive.read_file(path)
		if path.get_extension().to_lower() in ["jpg","jpeg","png","webp"]:
			reader=pic(body,0,0,1580,787,true)
			var image=Image.new()
			var decoder={"png":"load_png_from_buffer","webp":"load_webp_from_buffer"}.get(path.get_extension().to_lower(),"load_jpg_from_buffer")
			if image.call(decoder,bytes)==OK:
				reader.texture=ImageTexture.create_from_image(image)
			return
		var tags=RegEx.new()
		tags.compile("(?is)<(head|script|style)\\b.*?</\\1>|<[^>]*>")
		text=tags.sub(bytes.get_string_from_utf8().replace("</p>","\n\n"),"",true).xml_unescape().strip_edges()
	if handheld:
		var mid=text.length()/2
		var split=text.find(" ",mid)
		if split<0:split=mid
		leaf=label(body,text.substr(split).strip_edges(),859,20,656,740,32,Color("31291f"))
		leaf.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		leaf.clip_text=false
		leaf.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		leaf.vertical_alignment=VERTICAL_ALIGNMENT_TOP
		text=text.left(split)
		binding=box(body,794,0,8,805,Color("caba9f"))
		reader=label(body,text,74,20,660,740,32,Color("31291f"))
	else:reader=label(body,text,175,20,1250,740,29,ink)
	reader.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	reader.clip_text=false
	reader.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	reader.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	await get_tree().process_frame
	if is_instance_valid(reader) and is_instance_valid(scroller):
		body.custom_minimum_size.y=maxf(reader.get_minimum_size().y,leaf.get_minimum_size().y if is_instance_valid(leaf) else 0)+120
		scroll_position.y=0
		scroller.scroll_vertical=0
