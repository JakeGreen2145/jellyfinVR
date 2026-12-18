extends Node3D

var studio
var simulate=false
var screen: MeshInstance3D
var head: XRCamera3D
var panel: SubViewport
var pointer: Panel
var hands=[]
var active_hand
var hovered
var held=false
var last=Vector2.ZERO
var row
var room
var book_held=false
var deck=false
var original=Transform3D.IDENTITY
var stick_ready=true
var gallery_index=0
var shelf_hand
var depth
var effects
var dome:MeshInstance3D
var spill:MeshInstance3D
var anchor=Vector3.ZERO
var pull_target=[]
var pull_origin=Vector3.ZERO
var grip_count=0
var grip_time=0.0
var grip_moved=false
var initial_aim:Vector3
var initial_screen:Vector3
var initial_gap=0.0
var initial_scale=1.0
var row_pressed=false
var pending_center=true
var center_delay=0.0
var ui
var api=preload("res://server.gd").new()

func _ready():
	add_child(api)
	ui=preload("res://library.gd").new()
	ui.api=api
	var xr=XRServer.find_interface("OpenXR")
	if simulate or (xr and xr.is_initialized()):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr=!simulate
		var rig=XROrigin3D.new()
		add_child(rig)
		head=XRCamera3D.new()
		rig.add_child(head)
		panel=SubViewport.new()
		panel.size=Vector2i(1920,1080)
		panel.size_2d_override=Vector2i(1600,900)
		panel.size_2d_override_stretch=true
		panel.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		add_child(panel)
		panel.add_child(ui)
		screen=MeshInstance3D.new()
		screen.mesh=QuadMesh.new()
		screen.mesh.size=Vector2(3.2,1.8)
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://theater.gdshader")
		mat.set_shader_parameter("panel_texture",panel.get_texture())
		screen.material_override=mat
		add_child(screen)
		depth=SubViewport.new()
		depth.disable_3d=true
		depth.size=Vector2i(192,108)
		depth.render_target_update_mode=SubViewport.UPDATE_DISABLED
		add_child(depth)
		var inference=ColorRect.new()
		inference.size=depth.size
		inference.material=ShaderMaterial.new()
		inference.material.shader=preload("res://depth.gdshader")
		inference.material.set_shader_parameter("frame",panel.get_texture())
		depth.add_child(inference)
		mat.set_shader_parameter("depth_map",depth.get_texture())
		effects=preload("res://visualizer.gd").new()
		add_child(effects)
		spill=MeshInstance3D.new()
		spill.mesh=QuadMesh.new()
		spill.mesh.size=screen.mesh.size*2
		spill.position.z=-0.008
		spill.material_override=ShaderMaterial.new()
		spill.material_override.shader=preload("res://spill.gdshader")
		spill.material_override.set_shader_parameter("panel_texture",panel.get_texture())
		screen.add_child(spill)
		dome=MeshInstance3D.new()
		dome.mesh=SphereMesh.new()
		dome.mesh.radius=25
		dome.mesh.height=50
		dome.material_override=ShaderMaterial.new()
		dome.material_override.shader=preload("res://panorama.gdshader")
		dome.hide()
		add_child(dome)
		pointer=Panel.new()
		var ring=StyleBoxFlat.new()
		ring.bg_color=Color.WHITE
		ring.set_corner_radius_all(10)
		ring.set_border_width_all(3)
		ring.border_color=Color("009cd5")
		pointer.add_theme_stylebox_override("panel",ring)
		pointer.size=Vector2(18,18)
		pointer.mouse_filter=Control.MOUSE_FILTER_IGNORE
		pointer.z_index=100
		panel.add_child(pointer)
		row=preload("res://spatial_row.gd").new()
		add_child(row)
		ui.row_requested.connect(row.browse)
		ui.chapters_requested.connect(toggle_chapters)
		ui.page_changed.connect(on_navigation)
		for side in ["right_hand","left_hand"]:
			var hand=XRController3D.new()
			hand.tracker=side
			hand.pose="aim"
			rig.add_child(hand)
			hands.append(hand)
			hand.button_pressed.connect(button.bind(hand))
		XRServer.reference_frame_changed.connect(recenter)
	else:
		add_child(ui)
	ui.start(screen!=null)
	if row:
		row.setup(ui)
		room=preload("res://room.gd").new()
		room.ui=ui
		add_child(room)
		room.build(api.settings.get_value("app","room","Void"))
		studio=preload("res://studio.gd").new()
		add_child(studio)
		studio.setup(self)
		ui.room_requested.connect(choose_room)
		ui.gallery_requested.connect(show_gallery)
		ui.hold_requested.connect(hold_book)
		ui.leaf_turned.connect(flip_leaf)
		ui.deck_requested.connect(open_deck)
		ui.shelf_requested.connect(row.open_personal)
	ui.center_requested.connect(recenter)
	get_tree().auto_accept_quit=false

func _notification(what):
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and ui: ui.back()
	if what==NOTIFICATION_WM_CLOSE_REQUEST and ui:
		ui.shutdown()
		await get_tree().create_timer(0.35).timeout
		get_tree().quit()

func recenter():
	pending_center=true

func on_navigation():
	if !studio:return
	studio.close()
	studio.lounge.clear()
	if !api.token:studio.social.leave()
	if room and room.gallery:close_gallery()
	var keep_deck=deck and ui.current and ui.current[0]=="Player" and ui.current[1].get("MediaType")=="Audio"
	if deck or book_held:restore_panel()
	if keep_deck:reopen_deck.call_deferred()
	shelf_hand=null
	if row and row.visible and (row.chapter_mode or !ui.current or ui.current[0]!="Details"):
		row.dismiss()

func toggle_chapters():
	if row.visible:
		row.dismiss()
	elif ui.player:
		row.chapters()

func button(key,hand):
	active_hand=hand
	if key=="by_button":
		if ui.visualizing:
			ui.visualizing=false
			ui.controls.show()
			return
		if studio.opened():
			ui.back()
			return
		if room.gallery:close_gallery()
		elif deck or book_held:
			restore_panel()
			row.dismiss()
		elif row.visible:row.dismiss()
		else:ui.back()
	if key=="primary_click":
		if ui.visualizing:ui.next_visualizer()
		else:toggle_chapters()
	if key=="ax_button":ui.toggle_play()

func place(direction,factor):
	# Hold the horizon level even if the user rolls a controller.
	var yaw=atan2(-direction.x,-direction.z)
	var pitch=clampf(asin(clampf(direction.normalized().y,-1,1)),-1.48,1.48)
	var orientation=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	if studio and studio.reclined:
		orientation=Basis(Quaternion(-head.global_basis.z,direction.normalized()))*head.global_basis
	var distance=float(api.settings.get_value("app","distance",2.3))
	screen.global_transform=Transform3D(orientation.scaled(Vector3.ONE*clampf(factor,0.55,1.65)),anchor-orientation.z*distance)
	row.update_pose(screen,anchor)

func grip_step(count,aim,gap,delta):
	if count!=grip_count:
		if count==0:
			if grip_time<0.24 and !grip_moved:recenter()
		else:
			if grip_count==0:
				grip_time=0
				grip_moved=false
			if count==2:grip_moved=true
			initial_aim=aim
			initial_screen=-screen.global_basis.z.normalized()
			initial_gap=maxf(gap,0.12)
			initial_scale=screen.scale.x
		grip_count=count
	if !count:return
	grip_time+=delta
	if count==2:
		place(initial_screen,initial_scale*gap/initial_gap)
	elif grip_time>0.2 or initial_aim.angle_to(aim)>0.055:
		grip_moved=true
		place(Quaternion(initial_aim,aim)*initial_screen,initial_scale)

func begin_pull(control,origin):
	while control and !control.has_meta("pull_row"):
		control=control.get_parent()
	if control:
		pull_target=control.get_meta("pull_row")
		pull_origin=origin

func pull_step(origin):
	if pull_target.is_empty():return false
	if pull_origin.distance_to(anchor)-origin.distance_to(anchor)>=0.10:
		row.browse(pull_target[0],pull_target[1],pull_target[2])
		pull_target=[]
		return true
	return false

func read_grips(delta):
	var gripped=[]
	for h in hands:
		if h.get_is_active() and (h.is_button_pressed("grip_click") or h.get_float("grip")>0.6):
			gripped.append(h)
	if shelf_hand:
		if shelf_hand in gripped:row.drag(shelf_hand.global_position,-shelf_hand.global_basis.z)
		else:
			row.drop()
			shelf_hand=null
		return
	if grip_count==0 and gripped.size()==1 and gripped[0]==active_hand and row.visible and row.grab():
		shelf_hand=active_hand
		return
	if deck:return
	var aim=-gripped[0].global_basis.z.normalized() if gripped else Vector3.FORWARD
	var gap=gripped[0].global_position.distance_to(gripped[1].global_position) if gripped.size()==2 else 0.0
	if gripped.size()!=1:pull_target=[]
	elif grip_count==0 and pointer.visible and gripped[0]==active_hand and !held:
		begin_pull(panel.gui_get_hovered_control(),gripped[0].global_position)
	if gripped.size()==1 and (!pull_target.is_empty() or grip_count==-1):
		if pull_step(gripped[0].global_position):
			gripped[0].trigger_haptic_pulse("haptic",0.0,0.45,0.05,0.0)
		grip_count=-1
		grip_moved=true
		return
	grip_step(gripped.size(),aim,gap,delta)

func click(index,down):
	var event=InputEventMouseButton.new()
	event.position=last
	event.global_position=last
	event.button_index=index
	event.pressed=down
	panel.push_input(event,true)

func update_cinema(delta):
	var cinema=ui.player and !ui.controls.visible
	var texture=ui.player.get_texture() if cinema and ui.projection!=0 else null
	dome.visible=texture!=null
	effects.visible=cinema and ui.visualizing
	if effects.visible:
		effects.global_transform=Transform3D(screen.global_basis.orthonormalized().scaled(effects.scale),anchor)
		effects.update(delta,ui.player.is_playing(),ui.visualizer_mode)
	room.visible=!dome.visible and !effects.visible
	screen.visible=room.visible and !room.gallery
	if studio.mixed and !room.gallery:room.visible=false
	var inference=cinema and ui.stereo==3 and screen.visible
	depth.render_target_update_mode=SubViewport.UPDATE_ALWAYS if inference else SubViewport.UPDATE_DISABLED
	screen.material_override.set_shader_parameter("strength",ui.depth_amount)
	var reactive=room.visible and ui.player and api.settings.get_value("app","spill",true)
	for material in room.materials.values():
		material.set_shader_parameter("origin",room.global_position)
		if material.get_shader_parameter("reactive")!=reactive:
			material.set_shader_parameter("reactive",reactive)
			material.set_shader_parameter("screen_light",panel.get_texture() if reactive else null)
		if reactive:material.set_shader_parameter("packing",ui.stereo if cinema else 0)
	if dome.visible:
		dome.global_transform=Transform3D(screen.global_basis.orthonormalized(),head.global_position)
		dome.material_override.set_shader_parameter("movie",texture)
		dome.material_override.set_shader_parameter("hemisphere",ui.projection==1)
		dome.material_override.set_shader_parameter("stereo",ui.stereo)
	elif dome.material_override.get_shader_parameter("movie")!=null:
		dome.material_override.set_shader_parameter("movie",null)
	spill.visible=!deck and !book_held and !dome.visible and api.settings.get_value("app","spill",true)
	spill.material_override.set_shader_parameter("stereo",ui.stereo if cinema else 0)
	screen.material_override.set_shader_parameter("stereo",ui.stereo if cinema else 0)
	pointer.modulate.a=0 if cinema else 1

func _process(delta):
	if !screen:return
	update_cinema(delta)
	studio.update(delta)
	center_delay+=delta
	if pending_center and (head.position.length()>0.01 or center_delay>1.5):
		anchor=head.global_position
		room.global_position=anchor
		place(-head.global_basis.z,1.0)
		pending_center=false
	if studio.gesture():
		if held:
			held=false
			click(MOUSE_BUTTON_LEFT,false)
		return
	if book_held:position_book()
	elif !room.gallery:read_grips(delta)
	if grip_count or shelf_hand:
		row_pressed=true
		pointer.hide()
		row.reticle.hide()
		if held:
			held=false
			click(MOUSE_BUTTON_LEFT,false)
		return
	var hand=active_hand
	for h in hands:
		if h.get_is_active() and (!hand or !hand.get_is_active() or h.get_float("trigger")>0.35 or h.get_vector2("primary").length()>0.4):
			hand=h
	active_hand=hand
	var ray=hand if hand and hand.get_is_active() else head
	var down=ray!=head and (hand.get_float("trigger")>0.65 or hand.is_button_pressed("trigger_click") or hand.is_button_pressed("select_button"))
	var stick=hand.get_vector2("primary") if ray!=head else Vector2.ZERO
	if studio.aiming:
		ray=studio.hand_ray
		down=studio.pinch[studio.selected]
		stick=Vector2.ZERO
	if studio.lounge.aim(ray,down):
		row_pressed=down
		return
	if !down:row_pressed=false
	if mode_input(ray,down,stick):return
	if row.visible and !held:
		row.browse_stick(stick.x)
		var previous=row.focus_index
		if row.point(ray.global_position,-ray.global_basis.z,delta):
			pointer.hide()
			if !studio.aiming and ray!=head and previous!=row.focus_index:
				hand.trigger_haptic_pulse("haptic",0.0,0.2,0.025,0.0)
			if down and !row_pressed:
				row_pressed=true
				row.select_focused()
			return
	if row_pressed:return
	if dome.visible or effects.visible or (ui.player and !ui.controls.visible and (down or ray==head or ui.stereo==3)):
		if down and (!effects.visible or !studio.aiming or studio.selected==1):
			ui.visualizing=false
			ui.controls.show()
			ui.idle=0
			row_pressed=true
		return
	var hit=Plane(Vector3.BACK,0).intersects_ray(screen.to_local(ray.global_position),screen.global_basis.inverse()*-ray.global_basis.z)
	pointer.visible=hit!=null and abs(hit.x)<=1.6 and abs(hit.y)<=0.9
	if pointer.visible:
		var pos=Vector2(800+hit.x*500,450-hit.y*500)
		if !held and last.distance_to(pos)<24 and !down:
			pos=last.lerp(pos,1.0-exp(-delta*38.0))
		pointer.position=pos-Vector2(9,9)
		var motion=InputEventMouseMotion.new()
		motion.relative=pos-last
		motion.position=pos
		motion.global_position=pos
		motion.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
		last=pos
		panel.push_input(motion,true)
		var target=panel.gui_get_hovered_control()
		var actionable=target is BaseButton or target is LineEdit or target is Range
		if target!=hovered:
			hovered=target
			if actionable and !studio.aiming and ray!=head and !held and pointer.modulate.a>0:
				hand.trigger_haptic_pulse("haptic",0.0,0.13,0.014,0.0)
		pointer.pivot_offset=Vector2(9,9)
		pointer.scale=Vector2.ONE*(0.7 if down else (1.2 if actionable else 0.92))
		if ray!=head and !studio.opened() and stick.length()>0.23:
			ui.scroll_by(Vector2(stick.x,-stick.y)*stick.length()*delta*1250)
	if down!=held and (!down or pointer.visible):
		held=down
		click(MOUSE_BUTTON_LEFT,held)

func choose_room(key):
	if !key in room.NAMES:return
	api.save("active_pack",{})
	studio.apply_pack()
	api.save("room",key)
	room.build(key)
	if ui.current and ui.current[0]=="Settings":ui.go(ui.current,false,true)

func show_gallery(index):
	if !ui.queue:return
	row.dismiss()
	ui.slideshow=false
	gallery_index=clampi(index,0,ui.queue.size()-1)
	room.show_photos(ui.queue,gallery_index)
	orient_gallery()
	pointer.hide()
	screen.hide()

func orient_gallery():
	var slot=gallery_index-room.start
	var angle=(slot-(room.frames.size()-1)*0.5)*0.78
	room.global_transform=Transform3D(screen.global_basis.orthonormalized()*Basis(Vector3.UP,angle),anchor)

func step_gallery(step):
	var index=clampi(gallery_index+step,0,room.gallery.size()-1)
	if index<room.start or index>=room.start+room.frames.size():show_gallery(index)
	else:
		gallery_index=index
		orient_gallery()

func close_gallery():
	room.global_transform=Transform3D(Basis.IDENTITY,anchor)
	room.build(api.settings.get_value("app","room","Void"))
	studio.apply_pack()
	screen.show()

func hold_book():
	if book_held:
		restore_panel()
		return
	original=screen.global_transform
	book_held=true
	var cover=room.block(Vector3(0,0,-0.038),Vector3(3.31,1.91,0.065),"663825",screen)
	cover.name="Cover"
	room.block(Vector3(0,0,0.42),Vector3(0.98,0.97,0.28),"dacbb1",cover)
	ui.set_book_layout(true)
	position_book()

func flip_leaf(step):
	if !book_held:return
	var hinge=Node3D.new()
	screen.add_child(hinge)
	hinge.position.z=0.008
	room.block(Vector3(0.79*step,-0.1,0),Vector3(1.58,1.58,0.008),"f2e7d4",hinge)
	var tween=hinge.create_tween()
	tween.tween_property(hinge,"rotation:y",-PI*step,0.32).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(hinge.queue_free)

func position_book():
	var left=hands[1]
	var pose=left.global_transform if left.get_is_active() else head.global_transform
	var center=pose.origin+pose.basis*Vector3(0.19,0.06,-0.16) if left.get_is_active() else pose.origin+pose.basis*Vector3(0,-0.13,-0.58)
	place_book(center)

func place_book(center):
	if center.distance_to(head.global_position)<0.18:return
	var forward=head.global_position.direction_to(center)
	if abs(forward.y)>0.98:return
	screen.global_transform=Transform3D(Basis.looking_at(forward).scaled(Vector3.ONE*0.176),center)

func reopen_deck():
	if ui.player and ui.playing.get("MediaType")=="Audio" and !deck:open_deck()

func open_deck():
	if deck:
		restore_panel()
		row.dismiss()
		return
	original=screen.global_transform
	deck=true
	ui.show_mixer(true)
	var basis=screen.global_basis.orthonormalized()
	screen.global_transform=Transform3D(basis.scaled(Vector3.ONE*0.32),anchor-basis.z*1.18+basis.y*0.08)
	if ui.queue:
		row.update_pose(screen,anchor)
		row.browse("Now playing",ui.queue,maxi(0,ui.queue.find(ui.playing)))
		row.selected_id=ui.playing.Id
		row.rebuild()

func restore_panel():
	if !book_held and !deck:return
	if book_held:
		var cover=screen.get_node_or_null("Cover")
		if cover:
			screen.remove_child(cover)
			cover.queue_free()
		if ui.current and ui.current[0]=="Read" and is_instance_valid(ui.reader):ui.set_book_layout(false)
	book_held=false
	if deck and ui.player:ui.show_mixer(false)
	deck=false
	screen.global_transform=original
	row.update_pose(screen,anchor)

func mode_input(ray,down,stick):
	if room.gallery:
		if abs(stick.x)<0.35:stick_ready=true
		if stick_ready and abs(stick.x)>0.7:
			step_gallery(int(sign(stick.x)))
			stick_ready=false
		if down and !row_pressed:
			row_pressed=true
			var hit=room.photo_hit(ray.global_position,-ray.global_basis.z)
			if hit>=0:
				var item=room.gallery[hit]
				close_gallery()
				ui.go(["Photo",item],false,ui.current[0]=="Photo")
		return true
	if book_held:
		if abs(stick.x)<0.35:stick_ready=true
		if stick_ready and abs(stick.x)>0.7:
			ui.turn_page(int(sign(stick.x)))
			stick_ready=false
	return false
