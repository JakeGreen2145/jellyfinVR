extends Node3D

# Each card occupies its own plane in tracking space. Only seven are allocated,
# even for long chapter lists. Images redraw once when the request completes.
const Upstream = preload("res://upstream.gd")
const HALF_WINDOW = 3
const RADIUS = 1.32
const STEP = 0.305
const WIDTH = 0.382
const HEIGHT = 0.272

var ui
var items=[]
var cards=[]
var focus_index=-1
var center_index=0
var chapter_mode=false
var chapter_player
var current_chapter=-1
var stick_ready=true
var caption
var reticle
var caption_text=""
var selected_id=""
var personal=false
var sleeves=false
var dragging=-1
var carried
var drop_index=-1

func open_personal():
	var saved=ui.saved_shelf()
	if !saved:
		ui.toast("Grip a cover on a pulled row or choose Save to shelf.")
		return
	browse("My shelf",saved)
	personal=true
	set_caption()

func grab():
	if focus_index<0 or chapter_mode or ui.api.local_path(items[focus_index]):return false
	if !personal:
		ui.shelve(items[focus_index])
		ui.toast("Saved to shelf")
		return true
	dragging=focus_index
	drop_index=focus_index
	for tile in cards:
		if tile.get_meta("index")==dragging:
			carried=tile
			break
	set_caption()
	return true

func drag(origin,direction):
	if dragging<0:return
	var local=to_local(origin+direction*RADIUS)
	var angle=atan2(local.x,-local.z)
	var slot=clampi(roundi(angle/STEP+(cards.size()-1)*0.5),0,cards.size()-1)
	drop_index=cards[slot].get_meta("index")
	carried.rotation.y=-angle
	carried.position=-carried.basis.z*(RADIUS-0.18)
	carried.position.y=clampf(local.y,-0.14,0.25)
	set_caption()

func drop():
	if dragging<0:return
	var item=items.pop_at(dragging)
	items.insert(drop_index,item)
	ui.store_shelf(items)
	dragging=-1
	carried=null
	rebuild()


func clear_cards():
	for card in cards:
		remove_child(card)
		card.queue_free()
	cards.clear()
	focus_index=-1

func dismiss():
	visible=false
	personal=false
	sleeves=false
	dragging=-1
	carried=null
	clear_cards()
	items=[]
	chapter_mode=false
	chapter_player=null
	current_chapter=-1
	selected_id=""
	if caption:caption.hide()
	if reticle:reticle.hide()

func setup(client):
	ui=client
	caption=Label3D.new()
	caption.font=ui.bold
	caption.font_size=40
	caption.pixel_size=0.00087
	caption.outline_size=10
	caption.outline_modulate=Color("070914")
	add_child(caption)
	reticle=MeshInstance3D.new()
	reticle.mesh=SphereMesh.new()
	reticle.mesh.radius=0.008
	reticle.mesh.height=0.016
	reticle.mesh.radial_segments=12
	reticle.mesh.rings=6
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color.WHITE
	reticle.material_override=mat
	add_child(reticle)
	dismiss()

func browse(title,entries,start=-1):
	dismiss()
	if entries.is_empty():return
	items=entries
	sleeves=items.all(func(it):return it.Type in ["Audio","MusicAlbum"])
	caption_text=title
	center_index=start if start>=0 else mini(HALF_WINDOW,items.size()/2)
	rebuild()

func chapters():
	dismiss()
	if !ui.player or !ui.player.is_seekable():
		ui.toast("Seeking is unavailable for this stream.")
		return
	var duration_ms=ui.player.get_length()
	var chapters_list=ui.playing.get("Chapters",[])
	if chapters_list.size()>1:
		for i in chapters_list.size():
			var chapter=chapters_list[i]
			var ms=int(chapter.get("StartPositionTicks",0)/10000.0)
			if ms<0 or (duration_ms>0 and ms>=duration_ms):continue
			items.append({"Name":chapter.get("Name","Chapter %d"%(i+1)),"ms":ms,"index":i,"tag":chapter.get("ImageTag","")})
	if items.size()<2:
		items=[]
		if duration_ms<=0:
			ui.toast("No chapter information available.")
			return
		# A uniformly spaced time ruler stays useful on chapterless media.
		var count=clampi(ceili(duration_ms/300000.0),7,60)
		for i in count:
			items.append({"Name":ui.playing.Name,"ms":int(duration_ms*i/float(count)),"index":i,"tag":""})
		caption_text="Timeline"
	else:
		caption_text="Chapters"
	chapter_mode=true
	chapter_player=ui.player
	current_chapter=chapter_at(ui.player.get_time())
	center_index=current_chapter
	rebuild()

func chapter_at(ms):
	var index=0
	for i in items.size():
		if items[i].ms<=ms:index=i
	return index

func update_pose(screen,eye):
	# Keep the row just below the lower screen edge. The eye is sampled only
	# while placing the screen, so users can lean toward or around the cards.
	var height=screen.mesh.size.y*screen.scale.y*0.5
	var tilt=atan2(height,screen.global_position.distance_to(eye))+0.174
	global_transform=Transform3D(screen.global_basis.orthonormalized()*Basis(Vector3.RIGHT,-tilt),eye)

func rebuild():
	clear_cards()
	visible=true
	caption.show()
	reticle.hide()
	var first=clampi(center_index-HALF_WINDOW,0,maxi(0,items.size()-7))
	var count=mini(7,items.size())
	for slot in count:
		var index=first+slot
		var angle=(slot-(count-1)*0.5)*STEP
		var tile=MeshInstance3D.new()
		tile.mesh=QuadMesh.new()
		tile.mesh.size=Vector2(WIDTH,WIDTH if sleeves else HEIGHT)
		tile.rotation.y=-angle
		tile.position=-tile.basis.z*RADIUS
		tile.set_meta("index",index)
		add_child(tile)
		cards.append(tile)
		paint(tile,index)
	caption.position=Vector3(0,-0.25 if sleeves else -0.192,-RADIUS)
	set_caption()

func set_caption():
	if dragging>=0:
		caption.text="Release at position %d"%(drop_index+1)
		return
	if personal:
		caption.text="My shelf   ·   Grip to arrange   ·   Trigger to open"
		return
	var idx=focus_index if focus_index>=0 else (current_chapter if chapter_mode else center_index)
	if selected_id and focus_index<0:
		for i in items.size():
			if items[i].Id==selected_id:idx=i;break
	caption.text="%s    ·    %d / %d    ·    Stick to browse    ·    B / Y to close"%[caption_text,idx+1,items.size()]

func paint(tile,index):
	var entry=items[index]
	var vp=SubViewport.new()
	vp.size=Vector2i(480,480 if sleeves else 342)
	vp.disable_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	tile.add_child(vp)
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture=vp.get_texture()
	tile.material_override=mat
	if sleeves:
		var jacket=ui.box(vp,0,0,480,480,ui.surface)
		var artwork=ui.pic(jacket,6,6,468,468)
		artwork.set_meta("redraw_once",true)
		ui.api.art(artwork,entry,512)
		ui.wash(jacket,6,302,468,172,Color(0,0,0,0),Color(0,0,0,0.99),true)
		ui.label(jacket,entry.Name,23,385,430,45,29,Color.WHITE,true)
		ui.label(jacket,ui.subtitle(entry),23,430,330,37,22,Color.LIGHT_GRAY)
		tile.set_meta("frame",jacket)
		tile.set_meta("viewport",vp)
		tile.set_meta("badge",ui.label(jacket,"",331,430,135,37,20,ui.accent,true))
		highlight(tile)
		return
	var frame=ui.box(vp,0,0,480,342,ui.surface)
	var bg=ui.box(frame,5,5,470,332,ui.bg)
	var image=ui.pic(bg,0,0,470,232)
	image.set_meta("redraw_once",true)
	var second
	if chapter_mode:
		if entry.tag:
			var layout=Upstream.CHAPTER
			var path="/Items/%s/Images/%s/%d?maxWidth=%d&tag=%s&format=Jpg"%[ui.playing.Id,layout.imageType,entry.index,layout.imageWidth,str(entry.tag).uri_encode()]
			ui.api.request_art(image,path)
		else:
			ui.logo(bg,184,57,102)
		second=ui.duration(entry.ms/1000.0)
	else:
		ui.api.art(image,entry,512,"Backdrop")
		second=ui.subtitle(entry)
		var percent=entry.get("UserData",{}).get("PlayedPercentage",0)
		if percent>0:ui.box(bg,0,225,470*clampf(percent/100.0,0,1),7,ui.accent)
	ui.label(bg,entry.Name,18,236,436,49,29,ui.ink,true)
	ui.label(bg,second,18,282,434,40,24,ui.muted)
	tile.set_meta("frame",frame)
	tile.set_meta("viewport",vp)
	tile.set_meta("badge",ui.label(bg,"",220,282,230,40,21,ui.accent,true))
	tile.get_meta("badge").horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	highlight(tile)

func highlight(tile):
	var index=tile.get_meta("index")
	var chosen=index==current_chapter if chapter_mode else items[index].Id==selected_id
	var color=ui.accent if focus_index==index or chosen else ui.surface
	tile.get_meta("frame").add_theme_stylebox_override("panel",ui.style(color,0))
	tile.get_meta("badge").text=("PLAYING" if chapter_mode else "SELECTED") if chosen else ""
	tile.get_meta("viewport").render_target_update_mode=SubViewport.UPDATE_ONCE

func browse_stick(x):
	if abs(x)<0.32:stick_ready=true
	if !stick_ready or abs(x)<0.68:return
	stick_ready=false
	var next=clampi(center_index+int(sign(x))*5,0,items.size()-1)
	if next!=center_index:
		center_index=next
		rebuild()

func point(origin,direction,delta):
	if !visible:return false
	if chapter_mode:
		var now=chapter_at(chapter_player.get_time())
		if current_chapter!=now:
			current_chapter=now
			set_caption()
			for card in cards:highlight(card)
	var next=-1
	var nearest=INF
	for tile in cards:
		var index=tile.get_meta("index")
		var desired=RADIUS-(0.084 if index==focus_index else 0.0)
		tile.position=-tile.basis.z*lerpf(tile.position.length(),desired,1-exp(-16*delta))
		var hit=Plane(Vector3.BACK,0).intersects_ray(tile.to_local(origin),tile.global_basis.inverse()*direction)
		if hit==null or abs(hit.x)>WIDTH*0.5 or abs(hit.y)>(WIDTH if sleeves else HEIGHT)*0.5:continue
		var distance=tile.to_global(hit).distance_to(origin)
		if distance<nearest:
			nearest=distance
			next=index
			reticle.global_position=tile.to_global(hit+Vector3.BACK*0.008)
	reticle.visible=next>=0
	if next!=focus_index:
		focus_index=next
		for tile in cards:highlight(tile)
		set_caption()
	return next>=0

func select_focused():
	if focus_index<0:return
	var item=items[focus_index]
	if !chapter_mode and ui.api.local_path(item):
		ui.offline.open(item)
		return
	if chapter_mode:
		if ui.player==chapter_player and chapter_player.is_seekable():
			ui.seek_ms(item.ms)
			ui.last_report=10
		dismiss()
		return
	if sleeves and item.Type=="Audio":
		ui.queue=items.filter(func(it):return it.Type=="Audio")
		ui.go(["Player",item,0],false,ui.current[0]=="Player")
		return
	selected_id=item.Id
	set_caption()
	for tile in cards:highlight(tile)
	var group=items
	ui.open_item(item,group,true)
