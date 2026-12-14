extends AudioStreamPlayer
## Un canal por pasajero, ligado a la viñeta. El paso y el pestillo siguen el movimiento.
enum Sound { RELEASE, SHUT, STEP }
const HZ := 22050
static var samples := {}
var last_step := -1


func trigger(kind: Sound, van: bool, driver: bool) -> void:
	if not samples.has(kind):
		samples[kind] = _sample(kind)
	stream = samples[kind]
	volume_db = [-14.,-10.,-18.][kind]
	pitch_scale = (.87 if van else 1.03)*(.96 if driver else 1.04)
	play()


func step(cycles: float, van: bool, driver: bool) -> void:
	var index := floori(2.*cycles)
	if index!=last_step:
		last_step = index
		trigger(Sound.STEP,van,driver)
		pitch_scale *= .942 if index%2==0 else 1.


static func _sample(kind: Sound) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = HZ
	var bytes := PackedByteArray()
	bytes.resize(2*int(HZ*.36))
	var rng := RandomNumberGenerator.new()
	rng.seed = 724+kind
	var low := 0.
	for i in bytes.size()/2:
		var t := float(i)/HZ
		var noise := rng.randf_range(-1.,1.)
		low = lerpf(low,noise,.19)
		var value := 0.
		match kind:
			Sound.RELEASE:
				# Dos golpes cortos del pestillo y la vibración de la chapa.
				value = (noise*.65+.35*sin(TAU*1190.*t))*exp(-126.*t)
				if t>.054:
					var u := t-.054
					value += (low*1.4+.41*sin(TAU*483.*u)+.24*sin(TAU*176.*u))*exp(-47.*u)
			Sound.SHUT:
				value = (.72*sin(TAU*83.*t)+.23*sin(TAU*194.*t)+low)*exp(-19.*t)
				if t>.025:
					value += (noise*.45+.3*sin(TAU*1083.*(t-.025)))*exp(-76.*(t-.025))
			Sound.STEP:
				value = (low*1.47+.35*sin(TAU*96.*t))*exp(-39.*t)
				if t>.066:
					value += low*.78*exp(-38.*(t-.066))
		bytes.encode_s16(i*2,int(clampf(value,-1.,1.)*29000))
	wave.data = bytes
	return wave
