class_name Sfx
extends Node
## One-shot sounds and the city hum. Positional sounds (engines, horns) live on the cars.

const SOUNDS := {
	"horn_car": preload("res://assets/sfx/horn_car.wav"),
	"horn_truck": preload("res://assets/sfx/horn_truck.wav"),
	"trumpet": preload("res://assets/sfx/trumpet.wav"),
	"siren": preload("res://assets/sfx/siren.wav"),
	"poof": preload("res://assets/sfx/poof.wav"),
	"crash": preload("res://assets/sfx/crash.wav"),
	"boing": preload("res://assets/sfx/boing.wav"),
	"screech": preload("res://assets/sfx/screech.wav"),
	"win": preload("res://assets/sfx/win.wav"),
	"tick_1": preload("res://assets/sfx/tick_1.wav"),
	"tick_2": preload("res://assets/sfx/tick_2.wav"),
	"tick_3": preload("res://assets/sfx/tick_3.wav"),
	"step": preload("res://assets/sfx/step.wav"),
	"whoosh": preload("res://assets/sfx/whoosh.wav"),
	"bell": preload("res://assets/sfx/bell.wav"),
	"quack": preload("res://assets/sfx/quack.wav"),
	"pop": preload("res://assets/sfx/pop.wav"),
	"whistle": preload("res://assets/sfx/whistle.wav"),
	"slurp": preload("res://assets/sfx/slurp.wav"),
}
const HORNS := {"truck": "horn_truck", "siren": "siren", "trumpet": "trumpet", "car": "horn_car", "bell": "bell",
	"whistle": "whistle", "slurp": "slurp"}

var _ambience: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var city: AudioStreamWAV = preload("res://assets/sfx/city_loop.wav").duplicate()
	city.loop_mode = AudioStreamWAV.LOOP_FORWARD
	city.loop_end = int(city.get_length() * city.mix_rate)
	_ambience = AudioStreamPlayer.new()
	_ambience.stream = city
	_ambience.volume_db = -10.0
	add_child(_ambience)
	_ambience.play()
	set_muted(Args.has("mute") or Settings.value("muted", false))


func play(sound: String, db := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = SOUNDS[sound]
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func horn(kind: String, db := 0.0) -> void:
	play(HORNS.get(kind, "horn_truck"), db, 0.9)


func set_muted(m: bool) -> void:
	AudioServer.set_bus_mute(0, m)


func is_muted() -> bool:
	return AudioServer.is_bus_mute(0)
