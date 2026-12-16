extends Node3D

var simulate=false
var screen: MeshInstance3D
var head: XRCamera3D
var panel: SubViewport
var pointer: Panel
var hands=[]
var active_hand
var held=false
var last=Vector2.ZERO
var row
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
	if row:row.setup(ui)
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
		if row.visible:row.dismiss()
		else:ui.back()
	if key=="primary_click":toggle_chapters()
	if key=="ax_button":ui.toggle_play()

func place(direction,factor):
	# Hold the horizon level even if the user rolls a controller.
	var yaw=atan2(-direction.x,-direction.z)
	var pitch=clampf(asin(clampf(direction.normalized().y,-1,1)),-1.48,1.48)
	var orientation=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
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

func update_cinema():
	var cinema=ui.player and !ui.controls.visible
	var texture=ui.player.get_texture() if cinema and ui.projection!=0 else null
	dome.visible=texture!=null
	screen.visible=!dome.visible
	if dome.visible:
		dome.global_transform=Transform3D(screen.global_basis.orthonormalized(),head.global_position)
		dome.material_override.set_shader_parameter("movie",texture)
		dome.material_override.set_shader_parameter("hemisphere",ui.projection==1)
		dome.material_override.set_shader_parameter("stereo",ui.stereo)
	elif dome.material_override.get_shader_parameter("movie")!=null:
		dome.material_override.set_shader_parameter("movie",null)
	spill.visible=!dome.visible and api.settings.get_value("app","spill",true)
	spill.material_override.set_shader_parameter("stereo",ui.stereo if cinema else 0)
	screen.material_override.set_shader_parameter("stereo",ui.stereo if cinema else 0)
	pointer.modulate.a=0 if cinema else 1

func _process(delta):
	if !screen:return
	update_cinema()
	center_delay+=delta
	if pending_center and (head.position.length()>0.01 or center_delay>1.5):
		anchor=head.global_position
		place(-head.global_basis.z,1.0)
		pending_center=false
	read_grips(delta)
	if grip_count:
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
	if !down:row_pressed=false
	if row.visible and !held:
		row.browse_stick(stick.x)
		var previous=row.focus_index
		if row.point(ray.global_position,-ray.global_basis.z,delta):
			pointer.hide()
			if ray!=head and previous!=row.focus_index:
				hand.trigger_haptic_pulse("haptic",0.0,0.2,0.025,0.0)
			if down and !row_pressed:
				row_pressed=true
				row.select_focused()
			return
	if row_pressed:return
	if dome.visible:
		if down:
			ui.controls.show()
			ui.idle=0
			row_pressed=true
		return
	var hit=Plane(Vector3.BACK,0).intersects_ray(screen.to_local(ray.global_position),screen.global_basis.inverse()*-ray.global_basis.z)
	pointer.visible=hit!=null and abs(hit.x)<=1.6 and abs(hit.y)<=0.9
	if pointer.visible:
		var pos=Vector2(800+hit.x*500,450-hit.y*500)
		pointer.position=pos-Vector2(9,9)
		var motion=InputEventMouseMotion.new()
		motion.relative=pos-last
		motion.position=pos
		motion.global_position=pos
		motion.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
		last=pos
		panel.push_input(motion,true)
		if ray!=head:
			ui.scroll_by(Vector2(stick.x,-stick.y)*delta*1100)
	if down!=held and (!down or pointer.visible):
		held=down
		click(MOUSE_BUTTON_LEFT,held)
