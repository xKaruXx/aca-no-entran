extends AudioStreamPlayer
## Sonidos breves sincronizados con gestos. Se interrumpen al salir de la viñeta.
const CUES := {2:"howl", 3:"phone", 5:"switch"}
var cue := 0.


static func prepare(panel: int) -> AudioStream:
	return Sfx.clip(CUES[panel])


func setup(panel: int, start: float) -> void:
	cue = start
	bus = "SFX"
	stream = prepare(panel)
	volume_db = -11. if panel==2 else -16.


func advance(last: float, time: float) -> void:
	if last < cue and time >= cue and Sfx.enabled():
		if time-cue < stream.get_length():
			play(time-cue)
