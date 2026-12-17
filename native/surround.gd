extends Node3D

# VLC feeds a stereo bus. Decode the common signal into a center, retain
# lateral differences for surrounds and filter the bass send at 120 Hz.
const LAYOUTS=[[],[-30,30,0,0,-110,110],[-30,30,0,0,-90,90,-145,145]]
var speakers=[]
var capture=AudioEffectCapture.new()
var mode=0
var bass=0.0
var source
var bus_name

func _ready():
	bus_name="Theater"+str(get_instance_id())
	var index=AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index,bus_name)
	AudioServer.add_bus_effect(index,capture)
	AudioServer.set_bus_mute(index,true)

func _exit_tree():
	var index=AudioServer.get_bus_index(bus_name)
	if index>0:AudioServer.remove_bus(index)

func configure(player,layout):
	if source==player and layout==mode:return
	if is_instance_valid(source):source.bus=&"Master"
	for voice in speakers:
		voice.stop()
		voice.queue_free()
	speakers.clear()
	source=player
	mode=layout
	bass=0.0
	capture.clear_buffer()
	if !source or !mode:return
	source.bus=bus_name
	for angle in LAYOUTS[mode]:
		var voice=AudioStreamPlayer3D.new()
		voice.stream=AudioStreamGenerator.new()
		voice.stream.mix_rate=AudioServer.get_mix_rate()
		voice.stream.buffer_length=0.18
		voice.position=Vector3(0,0,-2.3).rotated(Vector3.UP,-deg_to_rad(angle))
		voice.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
		voice.panning_strength=1.65
		add_child(voice)
		voice.play()
		speakers.append(voice)

func mix(samples:PackedVector2Array):
	var decoded=[]
	for i in speakers.size():
		var data=PackedVector2Array()
		data.resize(samples.size())
		decoded.append(data)
	var alpha=1.0-exp(-TAU*120.0/AudioServer.get_mix_rate())
	for i in samples.size():
		var s=samples[i]
		var mid=(s.x+s.y)*0.5
		var side=(s.x-s.y)*0.5
		bass+=alpha*(mid-bass)
		decoded[0][i]=Vector2.ONE*(s.x-0.65*mid)*0.55
		decoded[1][i]=Vector2.ONE*(s.y-0.65*mid)*0.55
		decoded[2][i]=Vector2.ONE*mid*0.78
		decoded[3][i]=Vector2.ONE*bass*0.23
		decoded[4][i]=Vector2.ONE*side*0.33
		decoded[5][i]=-decoded[4][i]
		if mode==2:
			decoded[6][i]=Vector2.ONE*(side+0.12*s.x)*0.19
			decoded[7][i]=Vector2.ONE*(-side+0.12*s.y)*0.19
	return decoded

func update(screen):
	if !speakers:return
	global_transform=Transform3D(screen.global_basis.orthonormalized(),screen.global_position+screen.global_basis.z.normalized()*2.3)
	var n=capture.get_frames_available()
	for speaker in speakers:n=mini(n,speaker.get_stream_playback().get_frames_available())
	if n<=0:return
	var outputs=mix(capture.get_buffer(n))
	for i in speakers.size():speakers[i].get_stream_playback().push_buffer(outputs[i])
