extends SceneTree

## Headless multi-resolution UI bounds checker for Touchline FC.
## Run: godot --headless --path TouchlineFC --script res://tests/test_ui_layout.gd

const TEST_SIZES: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 720),
	Vector2i(1024, 600),
]

const MAIN_SCENE_PATH: String = "res://scenes/main/MainShell.tscn"


func _is_inside_scroll(node: Node) -> bool:
	var p: Node = node.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func _initialize() -> void:
	var failed: int = 0
	var packed: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	if packed == null:
		push_error("Failed to load " + MAIN_SCENE_PATH)
		quit(1)
		return

	for sz in TEST_SIZES:
		var vp := SubViewport.new()
		vp.size = sz
		root.add_child(vp)
		var ui := packed.instantiate() as Control
		vp.add_child(ui)
		await process_frame
		await process_frame

		var bounds := Rect2(Vector2.ZERO, Vector2(sz)).grow(2.0)
		var offscreen_count: int = 0
		for n in ui.find_children("*", "Control", true, false):
			var c := n as Control
			if not c.is_visible_in_tree():
				continue
			if _is_inside_scroll(c):
				continue
			var r: Rect2 = c.get_global_rect()
			if r.size.x <= 0.0 or r.size.y <= 0.0:
				continue
			if not bounds.encloses(r):
				offscreen_count += 1
				if offscreen_count <= 5:
					push_warning("[%dx%d] %s outside viewport: %s" % [sz.x, sz.y, ui.get_path_to(c), r])
		print("[LAYOUT %dx%d] offscreen=%d" % [sz.x, sz.y, offscreen_count])
		if offscreen_count > 0:
			failed += offscreen_count
		vp.free()

	print("Layout check done: %d issues" % failed)
	quit(0 if failed == 0 else 1)
