extends "res://player.gd"

signal center_requested
signal room_requested(key)
signal gallery_requested(index)
signal hold_requested
signal deck_requested
signal shelf_requested

func personal_key():
	return (api.base+"|"+api.uid).sha256_text()

func saved_shelf():
	return api.settings.get_value("shelves",personal_key(),[]).duplicate(true)

func store_shelf(items):
	api.settings.set_value("shelves",personal_key(),items)
	if api.persist:api.settings.save("user://preferences.cfg")

func shelve(item,remove=false):
	var saved=saved_shelf()
	for i in saved.size():
		if saved[i].Id==item.Id:
			if remove:
				saved.remove_at(i)
				store_shelf(saved)
			return
	if remove:return
	var compact={}
	for key in ["Id","Name","Type","MediaType","ProductionYear","SeriesName","SeriesId","AlbumId","IsFolder","Artists","ImageTags","BackdropImageTags","Container"]:
		if item.has(key):compact[key]=item[key]
	saved.append(compact)
	store_shelf(saved)

func toggle_shelf(item):
	var saved=saved_shelf().any(func(it):return it.Id==item.Id)
	shelve(item,saved)
	go(current,false,true)

signal row_requested(title,entries)
signal chapters_requested
signal page_changed
var history=[]
var current=[]
var query_text=""
var sorts=["SortName","DateCreated","PremiereDate","CommunityRating","Random"]
var sort_names=["Name","Date added","Release date","Rating","Shuffle"]
var sort_index=0
var filters=["","&isPlayed=false","&isPlayed=true","&isFavorite=true"]
var filter_names=["All items","Unplayed","Played","Favorites"]
var filter_index=0
var descending=false

var offline=preload("res://offline.gd").new()

func start(is_vr):
	vr=is_vr
	init_ui()
	add_child(offline)
	offline.setup(self)
	party.ui=self
	party.api=api
	add_child(party)
	api.expired.connect(signed_out)
	sign_in()

func sign_in():
	reset()
	page_changed.emit()
	var shader=ShaderMaterial.new()
	shader.shader=preload("res://aurora.gdshader")
	shader.set_shader_parameter("base",bg)
	shader.set_shader_parameter("tint",accent)
	shader.set_shader_parameter("violet",violet)
	var art=put(page,ColorRect.new(),0,0,1600,900)
	art.material=shader
	box(page,820,74,677,765,Color(bg,0.79),36)
	logo(page,247,209,242)
	label(page,"Jellyfin",149,469,340,110,93,ink,true)
	label(page,"VR",508,499,88,63,48,accent,true)
	button(page,"Offline media",202,659,382,75,go.bind(["Offline",false],true))
	var x=886
	label(page,"Sign in",x,124,560,85,54,ink,true)
	label(page,"Server address",x,242,540,36,21,muted,true)
	var server=edit(page,"https://jellyfin.example.com",api.base,x,286,548)
	label(page,"Username",x,370,540,36,21,muted,true)
	var user=edit(page,"Username",api.username,x,414,548)
	label(page,"Password",x,498,540,36,21,muted,true)
	var password=edit(page,"Password", "",x,542,548,true)
	var submit=button(page,"Sign in",x,646,548,72,connect_server.bind(server,user,password),true)
	var quick=button(page,"Use Quick Connect",x,737,548,62,quick_connect.bind(server))
	password.text_submitted.connect(func(_v):submit.pressed.emit())
	server.text_submitted.connect(func(_v):user.grab_focus())
	user.text_submitted.connect(func(_v):password.grab_focus())
	submit.name="SignIn"
	quick.name="QuickConnect"

func connect_server(server,user,password):
	var b=page.get_node("SignIn")
	if b.disabled: return
	b.disabled=true
	page.get_node("QuickConnect").disabled=true
	b.text="Connecting…"
	var success=await api.login(server.text,user.text,password.text)
	if success: go(["Home"],true)
	else:
		b.disabled=false
		b.text="Sign in"
		page.get_node("QuickConnect").disabled=false
		toast(api.error)

func quick_connect(server):
	api.base=server.text.strip_edges().trim_suffix("/")
	if !api.base.begins_with("https://") and !api.base.begins_with("http://"):
		toast("Enter the full server address first.")
		return
	reset()
	var g=generation
	logo(page,739,144,122)
	label(page,"Approve this code in Jellyfin under Settings → Quick Connect",220,318,1160,62,29,ink,true).horizontal_alignment=1
	var code=label(page,"Connecting…",200,401,1200,125,74,accent,true)
	code.horizontal_alignment=1
	button(page,"Cancel",656,602,288,64,sign_in)
	var info=await api.request("/QuickConnect/Initiate",HTTPClient.METHOD_POST)
	if g!=generation:return
	if !info:
		code.text="Quick Connect unavailable"
		return
	code.text=info.Code
	for i in 60:
		await get_tree().create_timer(3).timeout
		if g!=generation:return
		var check=await api.request("/QuickConnect/Connect?secret="+info.Secret.uri_encode())
		if g!=generation:return
		if check and check.Authenticated:
			var result=await api.request("/Users/AuthenticateWithQuickConnect",HTTPClient.METHOD_POST,{"Secret":info.Secret})
			if g!=generation:return
			if result and api.accept(result):
				go(["Home"],true)
				return
			break
	code.text="Code expired"

func signed_out():
	if studio:studio.social.leave()
	offline.cancel()
	party.leave(false)
	stop_media()
	close_book()
	history.clear()
	current=[]
	sign_in()

func logout():
	offline.cancel()
	party.leave()
	api.request("/Sessions/Logout",HTTPClient.METHOD_POST)
	api.clear()
	signed_out()

func shutdown():
	if studio:studio.social.leave()
	offline.cancel()
	party.leave()
	stop_media()
	close_book()

func back():
	if studio and studio.opened() and !is_instance_valid(keyboard):
		studio.close()
		return
	if is_instance_valid(keyboard):
		hide_keys()
		return
	if !api.token and !history:
		stop_media()
		close_book()
		current=[]
		sign_in()
		return
	if history: go(history.pop_back(),false,true)
	else: go(["Home"],true)

func go(dest,root=false,replace=false):
	if dest[0]=="Player" and party.group and !party.entry and !api.local_path(dest[1]):
		party.play(dest[1])
		return
	if root: history.clear()
	elif current and !replace and current!=dest: history.append(current)
	if current and current[0]=="Player":
		if dest[0]!="Player":party.leave()
		stop_media()
	if dest[0]!="Photo":slideshow=false
	if dest[0]!="Read":close_book()
	current=dest
	reset()
	page_changed.emit()
	match dest[0]:
		"Player": play_item(dest[1],dest[2],dest.size()>3)
		"Read": read_book(dest[1])
		"Offline": offline.render(dest[1])
		"Download": offline.options(dest[1])
		"Photo": photo(dest[1])
		_:
			nav(dest[0])
			match dest[0]:
				"Home": home()
				"Settings": settings()
				"SyncPlay": groups()
				"Details": details(dest[1])
				"Search": search()
				_: listing(dest)

func nav(active):
	box(page,0,0,1600,92,Color(bg,0.78))
	logo(page,48,19,54)
	label(page,"Jellyfin",115,16,144,60,36,ink,true)
	label(page,"VR",258,24,70,45,23,accent,true)
	if history: button(page,"‹ Back",315,17,110,58,back,false,true)
	for entry in [["Home",478,125],["Favorites",613,163],["Live TV",786,138],["Search",934,144],["Settings",1394,156]]:
		var key=entry[0]
		var dest=[key]
		if key=="Favorites": dest=[key,"/Items?recursive=true&isFavorite=true",0]
		if key=="Live TV": dest=[key,"/LiveTv/Channels?addCurrentProgram=true",0]
		button(page,key,entry[1],17,entry[2],58,go.bind(dest,true),false,true)
		if active==key: box(page,entry[1]+20,74,entry[2]-40,4,accent,2)
	if vr:button(page,"Shelf",1086,17,132,58,func():shelf_requested.emit(),false,true)
	button(page,party.title if party.group else "SyncPlay",1230,17,159,58,go.bind(["SyncPlay"]),false,true)
	box(page,0,92,1600,1,Color(muted,0.14))

func groups():
	if vr:button(page,"Private theater",796,125,345,66,studio.social_menu)
	label(page,"SyncPlay",74,120,1050,72,42,ink,true)
	if party.group:
		label(page,party.title+"   ·   "+", ".join(party.participants),74,222,1400,62,26,ink)
		button(page,"Leave group",74,310,260,62,func():party.leave();go(["SyncPlay"],false,true))
		return
	button(page,"Create group",1180,125,320,66,join_group.bind(""),true)
	var g=generation
	var list=await api.request("/SyncPlay/List")
	if g!=generation:return
	scroll_area(212)
	if !list:
		label(body,"No groups yet" if list is Array else api.error,76,12,1400,70,26,muted)
		return
	for i in list.size():
		var info=list[i]
		button(body,"Join   ·   "+info.GroupName+"   ·   "+", ".join(info.Participants),76,i*90,1420,75,join_group.bind(info.GroupId))
	body.custom_minimum_size.y=list.size()*90

func join_group(id):
	var g=generation
	toast("Connecting to SyncPlay…")
	if await party.connect_group(id):
		if g==generation:
			go(["Home"],true)
			toast("Joined "+party.title+". Choose a movie to share.")
	elif g==generation:toast("Could not join SyncPlay. Check server permissions.")

func settings():
	button(page,"Offline media",1150,113,355,60,go.bind(["Offline",false]))
	label(page,"Settings",72,109,900,65,41,ink,true)
	label(page,"Theme",72,182,500,46,28,ink,true)
	var i=0
	for key in PALETTES:
		var tile=button(page,"",72+(i%5)*290,243+(i/5)*109,267,98,apply_theme.bind(key))
		box(tile,6,6,255,86,Color(PALETTES[key][0]),9)
		box(tile,17,34,30,30,Color(PALETTES[key][2]),15)
		label(tile,key,57,9,200,80,21,Color(PALETTES[key][3]),true,true)
		if bg==Color(PALETTES[key][0]):tile.add_theme_stylebox_override("normal",style(accent,12))
		i+=1
	label(page,"Screen distance",72,476,540,48,29,ink,true)
	for j in 3:
		var distance=[1.8,2.3,3.0][j]
		button(page,["Near","Standard","Far"][j],72+j*222,550,206,65,set_distance.bind(distance),api.settings.get_value("app","distance",2.3)==distance)
	button(page,"Recenter screen",786,550,273,65,func():center_requested.emit())
	if vr:
		button(page,"VR studio",1090,637,333,62,studio.menu,true)
		var light=api.settings.get_value("app","spill",true)
		button(page,"Room light: On" if light else "Room light: Off",1090,550,333,65,toggle_spill)
		for k in 4:
			var key=preload("res://room.gd").NAMES[k]
			button(page,key,72+k*254,637,238,62,room_requested.emit.bind(key),api.settings.get_value("app","room","Void")==key)
	else:label(page,"Space to pause   ·   Arrow keys to seek   ·   Escape to go back",72,649,1450,60,24,muted)
	label(page,api.username+"   ·   "+api.base,72,754,1040,70,24,ink,true)
	button(page,"Sign out",1250,754,256,70,logout)

func apply_theme(key):
	api.save("theme",key)
	palette(key)
	go(current,false,true)

func toggle_spill():
	api.save("spill",!api.settings.get_value("app","spill",true))
	go(current,false,true)

func set_distance(d):
	api.save("distance",d)
	center_requested.emit()
	go(current,false,true)

# Follow the fork's TV layout rules, including the legacy "folders" preference.
func home_sections(prefs):
	var sections=[]
	for index in Upstream.HOME.size():
		var key=prefs.get("homesection"+str(index))
		if !key:key=Upstream.HOME[index]
		if key=="folders":key=Upstream.HOME[0]
		sections.append(key)
	if !"smalllibrarytiles" in sections and !"librarybuttons" in sections:
		sections.push_front("smalllibrarytiles")
	return sections

func home():
	scroll_area(94)
	var g=generation
	var loading=label(body,"Loading libraries…",64,44,1200,68,31,muted)
	var views=await api.query("/UserViews")
	if g!=generation:return
	if views==null:
		loading.text=api.error
		button(body,"Retry",64,148,230,66,go.bind(["Home"],true),true)
		return
	if !views.Items:
		loading.text="No libraries available for this account."
		return
	var settings_result=await api.query("/DisplayPreferences/usersettings?client=emby")
	if g!=generation:return
	var prefs=settings_result.get("CustomPrefs",{}) if settings_result is Dictionary else {}
	loading.queue_free()
	var y=24
	var sources={
		"nextup":["NextUp","/Shows/NextUp?limit=16"],
		"latestmedia":["HeaderLatestMedia","/Items/Latest?limit=24&fields=Overview"],
		"livetv":["HeaderOnNow","/LiveTv/Channels?addCurrentProgram=true&limit=16"],
		"activerecordings":["HeaderActiveRecordings","/LiveTv/Recordings?isRecording=true&limit=16"]
	}
	for key in Upstream.RESUME:
		var row=Upstream.RESUME[key]
		sources[key]=[row.label,"/UserItems/Resume?mediaTypes="+row.mediaType+"&limit=16"]
	for section in home_sections(prefs if prefs is Dictionary else {}):
		if section in ["smalllibrarytiles","librarybuttons"]:
			y=shelf(Upstream.LABELS.HeaderMyMedia,views.Items,y,true)
			continue
		if !sources.has(section):continue
		if section in ["livetv","activerecordings"] and !views.Items.any(func(v):return v.get("CollectionType")=="livetv"):continue
		var source=sources[section]
		var result=await api.query(source[1])
		if g!=generation:return
		if result:
			var items=result if result is Array else result.get("Items",[])
			if items:y=shelf(Upstream.LABELS[source[0]],items,y,false,section in ["latestmedia","resumebook"])

func shelf(title,items,y,library=false,poster=false):
	label(body,title,62,y,1040,55,31,ink,true)
	if vr:button(body,"Pull closer",1150,y,222,52,row_requested.emit.bind(title,items))
	var rail=put(body,ScrollContainer.new(),50,y+64,1500,326 if poster else (185 if library else 243))
	rail.mouse_filter=MOUSE_FILTER_STOP
	rail.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var row=Control.new()
	rail.add_child(row)
	var width=237 if poster else 371
	row.custom_minimum_size=Vector2(items.size()*width,rail.size.y-12)
	for i in items.size(): card(row,items[i],i*width+7,6,width-20,library,poster,items,title)
	button(body,"‹",1404,y,62,52,slide.bind(rail,-width*3),false,true,36)
	button(body,"›",1480,y,62,52,slide.bind(rail,width*3),false,true,36)
	y+=rail.size.y+83
	body.custom_minimum_size.y=y+35
	return y

func slide(rail,dx):
	create_tween().tween_property(rail,"scroll_horizontal",maxi(0,rail.scroll_horizontal+dx),0.22)

func card(parent,item,x,y,w,library,poster,items,title=""):
	var h=255 if poster else (160 if library else 170)
	var b=button(parent,"",x,y,w,h,open_item.bind(item,items))
	if vr:b.set_meta("pull_row",[title if title else current[0],items,items.find(item)])
	var clip=box(b,4,4,w-8,h-8,surface,10)
	clip.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
	if !library:label(clip,item.Name,14,6,w-36,h-12,23,muted,true,true).horizontal_alignment=1
	api.art(pic(clip,0,0,w-8,h-8),item,512,"Primary" if library or poster else "Backdrop")
	if library:
		wash(clip,0,0,w-8,h-8,Color(0,0,0,0.15),Color(0,0,0,0.87),true)
		label(clip,item.Name,17,h-69,w-45,46,29,Color.WHITE,true)
	else:
		label(parent,item.Name,x+1,y+h+5,w-2,32,21,ink,true)
		label(parent,subtitle(item),x+1,y+h+36,w-2,28,18,muted)
	var data=item.get("UserData",{})
	if data.get("PlayedPercentage",0)>0 and !data.get("Played",false):
		box(clip,0,h-15,(w-8)*minf(1,data.PlayedPercentage/100.0),7,accent)
	if data.get("Played",false) or data.get("IsFavorite",false):
		var badge=box(clip,w-54,9,36,36,accent,18)
		label(badge,"♥" if data.get("IsFavorite",false) else "✓",0,0,36,36,21,Color.WHITE,true).horizontal_alignment=1

func subtitle(item):
	if api.local_path(item):return offline.caption(item)
	if item.get("CurrentProgram"): return item.CurrentProgram.Name
	if item.get("SeriesName"):return item.SeriesName+"  ·  S%s E%s"%[int(item.get("ParentIndexNumber",0)),int(item.get("IndexNumber",0))]
	if item.get("Artists"):return ", ".join(item.Artists)
	return str(int(item.ProductionYear)) if item.get("ProductionYear") else item.Type.capitalize()

func open_item(item,items,from_row=false):
	if api.local_path(item):
		offline.open(item)
		return
	if item.get("CollectionType")=="livetv":
		go(["Live TV","/LiveTv/Channels?addCurrentProgram=true",0])
	elif item.Type=="Playlist":
		go([item.Name,"/Playlists/"+item.Id+"/Items?",0])
	elif item.Type=="MusicArtist":
		go([item.Name,"/Items?recursive=true&artistIds="+item.Id+"&includeItemTypes=MusicAlbum,Audio",0])
	elif item.get("IsFolder",false) or item.Type in ["Folder","BoxSet","CollectionFolder","Series","Season","MusicAlbum","PhotoAlbum","UserView","Channel"]:
		go([item.Name,"/Items?parentId="+item.Id,0,item.Type])
	elif item.Type=="Photo":
		queue=items.filter(func(it):return it.Type=="Photo")
		go(["Photo",item])
	else:
		queue=items.filter(func(it):return !it.get("IsFolder",false) and it.get("MediaType","")==item.get("MediaType","") and it.Type!="Book")
		go(["Details",item],false,from_row and current[0]=="Details")

func search():
	var input=edit(page,"Search movies, shows, music, books and more",query_text,64,130,1200)
	button(page,"Search",1284,130,245,64,run_search.bind(input),true)
	input.text_submitted.connect(func(_v):run_search(input))
	if query_text: grid("/Items?recursive=true&searchTerm="+query_text.uri_encode(),current[1] if current.size()>1 else 0,212)

func run_search(input):
	query_text=input.text.strip_edges()
	go(["Search",0],false,true)

func listing(dest):
	label(page,dest[0],62,116,629,70,38,ink,true)
	if dest[0]=="Live TV":
		button(page,"Recordings",1150,120,269,64,go.bind(["Recordings","/LiveTv/Recordings?",0]))
	elif dest[1].begins_with("/Items?"):
		button(page,sort_names[sort_index],730,120,217,63,cycle.bind(0))
		button(page,"Descending" if descending else "Ascending",962,120,205,63,cycle.bind(1))
		button(page,filter_names[filter_index],1182,120,209,63,cycle.bind(2))
	grid(dest[1],dest[2],207)

func cycle(kind):
	match kind:
		0: sort_index=(sort_index+1)%sorts.size()
		1: descending=!descending
		2: filter_index=(filter_index+1)%filters.size()
	var dest=current.duplicate()
	dest[2]=0
	go(dest,false,true)

func grid(path,offset,top):
	scroll_area(top)
	var g=generation
	var loading=label(body,"Loading…",64,35,1450,54,28,muted)
	if path.begins_with("/Items?") and !"searchTerm=" in path:
		var sort_by=sorts[sort_index]
		if sort_index==0 and current.size()>3 and current[3] in ["Season","Series","MusicAlbum"]:sort_by="ParentIndexNumber,IndexNumber,SortName"
		path+="&sortBy="+sort_by+"&sortOrder="+("Descending" if descending else "Ascending")+filters[filter_index]
	var result=await api.query(path+"&limit=36&startIndex="+str(offset))
	if generation!=g:return
	if result==null or !result.Items:
		loading.text=api.error if result==null else "No items found"
		if result==null:button(body,"Retry",64,118,207,60,go.bind(current,false,true))
		return
	loading.queue_free()
	var items=result.Items
	var start_y=8
	var playable=items.filter(func(it):return !it.get("IsFolder",false) and it.get("MediaType","") in ["Audio","Video"] and it.Type!="TvChannel")
	if playable.size()>1:
		button(body,"Play all",61,8,188,58,play_group.bind(playable,false),true)
		button(body,"Shuffle",267,8,185,58,play_group.bind(playable,true))
		label(body,"%d playable items on this page"%playable.size(),486,8,885,58,21,muted)
		start_y=88
	if current.size()>3 and current[3] in ["Series","Season"] and api.can_download:
		button(body,"Download "+current[3].to_lower(),924,8,317,58,offline.prepare_show.bind(current))
		start_y=88
	if vr:
		var photos=items.filter(func(it):return it.Type=="Photo")
		if photos:
			button(body,"Gallery",1040,8,205,58,func():queue=photos;gallery_requested.emit(0))
		button(body,"Pull closer",1265,8,248,58,row_requested.emit.bind(current[0],items))
		start_y=88
	for i in items.size(): card(body,items[i],61+(i%6)*248,start_y+(i/6)*347,226,false,true,items)
	var y=ceili(items.size()/6.0)*347+start_y+7
	body.custom_minimum_size.y=y+115
	if offset>0:button(body,"‹ Previous",61,y,210,64,paginate.bind(offset-36))
	if result.get("TotalRecordCount",0)>offset+items.size():button(body,"Next ›",1303,y,210,64,paginate.bind(offset+36))
	label(body,"%d – %d  of  %d"%[offset+1,offset+items.size(),result.get("TotalRecordCount",items.size())],520,y,560,64,22,muted).horizontal_alignment=1

func play_group(items,randomize):
	queue=items.duplicate()
	if randomize:queue.shuffle()
	go(["Player",queue[0],0])
	if party.group:return
	auto_next=true
	controls.get_node("Auto").text="Auto-next on"

func paginate(offset):
	var dest=current.duplicate()
	dest[1 if current[0]=="Search" else 2]=offset
	go(dest,false,true)

func details(summary):
	var g=generation
	var item=await api.query("/Items/"+summary.Id)
	if g!=generation:return
	if !item:item=summary
	if item.Type=="TvChannel" and summary.get("CurrentProgram"):
		item.Overview=summary.CurrentProgram.Name+"\n"+summary.CurrentProgram.get("Overview","")
	var backdrop=pic(page,0,94,1600,806)
	api.art(backdrop,item,1600,"Backdrop")
	wash(page,0,94,1600,806,Color(bg,0.42),Color(bg,0.96))
	wash(page,0,94,1600,806,Color(bg,0.35),bg,true)
	box(page,64,155,423,610,Color(ink,0.09),18)
	api.art(pic(page,73,164,405,592,true),item,720)
	label(page,item.Name,545,149,992,137,49,ink,true,true)
	var meta=[subtitle(item)]
	if item.get("OfficialRating"):meta.append(item.OfficialRating)
	if item.get("RunTimeTicks"):meta.append(duration(item.RunTimeTicks/1e7))
	if item.get("CommunityRating"):meta.append("★ %.1f"%item.CommunityRating)
	label(page,"    ·    ".join(meta),548,305,987,48,24,ink,true)
	label(page,", ".join(item.get("Genres",[])),548,362,980,44,22,accent,true)
	label(page,item.get("Overview",""),548,422,965,177,24,ink,false,true)
	var data=item.get("UserData",{})
	var resume=data.get("PlaybackPositionTicks",0)
	var book=item.Type=="Book"
	button(page,"Read" if book else ("Resume  "+duration(resume/1e7) if resume else "▶   Play"),548,640,301,70,go.bind(["Read",item] if book else ["Player",item,resume]),true)
	if resume and !book:button(page,"Start over",864,640,184,70,go.bind(["Player",item,0]))
	button(page,"Unfavorite" if data.get("IsFavorite",false) else "Favorite",1064,640,204,70,toggle.bind(item,"IsFavorite"))
	button(page,"Mark unplayed" if data.get("Played",false) else "Mark played",1283,640,235,70,toggle.bind(item,"Played"))
	if !book and item.get("MediaType")=="Video" and item.Type!="TvChannel":
		button(page,"Transcode",548,738,278,61,go.bind(["Player",item,resume,true]))
	if item.Type!="TvChannel" and api.can_download and item.get("CanDownload",true):
		button(page,"Download",1156,738,346,61,go.bind(["Download",item]))
	if vr:
		var saved=saved_shelf().any(func(it):return it.Id==item.Id)
		button(page,"Remove from shelf" if saved else "Save to shelf",844,738,298,61,toggle_shelf.bind(item))

func toggle(item,key):
	var g=generation
	var ok=await api.change(item.Id,key,!item.get("UserData",{}).get(key,false))
	if g!=generation:return
	if ok:go(current,false,true)
	else:toast(api.error)
