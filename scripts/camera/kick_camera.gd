class_name KickCamera
extends Camera3D
## Kicker's-eye camera: stands where the kicker stands and never travels
## downfield. During the flight it only turns its head a little to watch the
## ball (camera_follow_strength). Plus a small shake on contact.
## Uses KEEP_WIDTH so the framing is the same on tall phones and wide monitors.

## Camera position relative to the ball spot.
@export var home_offset: Vector3 = Vector3(0.0, 2.0, 2.4)
## How far below level the camera looks (degrees). Raises/lowers the posts on screen.
@export var look_down_deg: float = 12.0

var _spot := Vector3.ZERO
## home_offset turned to face the line of the kick (yaw at reset_to()).
var _offset := Vector3.ZERO
var _home_look := Vector3.ZERO
var _target: Node3D
var _strength := 0.0
var _speed := 3.0
var _pos := Vector3.ZERO
var _look := Vector3.ZERO
var _shake := 0.0


func _ready() -> void:
	keep_aspect = Camera3D.KEEP_WIDTH
	_offset = home_offset


## Snap back to the home framing for a kick of `distance_m` (downfield).
## yaw_deg (+ = right): the line from the ball to the middle of the posts, for
## a ball spotted off the middle (BallSpot): the camera stands behind the ball
## on that line, the way a kicker lines up.
func reset_to(spot: Vector3, distance_m: float, yaw_deg: float = 0.0) -> void:
	_spot = spot
	_target = null
	_strength = 0.0
	_shake = 0.0
	var turn := Basis(Vector3.UP, -deg_to_rad(yaw_deg))
	var along := distance_m / maxf(cos(deg_to_rad(yaw_deg)), 0.1)
	_offset = turn * home_offset
	var drop := tan(deg_to_rad(look_down_deg)) * (along + home_offset.z)
	_home_look = spot + turn * Vector3(0.0, home_offset.y - drop, -along)
	_pos = spot + _offset
	_look = _home_look
	_apply()


func follow(target: Node3D, strength: float, speed: float) -> void:
	_target = target
	_strength = strength
	_speed = speed


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _process(delta: float) -> void:
	var want_pos := _spot + _offset
	var want_look := _home_look
	if _target != null and _strength > 0.0:
		var tp := _target.global_position
		var travel := tp - _spot
		# Ease in so the view doesn't dip toward the ball at the moment of contact.
		var f := _strength * clampf(travel.length() / 6.0, 0.0, 1.0)
		want_look = want_look.lerp(tp, f)  # head turn only; position stays put
	var k := 1.0 - exp(-_speed * delta)
	_pos = _pos.lerp(want_pos, k)
	_look = _look.lerp(want_look, k)
	_shake = move_toward(_shake, 0.0, delta * 0.6)
	_apply()


func _apply() -> void:
	var jitter := Vector3.ZERO
	if _shake > 0.0:
		jitter = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * _shake
	global_position = _pos + jitter
	look_at(_look, Vector3.UP)
