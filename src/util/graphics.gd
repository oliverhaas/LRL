class_name Graphics
extends Node
## The graphics levels. Everything that has a cheaper way to look is in the group "graphics" and gets
## the level's settings through `set_graphics(settings)`. With "auto" the first level comes from the
## kind of graphics card, and while the game stutters it goes one level down and remembers that.
## `--graphics=low|medium|high|auto` overrides the choice; headless and screenshot runs stay on high.

signal changed

const NAMES := {"auto": "Automatisch", "low": "Niedrig", "medium": "Mittel", "high": "Hoch"}
const ORDER := ["low", "medium", "high"]
## lines: the 3D picture has at most this many and is scaled up, 0 for as many as the window.
## shadow: size of the sun's shadow map; reach: how far its shadows go; mirror: size of the pond's
## mirror against the screen, 0 for clouds only; grass: share of the tufts; plants: how far detailed
## plants reach, against high.
const LEVELS := {
	"high": {"lines": 0, "msaa": Viewport.MSAA_4X, "ssao": true, "ssil": true, "glow": true, "shadow": 8192,
		"soft": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, "reach": 150.0, "splits": 4, "mirror": 0.5, "grass": 1.0, "plants": 1.0},
	"medium": {"lines": 1080, "msaa": Viewport.MSAA_2X, "ssao": true, "ssil": false, "glow": true, "shadow": 4096,
		"soft": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "reach": 110.0, "splits": 4, "mirror": 0.35, "grass": 0.6, "plants": 0.7},
	"low": {"lines": 720, "msaa": Viewport.MSAA_2X, "ssao": false, "ssil": false, "glow": false, "shadow": 2048,
		"soft": RenderingServer.SHADOW_QUALITY_HARD, "reach": 60.0, "splits": 2, "mirror": 0.0, "grass": 0.25, "plants": 0.4},
}
const SETTLE := 4.0  ## seconds after a change that do not count: the card compiles and loads
const WINDOW := 2.0  ## the frame rate is judged over this long
const SMOOTH := 0.88  ## share of the screen's rate (at most 60) that counts as smooth

var choice := "auto"
var level := "high"
var _frames: Array[float] = []
var _sum := 0.0
var _settle := SETTLE
var _slow := 0
var _last := 0


func _ready() -> void:
	choice = Args.value("graphics", Settings.value("graphics", "auto") if Settings.kept() else "high")
	if choice != "auto" and not choice in ORDER:
		choice = "auto"
	get_window().size_changed.connect(_fit)
	_apply(_auto_level() if choice == "auto" else choice)


## The player's choice in the menu. "auto" starts again from what the card suggests.
func choose(to: String) -> void:
	choice = to
	Settings.store("graphics", to)
	if to == "auto":
		Settings.store("graphics_auto", "")
	_apply(_auto_level() if to == "auto" else to)


func label() -> String:
	return "%s (%s)" % [NAMES.auto, NAMES[level]] if choice == "auto" else NAMES[choice]


static func first_level(card: RenderingDevice.DeviceType) -> String:
	match card:
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			return "high"
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_CPU:
			return "low"
	return "medium"


func _auto_level() -> String:
	var found: String = Settings.value("graphics_auto", "")
	return found if found in ORDER else first_level(RenderingServer.get_video_adapter_type())


func _apply(to: String) -> void:
	level = to
	_settle = SETTLE
	_forget()
	var g: Dictionary = LEVELS[to]
	get_viewport().msaa_3d = g.msaa
	RenderingServer.directional_shadow_atlas_set_size(g.shadow, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(g.soft)
	_fit()
	get_tree().call_group("graphics", "set_graphics", g)
	changed.emit()


func _fit() -> void:
	var lines: int = LEVELS[level].lines
	var scale := minf(1.0, float(lines) / maxi(get_window().size.y, 1)) if lines > 0 else 1.0
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = scale


func _process(_dt: float) -> void:
	# the clock, because slow motion bends dt
	var now := Time.get_ticks_usec()
	var dt := (now - _last) / 1e6
	_last = now
	if choice != "auto" or level == "low" or not Settings.kept():
		return
	if dt > 0.5 or not get_window().has_focus():
		_forget()
		return
	watch(dt, minf(_screen_rate(), 60.0))


func _screen_rate() -> float:
	var rate := DisplayServer.screen_get_refresh_rate()
	return rate if rate > 0.0 else 60.0


## Counts a frame that took dt seconds. Two slow windows in a row bring the next lower level, or the
## lowest when it is far too slow.
func watch(dt: float, rate: float) -> void:
	if _settle > 0.0:
		_settle -= dt
		return
	_frames.append(dt)
	_sum += dt
	if _sum < WINDOW:
		return
	# a hitch now and then is not a slow card: the worst frames do not count
	_frames.sort()
	var counted := _frames.slice(0, ceili(_frames.size() * 0.95))
	var fps: float = counted.size() / counted.reduce(func(a, b): return a + b)
	var slow := _slow + 1 if fps < rate * SMOOTH else 0
	_forget()
	_slow = slow
	if _slow >= 2:
		var to: String = "low" if fps < rate * 0.45 else ORDER[maxi(ORDER.find(level) - 1, 0)]
		Settings.store("graphics_auto", to)
		_apply(to)


func _forget() -> void:
	_frames.clear()
	_sum = 0.0
	_slow = 0
