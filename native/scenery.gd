extends RefCounted

# Each panorama has a small, cyclic inverse-depth field. Only load the active
# room. Keep the original camera position fixed when the viewer leans.
const ROOMS={
	"Cinema":["cinema_hall",0.755,1.65,14.0,0.34],
	"Living room":["wooden_lounge",0.85,1.55,8.5,0.46],
	"Outdoors":["lakeside_night",0.38,1.85,36.0,0.91],
	"Gallery":["lebombo",0.46,3.7,10.0,0.32]
}
const FIELD_SIZE=512*256

func build(room,key):
	if !ROOMS.has(key):return
	var settings=ROOMS[key]
	var file=FileAccess.open("res://rooms/"+settings[0]+".room",FileAccess.READ)
	if !file or file.get_length()<=FIELD_SIZE:
		push_error("Room asset missing: "+key)
		return
	var field=Image.create_from_data(512,256,false,Image.FORMAT_R8,file.get_buffer(FIELD_SIZE))
	var photo=Image.new()
	if photo.load_jpg_from_buffer(file.get_buffer(file.get_length()-FIELD_SIZE))!=OK:
		push_error("Invalid room asset: "+key)
		return
	if OS.get_name()=="Android" or RenderingServer.get_rendering_device()==null:
		photo.resize(4096,2048,Image.INTERPOLATE_BILINEAR)
	photo.generate_mipmaps()
	var material=ShaderMaterial.new()
	material.shader=preload("res://horizon.gdshader")
	material.set_shader_parameter("photograph",ImageTexture.create_from_image(photo))
	material.set_shader_parameter("relief",ImageTexture.create_from_image(field))
	material.set_shader_parameter("facing",settings[1])
	material.set_shader_parameter("nearby",settings[2])
	material.set_shader_parameter("distant",settings[3])
	material.set_shader_parameter("exposure",settings[4])
	material.set_shader_parameter("cinema",key=="Cinema")
	material.set_shader_parameter("lake",key=="Outdoors")
	room.materials["panorama"]=material
	var shell=MeshInstance3D.new()
	shell.mesh=SphereMesh.new()
	shell.mesh.radial_segments=320
	shell.mesh.rings=160
	shell.custom_aabb=AABB(Vector3.ONE*-40,Vector3.ONE*80)
	shell.material_override=material
	room.add_child(shell)
