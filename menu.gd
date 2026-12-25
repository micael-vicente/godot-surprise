extends Node2D
## Pick a game. Big pictures, so it works without reading.

const GAMES := [
	{"scene": "res://main.tscn", "name": "A Little Sky For You", "rect": Rect2(150, 220, 450, 360), "colour": Color("2b2458")},
	{"scene": "res://bubbles.tscn", "name": "Animal Bubbles", "rect": Rect2(680, 220, 450, 360), "colour": Color("2f8fb8")},
]
var selected := -1
var t := 0.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		selected = _card_at(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_open(_card_at(event.position))
	elif event.is_action_pressed("ui_left"):
		selected = 0
	elif event.is_action_pressed("ui_right"):
		selected = 1
	elif event.is_action_pressed("ui_accept"):
		_open(selected)

func _card_at(p: Vector2) -> int:
	for i in GAMES.size():
		if GAMES[i].rect.has_point(p):
			return i
	return -1

func _open(i: int) -> void:
	if i >= 0:
		get_tree().change_scene_to_file(GAMES[i].scene)

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("14163a"))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(0, 130), "What shall we play?", HORIZONTAL_ALIGNMENT_CENTER, 1280, 56, Color("ffdb73"))
	for i in GAMES.size():
		var r: Rect2 = GAMES[i].rect.grow(10 if i == selected else 0)
		draw_rect(r, GAMES[i].colour)
		draw_rect(r, Color("ffdb73") if i == selected else Color(1, 1, 1, 0.3), false, 6.0)
		draw_string(font, Vector2(r.position.x, r.end.y - 30), GAMES[i].name, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 32, Color.WHITE)
	# star card
	var star := PackedVector2Array()
	for i in 10:
		star.append(Vector2(375, 370) + Vector2.from_angle(-PI / 2 + i * PI / 5 + sin(t) * 0.15) * (100.0 if i % 2 == 0 else 45.0))
	draw_colored_polygon(star, Color("ffdb73"))
	# bubble card
	for b in [Vector3(905, 370, 95), Vector3(1030, 300, 40), Vector3(775, 450, 32)]:
		var p := Vector2(b.x, b.y + sin(t * 2.0 + b.x) * 8.0)
		draw_circle(p, b.z, Color(1, 1, 1, 0.3))
		draw_arc(p, b.z, 0, TAU, 48, Color.WHITE, 4.0, true)
		draw_circle(p + Vector2(-b.z, -b.z) * 0.4, b.z * 0.18, Color.WHITE)
	var face := Vector2(905, 370 + sin(t * 2.0 + 905) * 8.0)
	draw_circle(face, 50, Color("ffdb73"))
	draw_circle(face + Vector2(-18, -10), 7, Color("2a1c1c"))
	draw_circle(face + Vector2(18, -10), 7, Color("2a1c1c"))
	draw_arc(face + Vector2(0, 8), 20, 0.3, PI - 0.3, 16, Color("2a1c1c"), 5.0, true)
