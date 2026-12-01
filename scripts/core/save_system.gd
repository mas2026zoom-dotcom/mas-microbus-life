extends Node
## Save / load with autosave. Writes to a temp file first so a crash during
## saving can never corrupt the previous save.

const SAVE_PATH := "user://save.json"
const TMP_PATH := "user://save.tmp"
const AUTOSAVE_SECONDS := 10.0

var save_provider: Callable = Callable()   # lets the world add the live vehicle position
var _timer: Timer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().set_auto_accept_quit(false)
	_timer = Timer.new()
	_timer.wait_time = AUTOSAVE_SECONDS
	_timer.autostart = true
	_timer.timeout.connect(save_game)
	add_child(_timer)

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save_game() -> bool:
	if save_provider.is_valid():
		save_provider.call()
	var f := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("save failed: cannot open temp file")
		return false
	f.store_string(JSON.stringify(GameState.to_dict()))
	f.close()
	var dir := DirAccess.open("user://")
	if dir == null:
		return false
	if dir.file_exists("save.json"):
		dir.remove("save.json")
	return dir.rename("save.tmp", "save.json") == OK

func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	GameState.from_dict(parsed)
	return true

func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_game()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()
		get_tree().quit()
