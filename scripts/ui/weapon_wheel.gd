class_name WeaponWheel extends Control
## Held X: everything the player has on them, in a ring, with a picture and what is left in it. The mouse or the right stick points,
## letting go takes it. Arms keeps what is pointed at; this only draws it.
const INNER := 118.0
const OUTER := 372.0
static var art := {}
var shown := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func picture(id: String) -> Texture2D:
	if not art.has(id):
		var at := "res://assets/tex/arms/%s.png" % (id if id != "" else "fists")
		art[id] = load(at) if ResourceLoader.exists(at) else null
	return art[id]


func _process(dt: float) -> void:
	var p := Game.player()
	var on: bool = p != null and p.arms != null and p.arms.wheel
	shown = move_toward(shown, 1.0 if on else 0.0, dt / maxf(0.05, Engine.time_scale) * 9.0)
	visible = shown > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	var p := Game.player()
	if p == null or p.arms == null:
		return
	var a := p.arms
	var all := Arms.slots()
	var c := size * 0.5
	var k := shown
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.45 * k))
	var f := Style.font("BarlowCond")
	var b := Style.font("BarlowCondBold")
	var part := TAU / all.size()
	for i in all.size():
		var id: String = all[i]
		var on := id == a.pick
		var mid := -PI * 0.5 + i * part
		var far := OUTER + (14.0 if on else 0.0)
		var pts := PackedVector2Array()
		var steps := int(48.0 / all.size()) + 4
		for j in steps + 1:
			pts.append(c + Vector2.from_angle(mid + part * (float(j) / steps - 0.5) * 0.985) * far * lerpf(0.92, 1.0, k))
		for j in steps + 1:
			pts.append(c + Vector2.from_angle(mid - part * (float(j) / steps - 0.5) * 0.965) * INNER)
		draw_colored_polygon(pts, Color(0.10, 0.115, 0.14, 0.94 * k) if on else Color(0.03, 0.036, 0.046, 0.86 * k))
		if on:
			var edge := pts.slice(0, steps + 1)
			draw_polyline(edge, Color(Style.SODIUM, k), 5.0, true)
		var at := c + Vector2.from_angle(mid) * (INNER + OUTER) * 0.5
		var pic := picture(id)
		if pic:
			var box := Vector2(204, 136) * (1.08 if on else 1.0)
			draw_texture_rect(pic, Rect2(at - box * 0.5 - Vector2(0, 26), box), false, Color(1, 1, 1, k * (1.0 if on else 0.72)))
		var name_ := title(id)
		draw_string(b, at + Vector2(-120, 64 if pic else 8), name_, HORIZONTAL_ALIGNMENT_CENTER, 240, 29, Color(Style.PALE, k))
		var sub := left_in(id)
		if sub != "":
			draw_string(f, at + Vector2(-120, 92), sub, HORIZONTAL_ALIGNMENT_CENTER, 240, 24, Color(Style.BLOOD.lightened(0.35) if sub == "No shots" else Style.SODIUM, k))
	# the middle: what it is good at
	var words := about(a.pick)
	draw_multiline_string(f, c + Vector2(-88, -14 if words.length() > 24 else 6), words, HORIZONTAL_ALIGNMENT_CENTER, 176, 22, 4, Color(Style.PALE, 0.85 * k))
	var under := "Point, then let go of %s" % Controls.label("weapon")
	if all.size() <= 2:
		under += ".   The pawnshop sells more"
	draw_string(f, Vector2(0, minf(size.y - 24.0, c.y + OUTER + 50.0)), under, HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, Color(Style.PALE, 0.8 * k))


static func title(id: String) -> String:
	return "Bare hands" if id == "" else Arms.LIST[id].name


## The shots: in it, and what is left in the pockets.
static func left_in(id: String) -> String:
	if not Arms.gun(id):
		if id != "" and Arms.LIST[id].has("life"):
			var left := maxi(0, int(Arms.LIST[id].life) - Arms.worn(id))
			return "" if left > 12 else "Nearly broken"
		return ""
	var in_it := Arms.loaded(id)
	var on_him := int(Arms.own().shots.get(id, 0)) - in_it
	return "No shots" if in_it + on_him <= 0 else "%d loaded, %d more" % [in_it, on_him]


static func about(id: String) -> String:
	if id == "":
		return "Nothing in your hands. Nobody minds"
	return Arms.LIST[id].get("about", "Always with you. Opens cars and doors")
