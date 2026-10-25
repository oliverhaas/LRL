class_name Road
extends RefCounted
## One straight street: a carriageway along the X or the Z axis. Lanes follow right-hand traffic:
## driving toward +X keeps to the +Z half, driving toward +Z keeps to the -X half. A BIKE road is the
## Radweg in the park: level with the paths beside it, for bikes only. A PLAY road is a Spielstraße:
## paved level with the sidewalks, no kerb, children play on it and cars come at walking pace.

enum Kind { RESIDENTIAL, MAIN, COLLECTOR, BIKE, PLAY }

var name: String
var kind: Kind
var along_x: bool  ## true: runs east-west; false: north-south
var centre: float  ## z of the centre line (along_x) or its x
var from: float  ## extent along the axis
var to: float
var width: float
var lanes: int  ## per direction


func _init(road_name: String, road_kind: Kind, runs_along_x: bool, centre_line: float, start: float,
		end: float, carriageway: float, lanes_each_way := 1) -> void:
	name = road_name
	kind = road_kind
	along_x = runs_along_x
	centre = centre_line
	from = start
	to = end
	width = carriageway
	lanes = lanes_each_way


func is_main() -> bool:
	return kind == Kind.MAIN


func is_collector() -> bool:
	return kind == Kind.COLLECTOR


func is_bike() -> bool:
	return kind == Kind.BIKE


func is_play() -> bool:
	return kind == Kind.PLAY


## Height of the surface vehicles ride on.
func surface() -> float:
	if is_play():
		return TownMap.SIDEWALK_Y
	return TownMap.BIKE_Y if is_bike() else TownMap.ROAD_Y


## Coordinate along the axis.
func along(p: Vector3) -> float:
	return p.x if along_x else p.z


## Signed distance from the centre line.
func offset(p: Vector3) -> float:
	return (p.z if along_x else p.x) - centre


func contains(p: Vector3, margin := 0.0) -> bool:
	var a := along(p)
	return a >= from - margin and a <= to + margin and absf(offset(p)) <= width * 0.5 + margin


func axis() -> Vector3:
	return Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)


func across_axis() -> Vector3:
	return Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)


## Unit vector from p's side of the street toward the centre line.
func toward_centre(p: Vector3) -> Vector3:
	var o := offset(p)
	return across_axis() * (-signf(o) if absf(o) > 0.001 else 1.0)


## Signed distance from p to the carriageway, negative inside.
func sdf(p: Vector3) -> float:
	var dx := absf(along(p) - (from + to) * 0.5) - (to - from) * 0.5
	var dz := absf(offset(p)) - width * 0.5
	return Vector2(maxf(dx, 0.0), maxf(dz, 0.0)).length() + minf(maxf(dx, dz), 0.0)


## Offset of a lane centre from the centre line. dir: +1 drives toward +axis, -1 back. Lane 0 runs
## next to the centre line.
func lane_offset(dir: int, lane := 0) -> float:
	var o := width * 0.5 / lanes * (lane + 0.5)
	return o * dir if along_x else -o * dir


func point(s: float, off: float, y := 0.0) -> Vector3:
	return Vector3(s, y, centre + off) if along_x else Vector3(centre + off, y, s)


## The carriageway as a rectangle on the ground (x, z).
func rect() -> Rect2:
	if along_x:
		return Rect2(from, centre - width * 0.5, to - from, width)
	return Rect2(centre - width * 0.5, from, width, to - from)
