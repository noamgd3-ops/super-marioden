extends Node
## Autoloaded singleton — plays SFX and music without interruption across scenes.

var music_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
const MAX_SFX := 8

# Preloaded sound effects (add paths as you create .wav/.ogg files)
var sfx_cache := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	add_child(music_player)
	for i in MAX_SFX:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		sfx_players.append(p)


func play_music(stream: AudioStream, from := 0.0) -> void:
	if music_player.stream == stream and music_player.playing:
		return
	music_player.stream = stream
	music_player.play(from)


func stop_music() -> void:
	music_player.stop()


func play_sfx(stream: AudioStream) -> void:
	for p in sfx_players:
		if not p.playing:
			p.stream = stream
			p.play()
			return
	# All busy — steal oldest
	sfx_players[0].stream = stream
	sfx_players[0].play()
