extends Node

var base = ""
var token = ""
var uid = ""
var device = ""
var server_id=""
var username = ""
var can_download=false
var can_convert=false
var local_files={}

func local_path(item):
	return local_files.get(item.get("Id",""),"")

var legacy = false
var images = {}
var pending = []
var active = 0
var persist=true
var settings = ConfigFile.new()
var error = ""
signal expired

func _ready():
	settings.load("user://preferences.cfg")
	device = settings.get_value("app","device",Crypto.new().generate_random_bytes(16).hex_encode())
	base = settings.get_value("app","server","")
	username = settings.get_value("app","username","")

func save(key,value):
	settings.set_value("app",key,value)
	if persist:settings.save("user://preferences.cfg")

func auth():
	var value = 'MediaBrowser Client="Jellyfin VR", Device="%s", DeviceId="%s", Version="0.5.0"' % [OS.get_name(),device]
	if token: value += ', Token="%s"' % token
	return "Authorization: " + value

func request(path,method=HTTPClient.METHOD_GET,data=null,binary=false):
	var req = HTTPRequest.new()
	add_child(req)
	req.timeout = 60 if binary else 15
	req.body_size_limit = 134217728 if binary else 16777216
	req.max_redirects = 0
	req.use_threads = true
	var session = token
	var headers = [auth(),"Content-Type: application/json"]
	var status = req.request(base+path,headers,method,"" if data==null else JSON.stringify(data))
	var response = [0,0,[],PackedByteArray()]
	if status==OK: response = await req.request_completed
	req.queue_free()
	if session!=token: return null
	var code = response[1]
	if code<200 or code>=300 or response[0]!=0:
		if !binary:
			error = "Could not reach server. Check the address and connection." if !code else "Server returned HTTP %d." % code
			if code==401:
				error = "Check your username and password."
				if token:
					clear()
					expired.emit()
		return null
	if binary: return response[3]
	if response[3].is_empty(): return {}
	return JSON.parse_string(response[3].get_string_from_utf8())

func login(server,user,password):
	base = server.strip_edges().trim_suffix("/")
	if !base.begins_with("https://") and !base.begins_with("http://"):
		error="Enter the server URL including https:// or http://."
		return false
	error="Invalid response from server."
	var result = await request("/Users/AuthenticateByName",HTTPClient.METHOD_POST,{"Username":user,"Pw":password})
	return accept(result)

func accept(result):
	if !(result is Dictionary) or !result.has("AccessToken"): return false
	token=result.AccessToken
	uid=result.User.Id
	var policy=result.User.get("Policy",{})
	can_download=policy.get("EnableContentDownloading",false)
	can_convert=policy.get("EnableVideoPlaybackTranscoding",false)
	server_id=result.get("ServerId","")
	username=result.User.Name
	legacy=false
	save("device",device)
	save("server",base)
	save("username",username)
	return true

func clear():
	token=""
	uid=""
	images.clear()
	pending.clear()

func route(path):
	if legacy:
		for pair in [["/UserViews","/Views"],["/UserItems/Resume","/Items/Resume"],["/UserFavoriteItems/","/FavoriteItems/"],["/UserPlayedItems/","/PlayedItems/"],["/Items/Latest","/Items/Latest"]]:
			if path.begins_with(pair[0]): return "/Users/"+uid+pair[1]+path.trim_prefix(pair[0])
		if path.begins_with("/Items/") and path.get_slice("?",0).count("/")==2: return "/Users/"+uid+path
	return path

func query(path):
	var url = route(path)+("&" if "?" in path else "?")+"userId="+uid
	var result = await request(url)
	if result==null and path=="/UserViews" and token and !legacy:
		legacy=true
		return await request(route(path))
	return result

func change(id,key,enable):
	var path=("/UserFavoriteItems/" if key=="IsFavorite" else "/UserPlayedItems/")+id
	return await request(route(path)+"?userId="+uid,HTTPClient.METHOD_POST if enable else HTTPClient.METHOD_DELETE)!=null

func stream(path):
	return base+path+("&" if "?" in path else "?")+"deviceId="+device+"&api_key="+token.uri_encode()

func art(target,item,width,kind="Primary"):
	var local=local_path(item)
	if local:
		if item.Type=="Photo":
			var image=Image.load_from_file(local)
			if image and !image.is_empty():
				if image.get_width()>width:image.resize(width,maxi(1,int(float(image.get_height())*width/image.get_width())))
				target.texture=ImageTexture.create_from_image(image)
				if target.has_meta("on_art"):target.get_meta("on_art").call(target.texture)
		return
	var id=item.Id
	if kind=="Backdrop" and !item.get("BackdropImageTags",[]).size():
		if item.get("ParentBackdropItemId"): id=item.ParentBackdropItemId
		elif item.get("SeriesId"): id=item.SeriesId
		else: kind="Primary"
	if kind=="Primary" and !item.get("ImageTags",{}).has("Primary"):
		id=item.get("AlbumId",item.get("SeriesId",id))
	var path="/Items/%s/Images/%s?maxWidth=%d&quality=90&format=Jpg" % [id,kind,width]
	request_art(target,path)

func request_art(target,path):
	if images.has(path):
		target.texture=images[path]
		if target.has_meta("on_art"):target.get_meta("on_art").call(target.texture)
		return
	pending.append([weakref(target),path])
	pump()

func pump():
	while active<6 and pending:
		var job=pending.pop_front()
		if job[0].get_ref(): fetch_image(job)

func fetch_image(job):
	active+=1
	var bytes=await request(job[1],HTTPClient.METHOD_GET,null,true)
	var target=job[0].get_ref()
	if target and bytes:
		var img=Image.new()
		if img.load_jpg_from_buffer(bytes)==OK:
			target.texture=ImageTexture.create_from_image(img)
			if target.has_meta("on_art"):target.get_meta("on_art").call(target.texture)
			if target.has_meta("redraw_once") and target.is_inside_tree():
				target.get_viewport().render_target_update_mode=SubViewport.UPDATE_ONCE
			if images.size()>=60: images.erase(images.keys()[0])
			if img.get_width()<=800:images[job[1]]=target.texture
	active-=1
	pump()