extends AudioStreamPlayer
## El reloj del cómic marca el comienzo de cada turno. Si una línea dura más
## que su globo, el plano conserva el gesto hasta que termina la frase.
var clips: Array[AudioStreamWAV] = [null,null]
var levels: Array[PackedFloat32Array] = [PackedFloat32Array(),PackedFloat32Array()]
var start := Vector2.ZERO
var finish := Vector2.ZERO
var turn := -1
const HZ := 40.


func bind(keys: PackedStringArray, starts: Vector2, ends: Vector2) -> void:
	stop()
	turn = -1
	start = starts
	finish = ends
	volume_db = -3.5
	for i in 2:
		clips[i] = null
		levels[i].clear()
		if TranslationServer.get_locale().get_slice("_",0)!="es":
			continue
		var path := "res://assets/voices/es/"+keys[i]+".wav"
		if not ResourceLoader.exists(path):
			continue
		var clip := load(path) as AudioStreamWAV
		if not clip:
			continue
		clips[i] = clip
		# Las voces se guardan en PCM mono de 16 bits. La envolvente sólo
		# atenúa silencios, no dispara una nueva sílaba por cada pico sonoro.
		if clip.format!=AudioStreamWAV.FORMAT_16_BITS or clip.stereo:
			continue
		var samples := clip.data
		var count := samples.size() >> 1
		var stride := maxi(1,roundi(clip.mix_rate/HZ))
		for j in range(0,count,stride):
			var peak := 0
			for k in range(j,mini(count,j+stride),4):
				peak = maxi(peak,absi(samples.decode_s16(k*2)))
			levels[i].append(smoothstep(180.,1450.,float(peak)))


func time_for(i: int) -> float:
	var duration := finish[i]-start[i]
	return minf(duration,clips[i].get_length()) if clips[i] else duration


func amplitude(i: int, elapsed: float) -> float:
	var samples := levels[i]
	if samples.is_empty() or not clips[i] or elapsed<0.:
		return 1.
	var position := elapsed * clips[i].get_length()/time_for(i)*HZ
	var center := floori(position)
	var gain := 0.
	for j in range(maxi(center-2,0),mini(center+4,samples.size())):
		gain = maxf(gain,samples[j]*(1.-smoothstep(.7,3.,absf(position-j-.5))))
	return gain


func advance(clock: float, dt: float) -> float:
	var next := clock+dt
	for i in 2:
		var clip := clips[i]
		if not clip or next<start[i] or clock>=finish[i]:
			continue
		var rate := time_for(i)/clip.get_length()
		var at := maxf(start[i],clock)
		var portion := minf(next-at,(finish[i]-at)/rate)
		next -= portion*(1.-rate)
		if turn!=i:
			turn = i
			stream = clip
			var seek := maxf(0.,(at-start[i])/rate)
			if seek<clip.get_length() and AudioServer.get_driver_name() != "Dummy":
				play(seek)
	return next
