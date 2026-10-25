class_name Ball
extends Node3D
## Mats's beach ball. It lies at his feet until he kicks it: then it rolls out of the playground gate,
## over the Ahornweg and stops on the far sidewalk. The child fetches it (it then floats in the
## corner of the view) and brings it back.

enum State { READY, ROLLING, LYING, HELD }

const RADIUS := 0.2
const Y := TownMap.SIDEWALK_Y
## At Mats's feet, through the gate (past the child standing there), and where it comes to rest.
const PATH := [Vector3(32.1, Y, 9.4), Vector3(30.65, Y, 10.5), Vector3(30.8, Y, 20.6)]
const REST := Vector3(30.8, Y, 20.6)
const KICK_SPEED := 6.0
const KICK_DELAY := 0.35  ## Mats's foot meets the ball this long into the kick
const HELD_AT := Vector3(0.55, -0.34, -1.2)  ## in front of the camera, low right, clear of the kerb chips

var map: TownMap
var state := State.READY

var _length := 0.0
var _s := 0.0
var _speed := 0.0
var _brake := 0.0
var _delay := 0.0
var _y := 0.0
var _home: Node  ## where the ball lives when nobody holds it
var _body: MeshInstance3D


func _init(town_map: TownMap) -> void:
	map = town_map


func _ready() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = RADIUS
	mesh.height = RADIUS * 2.0
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float seg = floor((atan(lp.z, lp.x) / 6.2832 + 0.5) * 6.0);
	vec3 c = vec3(0.95, 0.2, 0.2);
	if (seg == 1.0 || seg == 4.0) c = vec3(1.0, 0.85, 0.15);
	if (seg == 2.0 || seg == 5.0) c = vec3(0.2, 0.45, 0.95);
	c = mix(c, vec3(0.98), step(0.85, abs(normalize(lp).y)));
	ALBEDO = pow(c, vec3(2.2));
	ROUGHNESS = 0.35;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_body = MeshInstance3D.new()
	_body.mesh = mesh
	_body.material_override = mat
	add_child(_body)
	for i in PATH.size() - 1:
		_length += (PATH[i] as Vector3).distance_to(PATH[i + 1])
	reset()


## Back at Mats's feet, out of the child's hands.
func reset() -> void:
	_to_world()
	state = State.READY
	visible = true
	_s = 0.0
	_place(PATH[0], Vector3.ZERO, 1.0)


func kick() -> void:
	state = State.ROLLING
	_s = 0.0
	_speed = KICK_SPEED
	_brake = KICK_SPEED * KICK_SPEED / (2.0 * _length)
	_delay = KICK_DELAY


func hold(camera: Camera3D) -> void:
	state = State.HELD
	_home = get_parent()
	_home.remove_child(self)
	camera.add_child(self)
	transform = Transform3D(Basis(), HELD_AT)
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # a shadow floating along the ground


func tick(dt: float) -> void:
	if state == State.HELD:
		rotate_object_local(Vector3.UP, dt * 0.8)
		return
	if state != State.ROLLING:
		return
	if _delay > 0.0:
		_delay -= dt
		return
	var step := minf(_speed * dt, _length - _s)
	_s += step
	_speed = maxf(_speed - _brake * dt, 0.6)
	var at := _point(_s)
	var dir := (_point(minf(_s + 0.05, _length)) - at).normalized()
	_place(at, dir * step, dt)
	if _s >= _length - 0.001:
		state = State.LYING


## The point s metres along the path.
func _point(s: float) -> Vector3:
	for i in PATH.size() - 1:
		var a: Vector3 = PATH[i]
		var b: Vector3 = PATH[i + 1]
		var d := a.distance_to(b)
		if s <= d or i == PATH.size() - 2:
			return a.lerp(b, clampf(s / d, 0.0, 1.0))
		s -= d
	return PATH[-1]


## Moves the ball to p, rolling it over by `moved`; the height follows the ground, hopping kerbs.
func _place(p: Vector3, moved: Vector3, dt: float) -> void:
	var ground := map.ground_height(p) + RADIUS
	_y = ground if dt >= 1.0 or ground > _y else lerpf(_y, ground, 1.0 - exp(-dt * 14.0))
	position = Vector3(p.x, _y, p.z)
	if moved.length() > 0.0001:
		var axis := Vector3.UP.cross(moved.normalized())
		basis = (Basis(axis, moved.length() / RADIUS) * basis).orthonormalized()


func _to_world() -> void:
	if _home != null and get_parent() != _home:
		get_parent().remove_child(self)
		_home.add_child(self)
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
