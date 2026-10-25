extends Control
## A comic-book starburst behind the impact word.


func _draw() -> void:
	var c := size / 2
	var pts := PackedVector2Array()
	var n := 18
	for i in n * 2:
		var a := TAU * i / (n * 2)
		var r := (0.5 if i % 2 == 0 else 0.34) * (1.0 + 0.12 * sin(i * 2.3))
		pts.append(c + Vector2(cos(a) * size.x * r, sin(a) * size.y * r))
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_colored_polygon(pts, Color(1.0, 0.86, 0.2))
	draw_polyline(outline, Color(0.16, 0.15, 0.24), 8.0, true)
