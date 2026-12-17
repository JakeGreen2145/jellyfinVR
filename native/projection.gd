extends RefCounted

# Use library metadata first, then conventional release tags. Never infer VR
# from the aspect ratio alone (ordinary widescreen films can also be 2:1).
static func detect(item,path=""):
	var sources=item.get("MediaSources",[])
	var src=sources[0] if sources else {}
	var tags=[item.Name,path.get_file(),str(src.get("Path","")).get_file(),item.get("Projection",""),src.get("Projection","")]
	for stream in item.get("MediaStreams",src.get("MediaStreams",[])):
		if stream.get("Type")=="Video":tags.append(stream.get("Projection",""))
	tags.append_array(item.get("Tags",[]))
	var name=" "+(" ".join(tags)).to_lower()+" "
	var re=RegEx.new()
	re.compile("[^a-z0-9]+")
	name=re.sub(name," ",true)
	var projection=0
	var stereo=0
	for token in name.split(" "):
		if token in ["360","vr360","360vr","equirectangular","360sbs","360tb"]:projection=2
		if token in ["vr180","180vr","180sbs","180tb"] or " vr 180 " in name:projection=1
		if token in ["sbs","hsbs","fsbs","lr","180sbs","360sbs"] or " side by side " in name:stereo=1
		if token in ["tb","htab","ftab","ou","hou","180tb","360tb"] or " top bottom " in name or " over under " in name:stereo=2
	match item.get("Video3DFormat",src.get("Video3DFormat","")):
		"HalfSideBySide","FullSideBySide":stereo=1
		"HalfTopAndBottom","FullTopAndBottom":stereo=2
	if path and path.get_extension().to_lower() in ["mp4","mov","m4v"]:
		var meta=boxes(path)
		if !projection:projection=meta.x
		if !stereo:stereo=meta.y
	return Vector2i(projection,stereo)

# Skip mdat, including large and extended-size boxes. Only visit known
# containers, with depth and count limits for malformed local files.
static func boxes(path):
	var file=FileAccess.open(path,FileAccess.READ)
	if !file:return Vector2i.ZERO
	file.big_endian=true
	var limits=[file.get_length()]
	var layout=Vector2i.ZERO
	for count in 2048:
		if !limits:break
		var start=file.get_position()
		if start+8>limits.back():
			file.seek(limits.pop_back())
			continue
		var size=file.get_32()
		var tag=file.get_buffer(4).get_string_from_ascii()
		if size==1:size=file.get_64()
		if size==0:size=limits.back()-start
		if size<file.get_position()-start or size>limits.back()-start:break
		var end=start+size
		var skip=-1
		match tag:
			"moov","trak","mdia","minf","stbl","sv3d","proj":skip=0
			"stsd":skip=8
			"avc1","avc3","hev1","hvc1","vp09","av01":skip=78
			"st3d":
				if file.get_position()+5<=end:
					file.get_32()
					var packing=file.get_8()
					if packing in [1,2]:layout.y=3-packing
			"equi":
				if file.get_position()+20<=end:
					file.get_32()
					file.get_64()
					var left=file.get_32()
					var right=file.get_32()
					layout.x=1 if abs(left+right-2147483648)<1048576 else 2
		if skip>=0 and file.get_position()+skip<end and limits.size()<16:
			limits.append(end)
			file.seek(file.get_position()+skip)
		else:file.seek(end)
	return layout
