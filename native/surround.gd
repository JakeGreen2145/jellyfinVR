extends Node

# The renderer consumes interleaved VLC frames at the output clock. This
# script updates only geometry, never queues or expands stereo samples.
var source
var channels=0
var stage=PackedFloat32Array()
const ANGLES=[-30,30,-90,90,-145,145,0,0]

func describe():
	match channels:
		6:return "Discrete 5.1"
		8:return "Discrete 7.1"
		2:return "Stereo track"
	return "Automatic  ·  5.1 / 7.1"

func update(main,player):
	if !player:
		source=null
		channels=0
		return
	source=player
	channels=source.decoded_channels()
	if !main.api.settings.get_value("app","discrete",true):
		source.set_spatial_stage(PackedFloat32Array())
		return
	var basis=main.screen.global_basis.orthonormalized()
	var listener=main.head.global_transform
	var center=main.screen.global_position
	var radius=maxf(0.5,center.distance_to(main.anchor))
	stage.resize(16)
	for i in 8:
		var angle=ANGLES[i]
		if channels==6 and i in [2,3]:angle=-110 if i==2 else 110
		var point=center if i==6 else main.anchor+basis*Vector3(0,0,-radius).rotated(Vector3.UP,-deg_to_rad(angle))
		var dir=(listener.affine_inverse()*point).normalized()
		stage[2*i]=dir.x
		stage[2*i+1]=dir.z
	source.set_spatial_stage(stage)
