extends RefCounted

# Presets are data only. Reconstruct a bounded set of built-in primitives.
static func valid(pack):
	if !(pack is Dictionary) or pack.get("version")!=1:return false
	var title=pack.get("title")
	if !(title is String) or title.length()>40 or title.strip_edges().is_empty():return false
	if !pack.get("room") in preload("res://room.gd").NAMES:return false
	if typeof(pack.get("world")) not in [TYPE_FLOAT,TYPE_INT]:return false
	if pack.world!=floor(pack.world) or pack.world<0 or pack.world>3:return false
	if !pack.get("furniture") is Array or pack.furniture.size()>200:return false
	for part in pack.furniture:
		if !(part is Array) or part.size()!=7:return false
		if !(part[6] is String) or part[6].length()!=6 or !Color.html_is_valid(part[6]):return false
		for i in 6:
			if typeof(part[i]) not in [TYPE_FLOAT,TYPE_INT] or !is_finite(part[i]) or abs(part[i])>12:return false
			if i>=3 and part[i]<0.01:return false
	for key in ["tempo","spread","tint"]:
		var value=pack.get(key)
		if typeof(value) not in [TYPE_FLOAT,TYPE_INT] or !is_finite(value) or value<0.1 or value>2:return false
	return true

static func decorate(room,pack):
	if !valid(pack):return
	for p in pack.furniture:
		room.block(Vector3(p[0],p[1],p[2]),Vector3(p[3],p[4],p[5]),p[6])

static func download(parent,url):
	if !url.begins_with("https://") and !url.begins_with("http://127.0.0.1:"):return {}
	var req=HTTPRequest.new()
	parent.add_child(req)
	req.body_size_limit=65536
	req.accept_gzip=false
	req.max_redirects=0
	req.timeout=12
	var result=[]
	if req.request(url)==OK:result=await req.request_completed
	req.queue_free()
	if !result or result[0]!=HTTPRequest.RESULT_SUCCESS or result[1]!=200:return {}
	var pack=JSON.parse_string(result[3].get_string_from_utf8())
	return pack if valid(pack) else {}
