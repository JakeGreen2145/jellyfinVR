extends Node3D

# Static architecture in metres. Repeated elements share meshes and materials.
const NAMES=["Void","Cinema","Living room","Outdoors"]
var materials={}
var cube=BoxMesh.new()
var mode=""
var frames=[]
var gallery=[]
var start=0
var ui

func reset_room():
	for child in get_children():
		remove_child(child)
		child.queue_free()
	frames.clear()

func block(pos,dimensions,tint,parent=self):
	var node=MeshInstance3D.new()
	parent.add_child(node)
	node.position=pos
	node.mesh=cube
	node.scale=dimensions
	if !materials.has(tint):
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://interior.gdshader")
		mat.set_shader_parameter("tint",Color(tint))
		mat.set_shader_parameter("lounge",mode=="Living room")
		mat.set_shader_parameter("cinema",mode=="Cinema")
		materials[tint]=mat
	node.material_override=materials[tint]
	return node

func build(key):
	reset_room()
	materials.clear()
	mode=key
	gallery=[]
	if key=="Void":return
	preload("res://scenery.gd").new().build(self,key)

func show_photos(photos,index):
	build("Gallery")
	gallery=photos
	start=clampi(index-3,0,maxi(0,photos.size()-7))
	for i in mini(7,photos.size()):
		var item=photos[start+i]
		var angle=(i-(mini(7,photos.size())-1)*0.5)*0.78
		var frame=Node3D.new()
		add_child(frame)
		frame.rotation.y=-angle
		frame.position=-frame.basis.z*2.7
		frame.set_meta("index",start+i)
		frames.append(frame)
		block(Vector3(0,0,0),Vector3(2.03,1.78,0.12),"171921",frame)
		block(Vector3(0,0,0.086),Vector3(1.88,1.38,0.07),"a18764",frame)
		block(Vector3(0,0,0.13),Vector3(1.84,1.34,0.03),"121216",frame)
		block(Vector3(0,0.91,0.13),Vector3(1.26,0.022,0.12),"f7d5a7",frame)
		var image=MeshInstance3D.new()
		frame.add_child(image)
		image.mesh=QuadMesh.new()
		image.position.z=0.16
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		image.material_override=mat
		image.hide()
		var loader=TextureRect.new()
		frame.add_child(loader)
		loader.hide()
		loader.set_meta("on_art",func(texture):
			if texture:
				mat.albedo_texture=texture
				var size=texture.get_size()
				image.mesh.size=size*minf(1.72/size.x,1.22/size.y)
				image.show())
		ui.api.art(loader,item,1536)
		var label=Label3D.new()
		label.outline_size=9
		label.modulate=Color("f4e3cc")
		frame.add_child(label)
		label.text="%02d   /   %s"%[start+i+1,item.Name.left(37)]
		label.font=ui.bold
		label.font_size=48
		label.pixel_size=0.00125
		label.position=Vector3(0,-0.81,0.16)
	var tip=Label3D.new()
	add_child(tip)
	tip.text="Stick to turn   ·   Trigger to open   ·   B / Y to exit"
	tip.font=ui.bold
	tip.position=Vector3(0,-1.07,-2.4)
	tip.pixel_size=0.0014

func photo_hit(origin,ray):
	for frame in frames:
		var hit=Plane(Vector3.BACK,0.16).intersects_ray(frame.to_local(origin),frame.global_basis.inverse()*ray)
		if hit!=null and abs(hit.x)<0.94 and abs(hit.y)<0.69:return frame.get_meta("index")
	return -1
