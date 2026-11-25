extends Node
## Efectos de sonido y música (Autoload "Sfx").
## Uso: Sfx.play("shoot")   ·   Sfx.play_music()

const SOUNDS := {
	"shoot": "res://sounds/shoot.wav",
	"hit": "res://sounds/hit.wav",
	"break": "res://sounds/break.wav",
	"golden": "res://sounds/golden.wav",
	"reload_out": "res://sounds/reload_out.wav",
	"reload_in": "res://sounds/reload_in.wav",
	"empty": "res://sounds/empty.wav",
	"blip": "res://sounds/blip.wav",
	"ui_hover": "res://sounds/ui_hover.wav",
	"ui_select": "res://sounds/ui_select.wav",
	"deny": "res://sounds/deny.wav",
	"beep": "res://sounds/beep.wav",
	"go": "res://sounds/go.wav",
	"success": "res://sounds/success.wav",
	"fail": "res://sounds/fail.wav",
	"door": "res://sounds/door.wav",
	"jump": "res://sounds/jump.wav",
	"jet": "res://sounds/jet.wav",
	"land": "res://sounds/land.wav",
	"pad_launch": "res://sounds/pad_launch.wav",
	"rank_up": "res://sounds/rank_up.wav",
	"step": "res://sounds/step.wav",
	"combo": "res://sounds/combo.wav",
	"star": "res://sounds/star.wav",
	"hitmarker": "res://sounds/hitmarker.wav",
	"shoot_rifle": "res://sounds/shoot_rifle.wav",
	"sniper": "res://sounds/sniper.wav",
	"shotgun": "res://sounds/shotgun.wav",
	"rocket": "res://sounds/rocket.wav",
	"explosion": "res://sounds/explosion.wav",
	"explosion_small": "res://sounds/explosion_small.wav",
	"minigun": "res://sounds/minigun.wav",
	"spin": "res://sounds/spin.wav",
	"sword": "res://sounds/sword.wav",
	"sword_hit": "res://sounds/sword_hit.wav",
	"deflect": "res://sounds/deflect.wav",
	"charge": "res://sounds/charge.wav",
	"enemy_shot": "res://sounds/enemy_shot.wav",
	"hurt": "res://sounds/hurt.wav",
	"buy": "res://sounds/buy.wav",
	"levelup": "res://sounds/levelup.wav",
	"switch": "res://sounds/switch.wav",
	"ring": "res://sounds/ring.wav",
	"alarm": "res://sounds/alarm.wav",
}
const MUSIC := {
	"main": "res://sounds/music.wav",
	"omega": "res://sounds/music_omega.wav",
}

var _streams := {}

var sfx_volume_db := -4.0
var music_volume_db := -12.0

var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _music_streams := {}
var _track := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 20:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	for track in MUSIC:
		_music_streams[track] = load(MUSIC[track])
	for key in SOUNDS:
		_streams[key] = load(SOUNDS[key])
	_music.volume_db = music_volume_db
	_music.finished.connect(_music.play)  # se repite en loop
	add_child(_music)


func play(sound: String, volume_db := 0.0, pitch_variation := 0.06) -> void:
	if not SOUNDS.has(sound):
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _streams[sound]
	p.volume_db = sfx_volume_db + volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	p.play()


## Pista "main" (academia) u "omega" (simulación secreta). Si ya suena, no se reinicia.
func play_music(track := "main") -> void:
	if _track == track and _music.playing:
		return
	_track = track
	_music.stream = _music_streams.get(track, _music_streams["main"])
	_music.play()


## Volúmenes de 0 a 1 (los usa el menú de opciones).
func set_volumes(music: float, sfx: float) -> void:
	music_volume_db = linear_to_db(maxf(music, 0.001)) - 8.0
	sfx_volume_db = linear_to_db(maxf(sfx, 0.001)) - 2.5
	_music.volume_db = music_volume_db
