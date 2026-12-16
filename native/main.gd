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

func button(key,hand):
	active_hand=hand
	if key=="by_button": ui.back()
	if key=="grip_click": recenter()
	if key=="ax_button": ui.toggle_play()

func click(index,down):
	var event=InputEventMouseButton.new()
	event.position=last
	event.global_position=last
	event.button_index=index
	event.pressed=down
	panel.push_input(event,true)

func _process(delta):
	if !screen: return
	var cinema=ui.player and !ui.controls.visible
	screen.material_override.set_shader_parameter("stereo",ui.stereo if cinema else 0)
	pointer.modulate.a=0 if cinema else 1
	center_delay+=delta
	if pending_center and (head.position.length()>0.01 or center_delay>1.5):
		var forward=-head.global_basis.z
		screen.global_position=head.global_position+forward*float(api.settings.get_value("app","distance",2.3))
		screen.look_at(head.global_position,Vector3.UP,true)
		pending_center=false
	var hand=active_hand
	for h in hands:
		if h.get_is_active() and (!hand or !hand.get_is_active() or h.get_float("trigger")>0.35 or h.get_vector2("primary").length()>0.4):
			hand=h
	active_hand=hand
	var ray=hand if hand and hand.get_is_active() else head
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
			var stick=hand.get_vector2("primary")
			ui.scroll_by(Vector2(stick.x,-stick.y)*delta*1100)
	var down=ray!=head and (hand.get_float("trigger")>0.65 or hand.is_button_pressed("trigger_click") or hand.is_button_pressed("select_button"))
	if down!=held and (!down or pointer.visible):
		held=down
		click(MOUSE_BUTTON_LEFT,held)
