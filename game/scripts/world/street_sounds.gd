extends RefCounted
## Las texturas del barrio son breves muestras PCM. El azar de los sonidos no
## afecta el orden de las visitas ni los sorteos de la partida.
const RATE := 12000

static func make(kind: String) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.mix_rate = RATE
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	var rng := RandomNumberGenerator.new()
	rng.seed = 8321
	var pcm := PackedByteArray()
	var count := int({"rain": 3.8, "thunder": 3.6, "neighbor": .94, "delivery": 1.53}[kind] * RATE)
	pcm.resize(count * 2)
	var low := 0.
	var bass := 0.
	var drop := 0.
	var tone := 0.
	for i in count:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1., 1.)
		low = lerpf(low, noise, .28)
		bass = lerpf(bass, low, .038)
		var sample := .0
		match kind:
			"rain":
				if rng.randf() < .003:
					drop = rng.randf_range(.06, .24)
					tone = rng.randf_range(4300., 12400.)
				drop *= .984
				sample = .44 * low + .044 * noise + drop * sin(t * tone)
			"thunder":
				# Retumbo grave, seguido por la reverberación de otra cuadra.
				var echo := exp(-pow((t - .83) * 3.2, 2.)) + .64 * exp(-pow((t - 1.68) * 2.7, 2.))
				sample = (3.2 * bass + .44 * low) * (exp(-3.48 * t) + .49 * echo)
				sample += sin(TAU * (55. - 4.87 * t) * t) * exp(-1.44 * t) * .18
			"neighbor":
				for hit: float in [.06, .245, .58]:
					var age := t - hit
					if age >= 0.:
						sample += .22 * noise * exp(-122. * age)
						sample += (.59 * sin(age * 982.) + .31 * sin(age * 1514.)) * exp(-32. * age)
			"delivery":
				for hit: float in [.04, .47]:
					var age := t - hit
					if age >= 0.:
						var angle := age * TAU * (784. if hit < .2 else 587.)
						sample += (.56 * sin(angle) + .24 * sin(angle * 2.016)) * exp(-4.3 * age)
		var edge := smoothstep(0., .016, minf(t, float(count-i) / RATE))
		pcm.encode_s16(i * 2, roundi(clampf(sample, -.94, .94) * edge * 32000.))
	wav.data = pcm
	if kind == "rain":
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = count
	return wav
