extends Node3D

var spectrum
var energy=Vector3.ZERO
var phase=0.0
var crown
var materials=[]
const MODES=["Prism Bloom","Crystal Canyon","Spiral Galaxy","Jellyfish Drift"]
var active=-1
var tempo=1.0
var tint=1.0
var trails=[]
var history=[[],[]]

func conduct(points,delta):
	while trails.size()<2:
		var line=MeshInstance3D.new()
		line.mesh=ImmediateMesh.new()
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo=true
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		line.material_override=mat
		add_child(line)
		trails.append(line)
	for side in 2:
		var point=points[side]
		var path=history[side]
		for sample in path:sample[1]-=delta
		while path and path[0][1]<=0:path.pop_front()
		var wand=Vector4.ZERO
		if point!=null:
			var local=to_local(point)
			path.append([local,0.55])
			wand=Vector4(local.x,local.y,local.z,1)
		for mat in materials:
			mat.set_shader_parameter("wand_a" if !side else "wand_b",wand)
			mat.set_shader_parameter("color_shift",tint)
		var mesh=trails[side].mesh
		mesh.clear_surfaces()
		if path.size()<2:continue
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for sample in path:
			var f=sample[1]/0.55
			mesh.surface_set_color(Color.from_hsv(fmod(phase+side*0.45+f*0.2,1),0.82,1,f))
			for signum in [-1,1]:mesh.surface_add_vertex(sample[0]+Vector3.UP*signum*f*(0.016+energy.x*0.05))
		mesh.surface_end()

func _ready():
	hide()
	var index=AudioServer.get_bus_index("JellyfinFX")
	if index<0:
		index=AudioServer.bus_count
		AudioServer.add_bus(index)
		AudioServer.set_bus_name(index,"JellyfinFX")
		var effect=AudioEffectSpectrumAnalyzer.new()
		effect.fft_size=AudioEffectSpectrumAnalyzer.FFT_SIZE_2048
		AudioServer.add_bus_effect(index,effect)
	spectrum=AudioServer.get_bus_effect_instance(index,0)

func bloom():
	var mesh=ArrayMesh.new()
	var vertices=PackedVector3Array()
	var uv=PackedVector2Array()
	var stripe=PackedVector2Array()
	var indices=PackedInt32Array()
	const SEGMENTS=320
	const LOOPS=40
	for ring in LOOPS:
		for i in SEGMENTS+1:
			var first=vertices.size()
			for side in 2:
				vertices.append(Vector3(float(i),side,ring))
				uv.append(Vector2(i/float(SEGMENTS),(ring+side*0.38)/LOOPS))
				stripe.append(Vector2(side,0))
			if i<SEGMENTS:
				for offset in [0,1,2,2,1,3]:indices.append(first+offset)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=stripe
	arrays[Mesh.ARRAY_INDEX]=indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	for i in 3:
		var ribbon=MeshInstance3D.new()
		ribbon.mesh=mesh
		ribbon.custom_aabb=AABB(Vector3.ONE*-10,Vector3.ONE*20)
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://bloom.gdshader")
		mat.set_shader_parameter("layer",float(i))
		ribbon.material_override=mat
		materials.append(mat)
		add_child(ribbon)
	crown=MeshInstance3D.new()
	crown.mesh=mesh
	crown.custom_aabb=AABB(Vector3.ONE*-12,Vector3.ONE*24)
	crown.material_override=ShaderMaterial.new()
	crown.material_override.shader=preload("res://bloom.gdshader")
	crown.material_override.set_shader_parameter("layer",3.0)
	materials.append(crown.material_override)
	add_child(crown)
func build(mode):
	trails.clear()
	history=[[],[]]
	for child in get_children():
		remove_child(child)
		child.queue_free()
	materials.clear()
	crown=null
	active=mode
	if mode>=0:
		var sky=MeshInstance3D.new()
		sky.mesh=SphereMesh.new()
		sky.mesh.radius=30
		sky.mesh.height=60
		sky.material_override=ShaderMaterial.new()
		sky.material_override.render_priority=-100
		sky.material_override.shader=preload("res://atmosphere.gdshader")
		sky.material_override.set_shader_parameter("world",mode)
		materials.append(sky.material_override)
		add_child(sky)
	match mode:
		0:bloom()
		1:
			var prism=CylinderMesh.new()
			prism.top_radius=0.87
			prism.bottom_radius=1.0
			prism.radial_segments=6
			prism.rings=4
			instances(prism,1180,preload("res://prisms.gdshader"))
		2:instances(QuadMesh.new(),24500,preload("res://galaxy.gdshader"))
		3:instances(jellyfish(),64,preload("res://drift.gdshader"))
	instances(BoxMesh.new(),1900,preload("res://stardust.gdshader"))

# Rings of vertices form a bell. Twelve independent strips make its tendrils.
func jellyfish():
	var points=PackedVector3Array()
	var uv=PackedVector2Array()
	var attributes=PackedVector2Array()
	var indices=PackedInt32Array()
	for part in 13:
		var columns=40 if part==0 else 1
		var rows=15 if part==0 else 20
		for j in rows+1:
			for i in columns+1:
				var n=points.size()
				points.append(Vector3(i*2-1,j,part))
				uv.append(Vector2(i/float(columns) if !part else part/12.0,j/float(rows)))
				attributes.append(Vector2(0 if !part else 1,part))
				if i<columns and j<rows:
					for offset in [0,1,columns+1,columns+1,1,columns+2]:indices.append(n+offset)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=attributes
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func instances(mesh,count,shader):
	var stars=MultiMeshInstance3D.new()
	var multi=MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.mesh=mesh
	multi.instance_count=count
	var data=PackedFloat32Array()
	data.resize(12*count)
	for i in count:
		data[12*i]=1
		data[12*i+5]=1
		data[12*i+10]=1
	multi.buffer=data
	stars.multimesh=multi
	stars.custom_aabb=AABB(Vector3.ONE*-10,Vector3.ONE*20)
	stars.material_override=ShaderMaterial.new()
	stars.material_override.shader=shader
	materials.append(stars.material_override)
	add_child(stars)

func band(low,high):
	if !spectrum:return 0.0
	var amplitude=spectrum.get_magnitude_for_frequency_range(low,high).length()
	return clampf((linear_to_db(maxf(amplitude,0.000001))+96.0)/86.0,0.0,1.0)

func update(delta,playing,mode=0):
	if active!=mode:build(mode)
	var target=Vector3(band(30,260),band(260,2200),band(2200,14000)) if playing else Vector3.ZERO
	energy=energy.lerp(target,1.0-exp(-delta*7.5))
	if playing:phase+=delta*tempo*(0.31+0.73*energy.x+0.42*energy.y)
	for mat in materials:
		mat.set_shader_parameter("phase",phase)
		mat.set_shader_parameter("energy",energy)
