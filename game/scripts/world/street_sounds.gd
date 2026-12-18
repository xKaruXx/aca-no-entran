extends RefCounted
## Ganancias locales sobre los efectos del banco, con la lluvia por debajo de las pistas de juego.
const RAIN_DB := -19.
const LEVEL_DB := {
	"rain": RAIN_DB, "thunder": -10., "engine": -11.,
	"neighbor": -8., "delivery": -13., "relay": -9.,
}


static func setup(host: Node, player: AudioStreamPlayer, kind: String) -> void:
	player.stream = Sfx.clip(kind)
	player.bus = "Ambiente" if kind in ["rain", "thunder", "engine"] else "SFX"
	player.volume_db = LEVEL_DB[kind]
	host.add_child(player)


static func play(player: AudioStreamPlayer) -> void:
	if Sfx.enabled():
		player.play()


static func release(player: AudioStreamPlayer) -> void:
	if not is_instance_valid(player) or not player.is_inside_tree():
		return
	if not player.playing or player.stream_paused:
		player.queue_free()
		return
	var tail := player.create_tween()
	tail.tween_property(player, "volume_linear", 0., .16)
	tail.tween_callback(player.queue_free)
