class_name Hud
extends CanvasLayer
## Everything on screen: the goal, the left-right-left chips at the curb, the comic word on impact,
## the lesson card after a knock and the win card.

const Fonts := preload("res://src/ui/fonts.gd")
const INK := Color(0.16, 0.15, 0.24)
const PAPER := Color(1.0, 0.98, 0.93)
const GOOD := Color(0.3, 0.78, 0.42)
const PINK := Color(0.95, 0.27, 0.52)
const HINT_FADE := 0.3  ## seconds
const WORDS := ["RUMMS!", "PLATT!", "BONK!", "AUTSCH!", "KAWUMM!"]

var _root: Control
var _goal: PanelContainer
var _goal_title: Label
var _goal_text: Label
var _compass: Control
var _compass_arrow: Polygon2D
var _compass_dist: Label
var _warning: PanelContainer
var _warning_label: Label
var _curb: PanelContainer
var _light: PanelContainer
var _light_lamps: Array[ColorRect] = []
var _light_label: Label
var _chips: Array[Label] = []
var _chip_boxes: Array[PanelContainer] = []
var _turn_left: Label
var _turn_right: Label
var _hint: Label
var _bam: Control
var _bam_label: Label
var _card: PanelContainer
var _card_title: Label
var _card_lines: Label
var _card_rule: Label
var _card_prompt: Label
var _banner: PanelContainer
var _banner_title: Label
var _banner_lines: Label
var _banner_rule: Label
var _banner_count: Label
var _banner_prompt: Label
var _dot: Panel
var _pulse := 0.0
var _hint_time := 0.0


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_goal()
	_build_compass()
	_build_curb()
	_build_light()
	_build_warning()
	_build_hint()
	_build_dot()
	_build_bam()
	_build_card()
	_build_banner()


func _process(dt: float) -> void:
	_pulse += dt
	_hint_time -= dt
	_hint.modulate.a = clampf(_hint_time / HINT_FADE, 0.0, 1.0)


func show_play(on: bool) -> void:
	_goal.visible = on
	_dot.visible = on
	_compass.visible = on
	if not on:
		_curb.visible = false
		_light.visible = false
		_warning.visible = false
		_hint_time = 0.0


## The errand in the top left corner: what to do, and where to go now.
func set_goal(title: String, text: String) -> void:
	_goal_title.text = title.to_upper()
	_goal_text.text = text


## angle: where the goal is, seen from the view direction (0 ahead, positive to the left).
func show_compass(angle: float, dist: float) -> void:
	_compass_arrow.rotation = -angle
	_compass_dist.text = "%d m" % int(round(dist))


## A red warning at the bottom (on the Hauptstraße kerb), or "" to hide it.
func warn(text: String) -> void:
	_warning.visible = text != ""
	if text != "":
		_light.visible = false  # they share the place at the bottom
		_warning_label.text = text
		var s := 1.0 + 0.04 * sin(_pulse * 8.0)
		_warning.pivot_offset = _warning.size / 2
		_warning.scale = Vector2(s, s)


## at_curb: standing at the kerb. step: 0-3 of left-right-left. turned: "left", "right" or "".
## title: something else to say on top than the usual.
func show_curb(at_curb: bool, step: int, safe: bool, turned: String, title_text := "", place := "Am Bordstein") -> void:
	_curb.visible = at_curb or (step > 0 and step < 3)
	for i in 3:
		var done := i < step
		var current := i == step and not safe
		var sb: StyleBoxFlat = _chip_boxes[i].get_theme_stylebox("panel")
		sb.bg_color = GOOD if done else (Color(1, 1, 1) if current else Color(0.9, 0.9, 0.92))
		sb.border_color = GOOD.darkened(0.3) if done else (PINK if current else Color(0.75, 0.75, 0.8))
		_chips[i].add_theme_color_override("font_color", Color.WHITE if done else INK)
		var s := 1.0 + (0.06 * sin(_pulse * 7.0) if current else 0.0)
		_chip_boxes[i].pivot_offset = _chip_boxes[i].size / 2
		_chip_boxes[i].scale = Vector2(s, s)
	var title: Label = _curb.get_node("V/Title")
	title.text = "Gut! Jetzt los!" if safe else place + ": erst gucken!"
	title.add_theme_color_override("font_color", GOOD.darkened(0.2) if safe else INK)
	if title_text != "":
		title.text = title_text
		title.add_theme_color_override("font_color", PINK)
	_turn_left.modulate.a = 1.0 if turned == "left" else 0.25
	_turn_right.modulate.a = 1.0 if turned == "right" else 0.25


## The pedestrian light, big, while waiting at it: red man or green man.
func show_light(on: bool, green: bool, requested: bool) -> void:
	_light.visible = on
	if not on:
		return
	_light_lamps[0].color = Color(0.95, 0.2, 0.15) if not green else Color(0.3, 0.12, 0.12)
	_light_lamps[1].color = Color(0.25, 0.85, 0.4) if green else Color(0.1, 0.25, 0.14)
	if green:
		_light_label.text = "Grün! Jetzt gehen."
	elif requested:
		_light_label.text = "Rot: warten.\nGleich wird es grün."
	else:
		_light_label.text = "Rot: warten."
	_light_label.add_theme_color_override("font_color", GOOD.darkened(0.2) if green else INK)


func hint(text: String, sec := 4.0) -> void:
	_hint_time = sec
	if text == _hint.text:
		return
	_hint.text = text
	_hint.reset_size()
	_hint.position.x = (_root.size.x - _hint.size.x) * 0.5


func bam() -> void:
	_bam_label.text = WORDS[randi() % WORDS.size()]
	_bam.visible = true
	_bam.pivot_offset = _bam.size / 2
	_bam.scale = Vector2(0.2, 0.2)
	_bam.rotation = randf_range(-0.25, 0.25)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(_bam, "scale", Vector2(1.15, 1.15), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_bam, "scale", Vector2(1.0, 1.0), 0.1)
	tw.tween_interval(0.9)
	tw.tween_property(_bam, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func(): _bam.visible = false; _bam.modulate.a = 1.0)


func show_card(title: String, lines: String, rule: String, prompt: String, good := false) -> void:
	_card_title.text = title
	_card_title.add_theme_color_override("font_color", GOOD.darkened(0.15) if good else PINK)
	_card_lines.text = lines
	_card_rule.text = rule
	_card_rule.get_parent().visible = rule != ""
	_card_prompt.text = prompt
	_card.visible = true
	_card.pivot_offset = _card.size / 2
	_card.scale = Vector2(0.85, 0.85)
	_card.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.set_ignore_time_scale(true)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_card, "modulate:a", 1.0, 0.2)


## The lesson after a knock: a wide banner along the bottom, so the street scene above stays in view.
func show_banner(title: String, lines: String, rule: String, count: String, prompt: String) -> void:
	_banner_title.text = title
	_banner_lines.text = lines
	_banner_rule.text = rule
	_banner_count.text = count
	_banner_prompt.text = prompt
	_banner.visible = true
	_banner.modulate.a = 0.0
	_banner.position.y += 40.0
	var tw := create_tween().set_parallel()
	tw.set_ignore_time_scale(true)
	tw.tween_property(_banner, "position:y", _banner.position.y - 40.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_banner, "modulate:a", 1.0, 0.2)


func hide_card() -> void:
	_card.visible = false
	_banner.visible = false


func card_visible() -> bool:
	return _card.visible or _banner.visible


# --- building -----------------------------------------------------------------------------------

func _panel_style(bg: Color, border: Color, radius := 18, border_w := 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(14)
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 4)
	return sb


func _label(text: String, size: int, color := INK, bold := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Fonts.bold() if bold else Fonts.regular())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _build_goal() -> void:
	_goal = PanelContainer.new()
	_goal.add_theme_stylebox_override("panel", _panel_style(PAPER, INK, 16, 3))
	_goal.position = Vector2(24, 20)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	_goal_title = _label("ZIEL", 18, PINK)
	v.add_child(_goal_title)
	_goal_text = _label("", 26)
	v.add_child(_goal_text)
	_goal.add_child(v)
	_root.add_child(_goal)


func _build_compass() -> void:
	_compass = Control.new()
	_compass.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_compass.position.y = 64
	_compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var disc := Panel.new()
	disc.add_theme_stylebox_override("panel", _panel_style(PAPER, INK, 38, 4))
	disc.size = Vector2(76, 76)
	disc.position = -disc.size / 2
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compass.add_child(disc)
	_compass_arrow = Polygon2D.new()
	_compass_arrow.polygon = PackedVector2Array([Vector2(0, -28), Vector2(18, 8), Vector2(6, 4), Vector2(6, 22),
		Vector2(-6, 22), Vector2(-6, 4), Vector2(-18, 8)])
	_compass_arrow.color = PINK
	_compass.add_child(_compass_arrow)
	_compass_dist = _label("", 22, Color.WHITE)
	_compass_dist.add_theme_color_override("font_outline_color", INK)
	_compass_dist.add_theme_constant_override("outline_size", 8)
	_compass_dist.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_compass_dist.position = Vector2(-60, 40)
	_compass_dist.size = Vector2(120, 30)
	_compass.add_child(_compass_dist)
	_root.add_child(_compass)


func _build_warning() -> void:
	_warning = PanelContainer.new()
	_warning.add_theme_stylebox_override("panel", _panel_style(Color(0.95, 0.22, 0.2), INK, 20, 4))
	_warning.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_warning.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_warning.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_warning.position.y -= 30
	_warning_label = _label("", 30, Color.WHITE)
	_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning.add_child(_warning_label)
	_warning.visible = false
	_root.add_child(_warning)


func _build_curb() -> void:
	_curb = PanelContainer.new()
	_curb.add_theme_stylebox_override("panel", _panel_style(PAPER, INK, 20, 3))
	_curb.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_curb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_curb.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_curb.position.y -= 30
	var v := VBoxContainer.new()
	v.name = "V"
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := _label("Am Bordstein: erst gucken!", 26)
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	_turn_left = _label("<", 40, PINK)
	h.add_child(_turn_left)
	for word in ["LINKS", "RECHTS", "LINKS"]:
		var box := PanelContainer.new()
		var sb := _panel_style(Color.WHITE, PINK, 14, 3)
		sb.set_content_margin_all(10)
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.shadow_size = 0
		box.add_theme_stylebox_override("panel", sb)
		var l := _label(word, 28)
		box.add_child(l)
		h.add_child(box)
		_chips.append(l)
		_chip_boxes.append(box)
	_turn_right = _label(">", 40, PINK)
	h.add_child(_turn_right)
	v.add_child(h)
	_curb.add_child(v)
	_curb.visible = false
	_root.add_child(_curb)


func _build_light() -> void:
	_light = PanelContainer.new()
	_light.add_theme_stylebox_override("panel", _panel_style(PAPER, INK, 20, 3))
	_light.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_light.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_light.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_light.position.y -= 30
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	var housing := PanelContainer.new()
	var sb := _panel_style(Color(0.13, 0.14, 0.15), INK, 10, 2)
	sb.set_content_margin_all(6)
	sb.shadow_size = 0
	housing.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	for walking in [false, true]:
		var lamp := ColorRect.new()
		lamp.custom_minimum_size = Vector2(44, 58)
		var man := TextureRect.new()
		man.texture = Signs.figure(walking)
		man.set_anchors_preset(Control.PRESET_FULL_RECT)
		man.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		man.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		man.modulate = Color(1, 1, 1, 0.85)
		lamp.add_child(man)
		v.add_child(lamp)
		_light_lamps.append(lamp)
	housing.add_child(v)
	h.add_child(housing)
	_light_label = _label("Rot: warten.", 30)
	_light_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_light_label.size_flags_vertical = Control.SIZE_FILL
	h.add_child(_light_label)
	_light.add_child(h)
	_light.visible = false
	_root.add_child(_light)


func _build_hint() -> void:
	_hint = _label("", 26, INK)
	var pill := _panel_style(PAPER, INK, 16, 3)
	pill.content_margin_left = 18
	pill.content_margin_right = 18
	pill.content_margin_top = 6
	pill.content_margin_bottom = 6
	_hint.add_theme_stylebox_override("normal", pill)
	_hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.position.y = 150
	_hint.modulate.a = 0.0
	_root.add_child(_hint)


func _build_dot() -> void:
	_dot = Panel.new()
	var sb := _panel_style(Color(1, 1, 1, 0.9), Color(INK, 0.55), 5, 2)
	sb.shadow_size = 0
	_dot.add_theme_stylebox_override("panel", sb)
	_dot.size = Vector2(10, 10)
	_dot.set_anchors_preset(Control.PRESET_CENTER)
	_dot.position -= Vector2(5, 5)
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dot)


func _build_bam() -> void:
	_bam = preload("res://src/ui/burst.gd").new()
	_bam.custom_minimum_size = Vector2(620, 380)
	_bam.size = _bam.custom_minimum_size
	_bam.set_anchors_preset(Control.PRESET_CENTER)
	_bam.position = -_bam.size / 2
	_bam_label = _label("RUMMS!", 120, Color(0.98, 0.2, 0.15))
	_bam_label.add_theme_color_override("font_outline_color", INK)
	_bam_label.add_theme_constant_override("outline_size", 28)
	_bam_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bam_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bam_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bam.add_child(_bam_label)
	_bam.visible = false
	_root.add_child(_bam)


func _build_card() -> void:
	_card = PanelContainer.new()
	var sb := _panel_style(PAPER, INK, 28, 5)
	sb.set_content_margin_all(36)
	_card.add_theme_stylebox_override("panel", sb)
	_card.custom_minimum_size = Vector2(760, 0)
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	_card_title = _label("", 64, PINK)
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_card_title)
	_card_lines = _label("", 32, INK, false)
	_card_lines.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_card_lines)
	var rule_box := PanelContainer.new()
	var rsb := _panel_style(Color(1.0, 0.93, 0.55), Color(0.85, 0.65, 0.1), 16, 3)
	rsb.shadow_size = 0
	rule_box.add_theme_stylebox_override("panel", rsb)
	_card_rule = _label("", 34)
	_card_rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule_box.add_child(_card_rule)
	v.add_child(rule_box)
	_card_prompt = _label("", 26, Color(0.45, 0.45, 0.55))
	_card_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_card_prompt)
	_card.add_child(v)
	_card.visible = false
	_root.add_child(_card)


func _build_banner() -> void:
	_banner = PanelContainer.new()
	var sb := _panel_style(PAPER, INK, 26, 5)
	sb.set_content_margin_all(26)
	sb.content_margin_left = 36
	sb.content_margin_right = 36
	_banner.add_theme_stylebox_override("panel", sb)
	_banner.custom_minimum_size = Vector2(1240, 0)
	_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_banner.offset_top = -28
	_banner.offset_bottom = -28
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 36)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 6)
	_banner_title = _label("", 58, PINK)
	left.add_child(_banner_title)
	_banner_lines = _label("", 30, INK, false)
	left.add_child(_banner_lines)
	h.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 12)
	var rule_box := PanelContainer.new()
	var rsb := _panel_style(Color(1.0, 0.93, 0.55), Color(0.85, 0.65, 0.1), 16, 3)
	rsb.shadow_size = 0
	rule_box.add_theme_stylebox_override("panel", rsb)
	_banner_rule = _label("", 32)
	_banner_rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rule_box.add_child(_banner_rule)
	right.add_child(rule_box)
	var foot := HBoxContainer.new()
	_banner_count = _label("", 25, INK.lerp(PAPER, 0.22), false)
	_banner_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_banner_count)
	_banner_prompt = _label("", 25, INK.lerp(PAPER, 0.22))
	foot.add_child(_banner_prompt)
	right.add_child(foot)
	h.add_child(right)
	_banner.add_child(h)
	_banner.visible = false
	_root.add_child(_banner)
