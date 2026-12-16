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
		materials[tint]=mat
	node.material_override=materials[tint]
	return node

func build(key):
	reset_room()
	materials.clear()
	mode=key
	gallery=[]
	if key=="Void":return
	block(Vector3(0,-1.66,0),Vector3(15,0.08,16),"171522" if key=="Cinema" else "24242d")
	match key:
		"Cinema":
			block(Vector3(0,0,-5.5),Vector3(14,8,0.1),"180e20")
			for side in [-1,1]:
				for i in 24:
					block(Vector3(side*5.4,1,i*0.48-5.3),Vector3(0.4,6,0.49),"441529" if i%2 else "290f23")
				for i in 6:
					block(Vector3(side*3.8,-1.59,1.4*i-4),Vector3(0.08,0.03,0.9),"efa768")
			for row in 4:
				for seat in 9:
					var p=Vector3((seat-4)*0.81,-0.92+row*0.17,1.35+row*1.2)
					block(p,Vector3(0.7,1.1,0.23),"641b32")
					block(p+Vector3(0,-0.29,-0.3),Vector3(0.71,0.22,0.58),"371325")
			for i in 7:
				block(Vector3(0,3.25,i*1.6-5),Vector3(11,0.17,1.58),"241b30")
				block(Vector3(0,3.14,i*1.6-5),Vector3(7,0.03,0.024),"b77a54")
		"Living room":
			block(Vector3(0,0,-4.6),Vector3(12,6,0.2),"413439")
			block(Vector3(0,-1.57,0),Vector3(5,0.02,5),"57464a")
			for side in [-1,1]:
				block(Vector3(side*4.4,0,0),Vector3(0.1,6,12),"352e37")
				for i in 11:
					block(Vector3(side*(2.25+i*0.18),0,-4.4),Vector3(0.1,6,0.12),"654336")
				var p=Vector3(side*2.6,-0.86,-2.55)
				block(p,Vector3(0.05,1.45,0.05),"a8876e")
				block(p+Vector3.UP*0.85,Vector3(0.48,0.54,0.48),"ffcc94").mesh=CylinderMesh.new()
				block(Vector3(side*2.1,-1,0.7),Vector3(0.31,1,1.3),"796052")
			for i in 5:
				block(Vector3(i*0.75-1.5,-1.15,0.72),Vector3(0.73,0.36,1.12),"6b5754")
				block(Vector3(i*0.75-1.5,-0.72,1.24),Vector3(0.73,0.92,0.32),"897066")
		"Outdoors":
			var rng=RandomNumberGenerator.new()
			rng.seed=342
			for i in 52:
				var angle=i*TAU/52
				var height=rng.randf_range(1.1,3.6)
				var hill=block(Vector3(sin(angle)*9,-1.8,cos(angle)*9),Vector3(3,height,3),"132339" if i%2 else "192d41")
				hill.mesh=SphereMesh.new()
				hill.rotation.z=0.4
			var stars=MultiMeshInstance3D.new()
			add_child(stars)
			var mesh=MultiMesh.new()
			mesh.transform_format=MultiMesh.TRANSFORM_3D
			mesh.mesh=cube
			mesh.instance_count=450
			stars.multimesh=mesh
			var moon=block(Vector3(-8,4,-9),Vector3.ONE*1.3,"e8dbbb")
			moon.mesh=SphereMesh.new()
			stars.material_override=moon.material_override
			for i in mesh.instance_count:
				var d=Vector3(rng.randf_range(-1,1),rng.randf_range(0.1,1),rng.randf_range(-1,1)).normalized()
				mesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*rng.randf_range(0.009,0.035)),d*18))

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
		block(Vector3(0,0,0),Vector3(2.19,5,0.12),"302f37",frame)
		block(Vector3(0,0,0.086),Vector3(1.88,1.38,0.07),"a18764",frame)
		block(Vector3(0,0,0.13),Vector3(1.84,1.34,0.03),"121216",frame)
		block(Vector3(0,1.13,0.13),Vector3(1.26,0.022,0.12),"f7d5a7",frame)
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
		frame.add_child(label)
		label.text=item.Name.left(45)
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
