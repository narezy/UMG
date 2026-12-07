extends RigidBody3D

var kind := "crate"
var props: Node3D
var home: Transform3D
var gone := false
var size := 1.0


func poke(push: Vector3, at: Vector3, dmg: float) -> void:
	if gone:
		return
	if kind == "barrel" and dmg > 0.0:
		props.explode(self)
		return
	apply_impulse(push * mass, at - global_position)
