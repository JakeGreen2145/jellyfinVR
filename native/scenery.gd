extends RefCounted

# One batch per shape and finish. All transforms are local to the room.
var room
var groups={}
var meshes={}
var rng=RandomNumberGenerator.new()
const WOOD=1
const CLOTH=2
const VELVET=3
const RUG=4
const LIGHT=5

func upholstery():
	var sphere=SphereMesh.new()
	sphere.radial_segments=32
	sphere.rings=18
	var arrays=sphere.get_mesh_arrays()
	var points=arrays[Mesh.ARRAY_VERTEX]
	var normals=arrays[Mesh.ARRAY_NORMAL]
	for i in points.size():
		var p=normals[i]
		var m=p.abs()
		points[i]=p.sign()*Vector3(pow(m.x,0.27),pow(m.y,0.27),pow(m.z,0.27))*0.5
		normals[i]=(p.sign()*Vector3(pow(m.x,1.73),pow(m.y,1.73),pow(m.z,1.73))).normalized()
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result

func build(parent,key):
	room=parent
	rng.seed=4918
	meshes.box=BoxMesh.new()
	var ball=SphereMesh.new()
	ball.radial_segments=16
	ball.rings=8
	meshes.round=ball
	meshes.soft=upholstery()
	for kind in ["tube","cone","shade"]:
		var cylinder=CylinderMesh.new()
		cylinder.height=1
		cylinder.radial_segments=18 if kind!="cone" else 8
		cylinder.rings=1
		cylinder.top_radius=0.0 if kind=="cone" else (0.34 if kind=="shade" else 0.5)
		meshes[kind]=cylinder
	match key:
		"Cinema":cinema()
		"Living room":lounge()
		"Outdoors":lake()
		"Gallery":
			add(Vector3(0,-1.64,0),Vector3(11,0.08,11),"6d5140",WOOD)
			add(Vector3(0,1.92,0),Vector3(10,0.08,10),"655047")
			for radius in [1.8,2.7]:
				for i in 32:
					var a=TAU*i/32
					add(Vector3(sin(a)*radius,1.85,cos(a)*radius),Vector3(radius*0.198,0.018,0.027),"ffe4bc",LIGHT,"box",Vector3(0,a,0))
	for key_id in groups:
		var data=groups[key_id]
		var batch=MultiMeshInstance3D.new()
		var mesh=MultiMesh.new()
		mesh.transform_format=MultiMesh.TRANSFORM_3D
		mesh.mesh=meshes[data.shape]
		mesh.instance_count=data.poses.size()
		for i in mesh.instance_count:mesh.set_instance_transform(i,data.poses[i])
		batch.multimesh=mesh
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://interior.gdshader")
		mat.set_shader_parameter("tint",Color(data.tint))
		mat.set_shader_parameter("finish",data.finish)
		mat.set_shader_parameter("cinema",key=="Cinema")
		mat.set_shader_parameter("lounge",key=="Living room")
		room.materials[key_id]=mat
		batch.material_override=mat
		room.add_child(batch)

func add(pos,size,tint,finish=0,shape="box",rotation=Vector3.ZERO):
	if finish==CLOTH and size.y>0.1 and size.x<3:shape="soft"
	var id=shape+tint+str(finish)
	if !groups.has(id):groups[id]={"poses":[],"shape":shape,"tint":tint,"finish":finish}
	groups[id].poses.append(Transform3D(Basis.from_euler(rotation)*Basis.from_scale(size),pos))

func vista(city):
	var sky=MeshInstance3D.new()
	sky.mesh=SphereMesh.new()
	sky.mesh.radius=39
	sky.mesh.height=78
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://horizon.gdshader")
	mat.set_shader_parameter("city",city)
	sky.material_override=mat
	room.add_child(sky)

func cinema():
	add(Vector3(0,-1.64,0),Vector3(12,0.08,16),"39192c",CLOTH)
	for z in [-5.3,6.7]:
		add(Vector3(0,0,z),Vector3(11,7,0.15),"3c1527",VELVET)
		for i in 48:
			add(Vector3(i*0.22-5.2,0,z-sign(z)*0.11),Vector3(0.26,6,0.23),"801d39",VELVET,"tube")
	for side in [-1,1]:
		add(Vector3(side*5,0,0),Vector3(0.1,6.5,14),"632039",VELVET)
		for i in 4:
			var z=i*3-3
			add(Vector3(side*4.88,0.5,z),Vector3(0.22,5.4,0.55),"302333",WOOD)
			for dz in [-0.25,0.25]:
				add(Vector3(side*4.74,0.5,z+dz),Vector3(0.05,4.75,0.025),"d6955f",LIGHT)
			add(Vector3(side*4.68,0.42,z),Vector3(0.24,0.87,0.24),"ffc180",LIGHT,"tube")
			for h in [-0.45,0.45]:add(Vector3(side*4.68,0.42+h,z),Vector3(0.26,0.09,0.26),"966142",0,"tube")
		for i in 16:add(Vector3(side*3.85,-1.57+maxf(0,i-7)*0.076,i*0.57-3.5),Vector3(0.43,0.026,0.045),"ffc684",LIGHT)
	for row in 5:
		var h=row*0.19
		var z=0.62+row*1.24
		add(Vector3(0,-1.62+h/2,z-0.28),Vector3(7.5,h+0.08,1.24),"32182a",CLOTH)
		for seat in 9:
			var p=Vector3((seat-4)*0.8,-0.7+h,z)
			add(p+Vector3(0,-0.59,-0.23),Vector3(0.65,0.52,0.55),"241b2b")
			add(p+Vector3(0,0.02,0),Vector3(0.72,1.15,0.22),"701a32",CLOTH,"box",Vector3(0.11,0,0))
			add(p+Vector3(0,0.04,-0.08),Vector3(0.71,1.04,0.28),"a32442",CLOTH,"round")
			add(p+Vector3(0,0.5,-0.08),Vector3(0.68,0.29,0.31),"97213e",CLOTH,"round")
			add(p+Vector3(0,-0.31,-0.35),Vector3(0.72,0.22,0.76),"a32442",CLOTH,"round")
			var arm=p+Vector3(0.40,-0.14,-0.4)
			add(arm,Vector3(0.12,0.24,0.65),"351927",CLOTH)
			add(arm+Vector3.UP*0.12,Vector3(0.16,0.12,0.67),"631932",CLOTH,"round")
			add(arm+Vector3(0,0.17,-0.2),Vector3(0.13,0.03,0.13),"b57c51",0,"tube")
			add(arm+Vector3(0,0.19,-0.2),Vector3(0.105,0.01,0.105),"100f15",0,"tube")
	add(Vector3(0,3.14,0),Vector3(11,0.12,14),"342035")
	for i in 10:
		var z=i*1.31-5.15
		add(Vector3(0,2.96,z),Vector3(10,0.2,1.18),"432840",CLOTH)
		add(Vector3(0,2.92,z-0.64),Vector3(9.8,0.024,0.035),"ffc488",LIGHT)
		for side in [-1,1]:add(Vector3(side*4.1,2.85,z),Vector3(0.15,0.022,0.15),"ffe5bc",LIGHT,"tube")

func lounge():
	vista(true)
	add(Vector3(0,-1.65,0),Vector3(9,0.1,10),"956344",WOOD)
	add(Vector3(0,2.28,0),Vector3(9,0.12,10),"665556")
	add(Vector3(0,0,-4.45),Vector3(9,5,0.15),"59444a",WOOD)
	add(Vector3(0,0,4.45),Vector3(9,5,0.15),"584650")
	add(Vector3(0,-1.58,0),Vector3(4.9,0.027,3.9),"a26a50",RUG)
	for side in [-1,1]:
		for i in 11:
			add(Vector3(side*(2+i*0.21),0,-4.29),Vector3(0.137,5,0.14),"9b6444",WOOD)
		var p=Vector3(side*2.6,-0.86,-2.55)
		add(p,Vector3(0.044,1.48,0.044),"b48252",0,"tube")
		add(p+Vector3.DOWN*0.68,Vector3(0.43,0.08,0.43),"815437",0,"tube")
		add(p+Vector3.UP*0.87,Vector3(0.57,0.48,0.57),"ffcb86",LIGHT,"shade")
		for i in 7:add(Vector3(side*4.2,0,i*1.42-4.26),Vector3(0.083,4.6,0.08),"252337")
		for h in [-1,1.5]:add(Vector3(side*4.2,h,0),Vector3(0.095,0.064,9),"252337")
		add(Vector3(side*1.91,-0.99,0.66),Vector3(0.37,0.93,1.52),"99796e",CLOTH)
		add(Vector3(side*1.46,-0.74,0.7),Vector3(0.6,0.61,0.31),"b46947",CLOTH,"round",Vector3(0.3,0,0.47))
		for i in 4:
			var y=i*0.52-1.12
			add(Vector3(side*2.62,y,3.94),Vector3(2.2,0.055,0.55),"916047",WOOD)
			add(Vector3(side*2.62,y-0.038,3.73),Vector3(2.1,0.014,0.02),"e2a368",LIGHT)
			for j in 18:
				var height=rng.randf_range(0.21,0.43)
				add(Vector3(side*(1.65+j*0.061),y+height/2+0.03,3.91),Vector3(0.053,height,0.26),["99452e","45586c","985f38","907956"][j%4])
		var base=Vector3(side*3.34,-1.28,-1.6)
		add(base,Vector3(0.65,0.64,0.65),"b78865",0,"shade")
		for i in 17:
			var angle=i*2.4
			var stem=Vector3(sin(angle)*0.29,rng.randf_range(0.53,1.29),cos(angle)*0.29)
			add(base+stem,Vector3(0.24,0.81,0.073),"488461",0,"round",Vector3(0.7,angle,0))
	add(Vector3(0,-1.33,0.64),Vector3(3.7,0.41,1.42),"574342",CLOTH)
	for i in 5:
		add(Vector3(i*0.72-1.44,-1.06,0.59),Vector3(0.715,0.26,1.33),"aa8874",CLOTH)
		add(Vector3(i*0.72-1.44,-0.66,1.12),Vector3(0.71,0.94,0.34),"ad8873",CLOTH,"box",Vector3(0.18,0,0))
	add(Vector3(0,-1.18,-1.61),Vector3(1.72,0.093,0.85),"a26843",WOOD,"tube")
	for x in [-0.53,0.53]:add(Vector3(x,-1.39,-1.61),Vector3(0.065,0.41,0.37),"503535")
	for i in 3:add(Vector3(-0.36,-1.11+i*0.045,-1.6),Vector3(0.28,0.042,0.34),["93553e","ae9263","323544"][i],0,"box",Vector3(0,0.1*i,0))
	add(Vector3(0.4,-1.03,-1.6),Vector3(0.18,0.19,0.18),"cb845c",0,"tube")
	add(Vector3(0.4,-0.929,-1.6),Vector3(0.145,0.015,0.145),"ffcd85",LIGHT,"tube")

func lake():
	vista(false)
	for i in 34:add(Vector3(i*0.18-2.97,-1.64,0),Vector3(0.172,0.1,5.6),"855344",WOOD)
	for side in [-1,1]:
		for j in 6:
			add(Vector3(side*3,-1.11,j-2.5),Vector3(0.13,1.1,0.13),"714435",WOOD)
			add(Vector3(side*3,-0.5,j-2.5),Vector3(0.105,0.13,0.105),"ffd393",LIGHT,"tube")
		add(Vector3(side*3,-0.64,0),Vector3(0.14,0.09,5.2),"935339",WOOD)
	for side in [-1,1]:
		for j in 2:
			add(Vector3(side*2.95,0.53,2.52-j*5.04),Vector3(0.07,3.95,0.07),"7a4a31",WOOD)
		for i in 23:
			var t=i/22.0
			var pos=Vector3(side*2.95,2.44-0.55*sin(PI*t),t*5.04-2.52)
			add(pos,Vector3(0.018,0.018,0.255),"52383a",0,"box",Vector3(0.33*cos(PI*t),0,0))
			if i%2==1:
				add(pos-Vector3.UP*0.105,Vector3(0.026,0.18,0.026),"46352d",0,"tube")
				add(pos-Vector3.UP*0.22,Vector3(0.103,0.14,0.103),"ffd58d",LIGHT,"round")
	for i in 84:
		var a=rng.randf_range(1.55,5.1)
		var r=rng.randf_range(5,14)
		var p=Vector3(sin(a)*r,-2.9,-cos(a)*r)
		var h=rng.randf_range(2.5,7.3)
		add(p+Vector3.UP*h*0.28,Vector3(0.21,h*0.65,0.21),"261c2e",0,"tube")
		for j in 5:
			var width=(0.36-0.047*j)*h
			add(p+Vector3.UP*h*(0.34+0.13*j),Vector3(width,h*0.42,width),["18283a","1f3444"][i%2],0,"cone",Vector3(0.03*sin(i+j),i*0.42+j,0.03*cos(i)))
