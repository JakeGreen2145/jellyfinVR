extends Node

# Decode at most two previews concurrently. Keep VLC requests alive until
# their callbacks arrive, but never retain the controls from an old page.
var cache={}
var waiting={}
var jobs=[]
var running={}
var serial=0

func fill(target,texture):
	target.texture=texture
	if target.has_meta("on_art"):target.get_meta("on_art").call(texture)
	if target.has_meta("redraw_once") and target.is_inside_tree():
		target.get_viewport().render_target_update_mode=SubViewport.UPDATE_ONCE

func request(target,item,path,width):
	var key=path+"|"+str(FileAccess.get_modified_time(path))+"|"+str(width)
	if cache.has(key):
		fill(target,cache[key])
		return
	if waiting.has(key):
		waiting[key].append(weakref(target))
		return
	waiting[key]=[weakref(target)]
	jobs.append([key,path,item.Type,width,item.get("Manifest","")])
	pump.call_deferred()

func pump():
	while jobs and running.size()<2:
		var job=jobs.pop_front()
		var key=job[0]
		if !waiting[key].any(func(ref):return ref.get_ref()!=null):
			waiting.erase(key)
			continue
		serial+=1
		running[serial]=job
		start(serial,job)
		return

func start(id,job):
	var path=job[1]
	var kind=job[2]
	var sources=[]
	if kind=="Photo":sources.append(path)
	elif job[4]:
		sources.append(job[4].get_basename()+".art")
	else:
		for ext in ["jpg","png","webp","jpeg"]:
			sources.append(path.get_basename()+"."+ext)
			sources.append(path.get_basename()+"-poster."+ext)
			if kind=="Audio":
				for name in ["cover","folder","AlbumArt"]:sources.append(path.get_base_dir().path_join(name+"."+ext))
	for file in sources:
		if !FileAccess.file_exists(file):continue
		var image=Image.new()
		var result=image.load_jpg_from_buffer(FileAccess.get_file_as_bytes(file)) if file.ends_with(".art") else image.load(file)
		if result==OK:
			complete(id,image)
			return
	if kind not in ["Video","Audio"]:
		complete(id,null)
		return
	var media=VLCMedia.load_from_file(ProjectSettings.globalize_path(path))
	if !media:
		complete(id,null)
		return
	job.append(media)
	job.append(Time.get_ticks_msec()+5500)
	if kind=="Video":
		media.thumbnail_generated.connect(picture.bind(id),CONNECT_ONE_SHOT)
		job.append(media.thumbnail_request_by_pos(0.21,0,640,360,true,VLCPicture.TYPE_RGBA,4500))
	else:
		media.attached_thumbnails_found.connect(attached.bind(id),CONNECT_ONE_SHOT)
		media.parsed_changed.connect(parsed.bind(id))
		media.parse_request(VLCMedia.PARSE_FLAG_PARSE_LOCAL|VLCMedia.PARSE_FLAG_FETCH_LOCAL,3500)

func _process(_delta):
	for id in running.keys():
		var job=running[id]
		if job.size()>6 and Time.get_ticks_msec()>job[6]:complete(id,null)

func parsed(state,id):
	if state!=VLCMedia.PARSED_STATUS_PENDING:finish_parse.call_deferred(id)

func finish_parse(id):
	if !running.has(id):return
	var url=running[id][5].get_meta(VLCMedia.META_ARTWORK_URL)
	var image=Image.new()
	if url and url.begins_with("file://"):
		var file=url.trim_prefix("file://").uri_decode()
		if OS.get_name()=="Windows":file=file.trim_prefix("/")
		if FileAccess.file_exists(file) and image.load(file)==OK:
			complete(id,image)
			return
	complete(id,null)

func attached(pictures,id):
	if pictures:picture(pictures[0],id)

func picture(pic,id):
	if running.has(id):complete.call_deferred(id,pic.to_image() if pic else null)

func complete(id,image):
	if !running.has(id):return
	var job=running[id]
	var key=job[0]
	running.erase(id)
	if image and !image.is_empty():
		var width=job[3]
		if image.get_width()>width:image.resize(width,maxi(1,int(float(image.get_height())*width/image.get_width())))
		var texture=ImageTexture.create_from_image(image)
		if width<=720:
			if cache.size()>=54:cache.erase(cache.keys()[0])
			cache[key]=texture
		for ref in waiting[key]:
			var target=ref.get_ref()
			if target:fill(target,texture)
	waiting.erase(key)
	pump.call_deferred()
