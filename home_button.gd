extends Node2D
## Top-left "home" button. It has to be held, so a toddler's taps don't leave the game.

const AT := Vector2(58, 58)
const HOLD := 1.5
var held := 0.0
var holding := false

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		holding = event.pressed and event.position.distance_to(AT) < 44.0
		if holding:
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_leave()

func _process(delta: float) -> void:
	holding = holding and get_viewport().get_mouse_position().distance_to(AT) < 44.0
	held = held + delta if holding else 0.0
	if held >= HOLD:
		_leave()
	queue_redraw()

func _leave() -> void:
	holding = false
	held = 0.0
	get_tree().change_scene_to_file("res://menu.tscn")

func _draw() -> void:
	draw_circle(AT, 34, Color(1, 1, 1, 0.75))
	var ink := Color("2b2458")
	draw_colored_polygon(PackedVector2Array([AT + Vector2(-20, -2), AT + Vector2(0, -21), AT + Vector2(20, -2)]), ink)
	draw_rect(Rect2(AT + Vector2(-13, -3), Vector2(26, 20)), ink)
	if held > 0.0:
		draw_arc(AT, 40, -PI / 2, -PI / 2 + TAU * held / HOLD, 40, Color("ffdb73"), 7.0, true)
