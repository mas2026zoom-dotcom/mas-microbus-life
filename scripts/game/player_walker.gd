class_name PlayerWalker
extends CharacterBody3D
## The player on foot (spec section 21): after leaving the microbus the camera
## follows the person, who can walk, enter shops and owned houses, and return.

const WALK_SPEED := 3.4
const TURN_SPEED := 2.6

var input_fwd := 0.0     # -1..1
var input_turn := 0.0    # -1..1
var active := false

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	var body := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.22
	cm.height = 1.1
	body.mesh = cm
	body.position.y = 0.85
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.2, 0.35, 0.7)
	body.material_override = bm
	add_child(body)
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.16
	sph.height = 0.32
	head.mesh = sph
	head.position.y = 1.62
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(0.85, 0.65, 0.5)
	head.material_override = hm
	add_child(head)
	visible = false

func _physics_process(dt: float) -> void:
	if not active:
		return
	rotation.y += input_turn * TURN_SPEED * dt
	var fwd: Vector3 = -global_transform.basis.z
	velocity = fwd * input_fwd * WALK_SPEED
	velocity.y = -9.0
	move_and_slide()
	if global_position.y < -50.0:
		# safety net: never fall out of the world
		global_position = Vector3(45, 1.0, 55)

func spawn_at(pos: Vector3, yaw: float) -> void:
	global_position = pos
	rotation.y = yaw
	visible = true
	active = true

func park() -> void:
	active = false
	visible = false
	input_fwd = 0.0
	input_turn = 0.0
