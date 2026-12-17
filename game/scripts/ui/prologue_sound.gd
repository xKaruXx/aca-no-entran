extends AudioStreamPlayer
## Sonidos breves sincronizados con gestos. Se interrumpen al salir de la viñeta.
const HZ := 16000
static var clips := {}
var cue := 0.


static func prepare(panel: int) -> void:
	if not clips.has(panel):
		clips[panel] = _render(panel)


func setup(panel: int, start: float) -> void:
	cue = start
	prepare(panel)
	stream = clips[panel]
	volume_db = -14. if panel==2 else -17.


func advance(last: float, time: float) -> void:
	if last < cue and time >= cue:
		if time-cue < stream.get_length():
			play(time-cue)


static func _render(panel: int) -> AudioStreamWAV:
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = HZ
	var length := 1.63 if panel==2 else (.47 if panel==3 else .28)
	var pcm := PackedByteArray()
	pcm.resize(2*int(length*HZ))
	var phase := 0.
	var rng := RandomNumberGenerator.new()
	rng.seed = 329
	var noise := 0.
	for i in pcm.size()/2:
		var t := float(i)/HZ
		var value := 0.
		noise = lerpf(noise,rng.randf_range(-1.,1.),.32)
		match panel:
			2:
				# Aullido corto. El ataque es áspero y la nota sostenida cae al final.
				var lift := smoothstep(.035,.32,t)
				var fall := smoothstep(.8,1.61,t)
				var hz := 365.+196.*lift-221.*fall+7.*sin(33.*t)+noise*14.
				phase += TAU*hz/HZ
				var voice := .6*sin(phase)+.22*sin(2.*phase+.2)+.11*sin(3.*phase)
				var breath := noise*(.29-.22*lift+.16*fall)
				value = (voice+breath)*smoothstep(0.,.064,t)*(1.-smoothstep(1.08,1.61,t))
			3:
				# Aviso descendente del celular sin señal.
				var beat := fposmod(t,.22)
				var hz := 830.61 if t<.22 else 622.25
				value = .48*sin(beat*TAU*hz)*smoothstep(0.,.008,beat)*(1.-smoothstep(.036,.161,beat))
				if t>=.44:
					value = 0.
			5:
				# Traba del interruptor y rebote del resorte.
				value = (.46*sin(TAU*916.*t)+noise)*exp(-64.*t)
				if t>.048:
					value += (.3*sin(TAU*1612.*(t-.048))+noise)*exp(-52.*(t-.048))
		pcm.encode_s16(i*2,int(clampf(value,-1.,1.)*30000))
	sample.data = pcm
	return sample
