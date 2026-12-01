extends Node
## Screenshot / simulation runner (desktop only, not shipped in gameplay).
## Run: xvfb-run -a godot --path . --resolution 800x450 tools/runner.tscn -- out.png [frames] [tp=x,z,yawdeg] [drive=thr,steer,sec] [engine]
var frames := 0
var target_frames := 40
var out_path := ""
var tp := ""
var drive := ""
var start_engine := false
var _drive_t := 0.0
var _drive_thr := 0.0
var _drive_steer := 0.0
var main: Node

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("tp="):
			tp = a.substr(3)
		elif a.begins_with("drive="):
			drive = a.substr(6)
		elif a == "engine":
			start_engine = true
		elif a.is_valid_int():
			target_frames = int(a)
		elif a.ends_with(".png"):
			out_path = a
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)

func _physics_process(_dt: float) -> void:
	if main == null:
		return
	if tp != "":
		var parts := tp.split(",")
		main.bus.global_position = Vector3(float(parts[0]), 1.2, float(parts[1]))
		if parts.size() >= 3:
			main.bus.rotation = Vector3(0, deg_to_rad(float(parts[2])), 0)
		main.bus.linear_velocity = Vector3.ZERO
		main.bus.angular_velocity = Vector3.ZERO
		tp = ""
	if drive != "":
		var d := drive.split(",")
		_drive_thr = float(d[0])
		_drive_steer = float(d[1]) if d.size() > 1 else 0.0
		_drive_t = float(d[2]) if d.size() > 2 else 5.0
		drive = ""
	if start_engine:
		main.bus.engine_on = true
		start_engine = false
	if _drive_t > 0.0:
		_drive_t -= 1.0 / 60.0
		main.bus.input_throttle = _drive_thr
		main.bus.input_steer = _drive_steer

func _process(_dt: float) -> void:
	frames += 1
	if out_path != "" and frames >= target_frames:
		var img := get_tree().root.get_texture().get_image()
		img.save_png(out_path)
		print("SHOT saved ", out_path, " ", img.get_width(), "x", img.get_height())
		get_tree().quit()
