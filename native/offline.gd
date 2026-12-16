extends Node

signal finished(success)
const HEIGHTS=[0,1080,720,480,360]
const RATES=[0,8000,4000,2000,1000,500]
const TYPES={
	"Video":"mp4 mkv m4v webm mov avi mpg mpeg ts m2ts wmv ogv 3gp",
	"Audio":"mp3 m4a m4b aac flac wav opus ogg wma aiff",
	"Photo":"jpg jpeg png webp",
	"Book":"epub cbz txt"
}
var root="user://downloads"
var ui
var request
var transfer=""
var partial=""
var status
var resolution=2
var bitrate=3
var folder=""
var entries=[]
var active_name=""
var error=""
var remaining=[]
var batch_size=0
var batch_convert=false
var batch_resolution=0
var batch_rate=0

func setup(client):
	ui=client
	folder=ui.api.settings.get_value("app","folder",OS.get_system_dir(OS.SYSTEM_DIR_MOVIES))
	if !folder:folder=ProjectSettings.globalize_path("user://Media")
	DirAccess.make_dir_recursive_absolute(root)
	DirAccess.make_dir_recursive_absolute("user://Media")
	for file in DirAccess.get_files_at(root):
		if file.ends_with(".part"):DirAccess.remove_absolute(root.path_join(file))

func item_for(path):
	var ext=path.get_extension().to_lower()
	for kind in TYPES:
		if ext in TYPES[kind].split(" "):
			var id="disk-"+path.sha256_text()
			ui.api.local_files[id]=path
			return {"Id":id,"Name":path.get_file().get_basename(),"Type":kind,"MediaType":kind,"Container":ext,"LocalFile":path}
	return {}

func saved():
	var result=[]
	for name in DirAccess.get_files_at(root):
		if !name.ends_with(".json"):continue
		var meta=JSON.parse_string(FileAccess.get_file_as_string(root.path_join(name)))
		if !(meta is Dictionary) or !(meta.get("file") is String) or !(meta.get("name") is String) or !(meta.get("quality") is String):continue
		if meta.file.get_file()!=meta.file or meta.file.get_basename()!=name.get_basename():continue
		var path=root.path_join(meta.file)
		if !FileAccess.file_exists(path):continue
		var item=item_for(path)
		if !item:continue
		item.Name=meta.name
		item.Quality=meta.quality
		item.Manifest=root.path_join(name)
		result.append(item)
	result.sort_custom(func(a,b):return a.Name.naturalnocasecmp_to(b.Name)<0)
	return result

func remove_copy(item):
	if !item.has("Manifest") or item.LocalFile.get_base_dir()!=root or item.Manifest.get_base_dir()!=root:return false
	if DirAccess.remove_absolute(item.LocalFile)!=OK:return false
	DirAccess.remove_absolute(item.Manifest)
	return true

func choose_folder(path):
	path=path.strip_edges().replace("\\","/")
	if !path.is_absolute_path() or !DirAccess.dir_exists_absolute(path):
		ui.toast("Folder unavailable. Check the path and media permissions.")
		return
	folder=path.simplify_path()
	ui.api.save("folder",folder)
	ui.go(["Offline",true],false,true)

func file_picker():
	var picker=FileDialog.new()
	picker.access=FileDialog.ACCESS_FILESYSTEM
	picker.file_mode=FileDialog.FILE_MODE_OPEN_DIR
	picker.use_native_dialog=true
	ui.page.add_child(picker)
	picker.dir_selected.connect(choose_folder)
	picker.popup_centered_ratio(0.8)

func open(item):
	if !FileAccess.file_exists(item.LocalFile):
		ui.toast("File no longer available")
		return
	if ui.party.group:ui.party.leave()
	ui.queue=entries.filter(func(it):return it.MediaType==item.MediaType)
	match item.Type:
		"Book":ui.go(["Read",item])
		"Photo":ui.go(["Photo",item])
		_:ui.go(["Player",item,ui.api.settings.get_value("positions",item.Id,0)*10000])

func exit_page():
	if ui.api.token:ui.go(["Home"],true)
	else:
		ui.history.clear()
		ui.current=[]
		ui.sign_in()

func render(local):
	var page=ui.page
	ui.label(page,"Offline",66,28,300,80,44,ui.ink,true)
	ui.button(page,"Downloads",370,35,235,66,ui.go.bind(["Offline",false],false,true),!local)
	ui.button(page,"Local files",621,35,220,66,ui.go.bind(["Offline",true],false,true),local)
	ui.button(page,"Home" if ui.api.token else "Sign in",1330,35,202,66,exit_page)
	var dirs=[]
	if local:
		var path=ui.edit(page,"Folder path",folder,66,136,908)
		ui.button(page,"Open",995,136,134,64,func():choose_folder(path.text))
		ui.button(page,"Up",1144,136,120,64,func():choose_folder(folder.get_base_dir()))
		if OS.get_name()=="Android":
			ui.button(page,"Allow media",1280,136,246,64,func():OS.request_permissions())
		elif !ui.vr:ui.button(page,"Browse",1280,136,246,64,file_picker)
		else:ui.button(page,"Music",1280,136,246,64,func():choose_folder(OS.get_system_dir(OS.SYSTEM_DIR_MUSIC)))
		entries=[]
		if DirAccess.open(folder):
			dirs=DirAccess.get_directories_at(folder)
			for file in DirAccess.get_files_at(folder):
				var item=item_for(folder.path_join(file))
				if item:entries.append(item)
	else:
		entries=saved()
		status=ui.label(page,error if error else "Saved on this device  ·  Available to anyone using this installation",67,134,1205,66,24,ui.muted)
		if request:ui.button(page,"Cancel",1310,134,216,64,cancel)
	ui.scroll_area(232)
	var y=0
	for dir in dirs:
		if dir.begins_with("."):continue
		ui.button(ui.body,"Folder   /   "+dir,65,y,1450,72,choose_folder.bind(folder.path_join(dir)))
		y+=85
	for item in entries:
		var width=1450 if local else 1210
		var action=ui.button(ui.body,"",65,y,width,94,open.bind(item))
		ui.label(action,item.Name,28,4,width-64,47,26,ui.ink,true)
		ui.label(action,item.MediaType+"   ·   "+item.get("Quality",item.Container.to_upper()),28,49,width-60,35,20,ui.muted)
		if !local:ui.button(ui.body,"Remove",1295,y,220,94,confirm_remove.bind(item))
		y+=106
	if !y:ui.label(ui.body,"No supported files here. Check folder permissions." if local else "Open a title in your library and choose Download.",70,56,1450,66,28,ui.muted)
	ui.body.custom_minimum_size.y=y+40

func confirm_remove(item):
	ui.reset()
	ui.label(ui.page,"Remove the downloaded copy?",90,220,1420,90,43,ui.ink,true)
	ui.label(ui.page,item.Name,90,320,1420,80,32,ui.muted)
	ui.button(ui.page,"Keep",90,452,295,70,ui.go.bind(["Offline",false],false,true),true)
	ui.button(ui.page,"Remove",403,452,295,70,func():
		if !remove_copy(item):ui.toast("Could not remove file")
		ui.go(["Offline",false],false,true))

func options(item):
	var page=ui.page
	ui.label(page,item.Name,75,50,1450,92,43,ui.ink,true)
	ui.label(page,"Offline copy   ·   Available to everyone using this device",75,150,1450,60,27,ui.muted)
	if item.get("MediaType")=="Video":
		ui.label(page,"Maximum height",76,260,1380,48,28,ui.ink,true)
		for i in HEIGHTS.size():
			ui.button(page,str(HEIGHTS[i])+"p" if i else "Auto",75+i*245,327,225,65,choose.bind(i,true),i==resolution)
		ui.label(page,"Target video bitrate",76,435,1380,48,28,ui.ink,true)
		for i in RATES.size():
			ui.button(page,str(RATES[i])+" kbps" if i else "Auto",75+i*241,502,223,65,choose.bind(i,false),i==bitrate)
		ui.label(page,"H.264 + AAC   ·   Jellyfin may reduce resolution further. Save original to keep embedded tracks.",76,600,1450,52,23,ui.muted)
		ui.button(page,"Save smaller copy",75,715,355,77,download.bind(item,true),true)
	ui.button(page,"Save original",550,715,315,77,download.bind(item,false))
	ui.button(page,"Back",882,715,211,77,ui.back)

func choose(i,height):
	if height:resolution=i
	else:bitrate=i
	ui.go(ui.current,false,true)

func prepare_show(dest):
	var generation=ui.generation
	var episodes=[]
	while true:
		var path=dest[1]+"&recursive=true&includeItemTypes=Episode&fields=MediaSources&sortBy=ParentIndexNumber,IndexNumber,SortName&limit=100&startIndex="+str(episodes.size())
		var response=await ui.api.query(path)
		if generation!=ui.generation:return
		if !response or !response.has("Items"):
			ui.toast("Unable to load episodes")
			return
		episodes.append_array(response.Items)
		if !response.Items or episodes.size()>=response.get("TotalRecordCount",episodes.size()):break
	episodes=episodes.filter(func(e):return e.Type=="Episode" and e.get("LocationType")!="Virtual" and e.get("CanDownload",true))
	if !episodes:
		ui.toast("No downloadable episodes found")
		return
	ui.go(["Download",{"Name":dest[0]+"   ·   %d episodes"%episodes.size(),"MediaType":"Video","Episodes":episodes}])

func download(item,convert,next=false):
	if request:
		ui.toast("A download is already running.")
		return
	if !ui.api.token or !ui.api.can_download:
		ui.toast("Downloads are disabled for this account.")
		return
	if convert and !ui.api.can_convert:
		ui.toast("Video transcoding is disabled for this account.")
		return
	if !next:
		remaining=item.get("Episodes",[item]).duplicate()
		batch_size=remaining.size()
		batch_convert=convert
		batch_resolution=resolution
		batch_rate=bitrate
		item=remaining.pop_front()
	if !item.get("CanDownload",true):
		ui.toast("Download unavailable for this item")
		remaining.clear()
		return
	var ext="mp4" if convert else str(item.get("Container","")).get_slice(",",0).to_lower()
	if !convert and ext=="mov" and "mp4" in str(item.Container):
		ext="m4a" if item.MediaType=="Audio" else "mp4"
	if !TYPES.values().any(func(types):return ext in types.split(" ")):
		error="Unsupported download format"
		remaining.clear()
		if next:ui.go(["Offline",false],false,true)
		ui.toast(error)
		return
	var key=Crypto.new().generate_random_bytes(16).hex_encode()
	var file=key+"."+ext
	var quality="Original · "+ext.to_upper()
	var path="/Items/"+item.Id.uri_encode()+"/Download"
	if convert:
		var height=HEIGHTS[batch_resolution]
		var rate=RATES[batch_rate]
		if !height and !rate:
			remaining.clear()
			ui.toast("Choose a resolution or bitrate.")
			return
		var target=rate if rate else [0,5000,2500,1200,650][batch_resolution]
		quality=("Up to %dp"%height if height else "Auto height")+" · %d kbps target"%target
		transfer=key
		path="/Videos/"+item.Id.uri_encode()+"/stream.mp4?static=false&videoCodec=h264&audioCodec=aac&audioBitRate=128000&allowVideoStreamCopy=false&allowAudioStreamCopy=false"
		path+="&videoBitRate=%d&deviceId=%s&playSessionId=%s"%[target*1000,ui.api.device.uri_encode(),key]
		if height:path+="&maxHeight="+str(height)
		if item.get("MediaSources",[]):path+="&mediaSourceId="+str(item.MediaSources[0].Id).uri_encode()
	partial=root.path_join(key+".part")
	request=HTTPRequest.new()
	add_child(request)
	request.download_file=partial
	request.use_threads=true
	request.max_redirects=0
	request.accept_gzip=false
	request.download_chunk_size=262144
	request.request_completed.connect(complete.bind(file,key,quality,convert))
	active_name=item.Name
	if item.Type=="Episode":active_name=ui.subtitle(item)+" · "+item.Name
	error=""
	if request.request(ui.api.base+path,[ui.api.auth()])!=OK:
		finish(false,"Could not start the download.")
		return
	if !next:ui.go(["Offline",false])

func _process(_dt):
	if request and is_instance_valid(status):
		var size=request.get_body_size()
		var amount=request.get_downloaded_bytes()
		var count="%d/%d  ·  "%[batch_size-remaining.size(),batch_size] if batch_size>1 else ""
		status.text=count+active_name+"   ·   "+("%.1f%%"%(100.0*amount/size) if size>0 else "%.1f MiB"%(amount/1048576.0))

func complete(result,code,headers,_body,file,key,quality,convert):
	var valid=result==HTTPRequest.RESULT_SUCCESS and code==200
	for header in headers:
		if header.to_lower().begins_with("content-type:") and ("json" in header or "text/" in header):valid=false
	var input=FileAccess.open(partial,FileAccess.READ)
	if !input or !input.get_length():valid=false
	elif convert:
		input.seek(4)
		valid=valid and input.get_buffer(4).get_string_from_ascii()=="ftyp"
	if input:input.close()
	if !valid:
		finish(false,"Download failed (HTTP %d). Check permissions and storage."%code)
		return
	var manifest=root.path_join(key+".json")
	var meta=FileAccess.open(manifest+".part",FileAccess.WRITE)
	if meta:
		meta.store_string(JSON.stringify({"name":active_name,"quality":quality,"file":file}))
		meta.close()
	if !meta or DirAccess.rename_absolute(partial,root.path_join(file))!=OK or DirAccess.rename_absolute(manifest+".part",manifest)!=OK:
		DirAccess.remove_absolute(manifest+".part")
		DirAccess.remove_absolute(root.path_join(file))
		finish(false,"Could not save the file.")
		return
	finish(true,"")

func cancel():
	if !request:return
	request.cancel_request()
	if transfer and ui.api.token:
		ui.api.request("/Videos/ActiveEncodings?deviceId="+ui.api.device.uri_encode()+"&playSessionId="+transfer,HTTPClient.METHOD_DELETE)
	finish(false,"Download cancelled.")

func finish(success,message):
	request.queue_free()
	request=null
	if FileAccess.file_exists(partial):DirAccess.remove_absolute(partial)
	transfer=""
	error=message
	if success and remaining:
		download(remaining.pop_front(),batch_convert,true)
		return
	remaining.clear()
	if ui.current and ui.current[0]=="Offline":ui.go(ui.current,false,true)
	else:ui.toast("Download complete" if success else message)
	finished.emit(success)
