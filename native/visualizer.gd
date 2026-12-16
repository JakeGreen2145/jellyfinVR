extends Node3D

var spectrum
var energy=Vector3.ZERO
var phase=0.0
var crown
var materials=[]
var ready_mesh=false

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

func build():
	ready_mesh=true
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
	var stars=MultiMeshInstance3D.new()
	var multi=MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.mesh=BoxMesh.new()
	multi.instance_count=1900
	for i in multi.instance_count:multi.set_instance_transform(i,Transform3D.IDENTITY)
	stars.multimesh=multi
	stars.custom_aabb=AABB(Vector3.ONE*-10,Vector3.ONE*20)
	stars.material_override=ShaderMaterial.new()
	stars.material_override.shader=preload("res://stardust.gdshader")
	materials.append(stars.material_override)
	add_child(stars)

func band(low,high):
	if !spectrum:return 0.0
	var amplitude=spectrum.get_magnitude_for_frequency_range(low,high).length()
	return clampf((linear_to_db(maxf(amplitude,0.000001))+96.0)/86.0,0.0,1.0)

func update(delta,playing):
	if !ready_mesh:build()
	var target=Vector3(band(30,260),band(260,2200),band(2200,14000)) if playing else Vector3.ZERO
	energy=energy.lerp(target,1.0-exp(-delta*7.5))
	if playing:phase+=delta*(0.31+0.73*energy.x+0.42*energy.y)
	for mat in materials:
		mat.set_shader_parameter("phase",phase)
		mat.set_shader_parameter("energy",energy)
