extends Node2D
## For a three-year-old: pop bubbles to set the animals free.
## No score, no timer, no way to lose. Any click or key does something.

const W := 1280.0
const H := 720.0
const RADIUS := 90.0
const KINDS := [
	{"colour": Color("ffb347"), "note": 0},   # cat
	{"colour": Color("7ccf5b"), "note": 2},   # frog
	{"colour": Color("ff9eb5"), "note": 4},   # pig
	{"colour": Color("ffe14d"), "note": 7},   # chick
	{"colour": Color("b98258"), "note": 9},   # bear
]
var t := 0.0
var bubbles: Array[Dictionary] = []
var freed: Array[Dictionary] = []
var drops: Array[Dictionary] = []
var next_kind := 0
var players: Array[AudioStreamPlayer] = []
var next_player := 0
var old_mode: DisplayServer.WindowMode

func _ready() -> void:
	old_mode = DisplayServer.window_get_mode()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	for i in 6:
		var player := AudioStreamPlayer.new()
		add_child(player)
		players.append(player)
	for i in 5:
		_add_bubble(randf_range(220, 640), i)

func _exit_tree() -> void:
	DisplayServer.window_set_mode(old_mode)

func _add_bubble(y: float, lane := -1) -> void:
	if lane < 0:  # pick the emptiest of five columns
		var best := -INF
		for i in 5:
			var room := INF
			for b in bubbles:
				room = minf(room, Vector2(_lane_x(i), y).distance_to(Vector2(b.x, b.y)))
			if room > best:
				best = room
				lane = i
	bubbles.append({"x": _lane_x(lane), "y": y, "kind": next_kind % KINDS.size(), "phase": randf() * TAU, "speed": randf_range(35, 60)})
	next_kind += 1

func _lane_x(i: int) -> float:
	return 160.0 + i * 240.0

func _pos(b: Dictionary) -> Vector2:
	return Vector2(b.x + sin(t + b.phase) * 25.0, b.y)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		for b in bubbles:
			if _pos(b).distance_to(event.position) < RADIUS + 30.0:  # forgiving aim
				_pop(b)
				return
		_splash(event.position, Color.WHITE, 8)
		_beep(880.0, 880.0, 0.12)
	elif event is InputEventKey and event.pressed and not event.echo:
		var visible_ones := bubbles.filter(func(b): return b.y > 0.0 and b.y < H)
		if not visible_ones.is_empty():
			_pop(visible_ones.pick_random())

func _pop(b: Dictionary) -> void:
	var p := _pos(b)
	var kind: Dictionary = KINDS[b.kind]
	bubbles.erase(b)
	freed.append({"pos": p, "vel": Vector2(randf_range(-80, 80), -420), "kind": b.kind, "life": 2.5})
	_splash(p, Color.WHITE, 14)
	_splash(p, kind.colour, 14)
	var freq: float = 392.0 * pow(2.0, kind.note / 12.0)
	_beep(freq, freq * 1.5, 0.45)
	_add_bubble(H + RADIUS)

func _splash(at: Vector2, colour: Color, amount: int) -> void:
	for i in amount:
		drops.append({"pos": at, "vel": Vector2.from_angle(randf() * TAU) * randf_range(90, 320), "life": randf_range(0.4, 0.9), "colour": colour})

func _beep(from: float, to: float, length: float) -> void:
	var rate := 22050
	var data := PackedByteArray()
	data.resize(int(rate * length) * 2)
	var phase := 0.0
	for i in data.size() / 2:
		var k := float(i) / (data.size() / 2)
		phase += TAU * lerpf(from, to, k) / rate
		data.encode_s16(i * 2, int(sin(phase) * minf(k * 40.0, 1.0) * (1.0 - k) * 0.3 * 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	players[next_player].stream = wav
	players[next_player].play()
	next_player = (next_player + 1) % players.size()

func _process(delta: float) -> void:
	t += delta
	for b in bubbles:
		b.y -= b.speed * delta
		if b.y < -RADIUS:
			b.y = H + RADIUS
	for f in freed:
		f.vel.y += 600.0 * delta
		f.pos += f.vel * delta
		f.life -= delta
	freed = freed.filter(func(f): return f.life > 0.0)
	for d in drops:
		d.vel.y += 300.0 * delta
		d.pos += d.vel * delta
		d.life -= delta
	drops = drops.filter(func(d): return d.life > 0.0)
	queue_redraw()

func _draw() -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(W, 0), Vector2(W, H), Vector2(0, H)]),
		PackedColorArray([Color("6cc4ee"), Color("6cc4ee"), Color("d5f3ff"), Color("d5f3ff")]))
	draw_circle(Vector2(1150, 110), 60, Color("ffe14d"))
	for x in [120.0, 480.0, 860.0, 1200.0]:
		draw_circle(Vector2(x, 790), 190, Color("8fd46a"))
	for b in bubbles:
		var p := _pos(b)
		_animal(p, b.kind, 1.0)
		draw_circle(p, RADIUS, Color(1, 1, 1, 0.22))
		draw_arc(p, RADIUS, 0, TAU, 48, Color.WHITE, 4.0, true)
		draw_circle(p + Vector2(-42, -46), 13, Color(1, 1, 1, 0.9))
	for f in freed:
		_animal(f.pos, f.kind, 1.3)
	for d in drops:
		draw_circle(d.pos, 6.0, Color(d.colour, minf(d.life * 2.0, 1.0)))

func _animal(at: Vector2, kind: int, size: float) -> void:
	var colour: Color = KINDS[kind].colour
	var dark := Color("2a1c1c")
	draw_set_transform(at, 0.0, Vector2(size, size))
	match kind:
		0:  # cat ears
			for s in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([Vector2(48 * s, -12), Vector2(42 * s, -62), Vector2(8 * s, -44)]), colour)
		1:  # frog eye bumps
			for s in [-1.0, 1.0]:
				draw_circle(Vector2(24 * s, -38), 18, colour)
		2, 4:  # pig and bear ears
			for s in [-1.0, 1.0]:
				draw_circle(Vector2(36 * s, -36), 18, colour)
		3:  # chick tuft
			draw_circle(Vector2(0, -52), 10, colour)
	draw_circle(Vector2.ZERO, 50, colour)
	var eye_y := -38.0 if kind == 1 else -10.0
	for s in [-1.0, 1.0]:
		draw_circle(Vector2((24 if kind == 1 else 18) * s, eye_y), 7, dark)
	match kind:
		2:  # snout
			draw_circle(Vector2(0, 15), 18, Color("ff7a9c"))
			for s in [-1.0, 1.0]:
				draw_circle(Vector2(7 * s, 15), 4, dark)
		3:  # beak
			draw_colored_polygon(PackedVector2Array([Vector2(-16, 6), Vector2(16, 6), Vector2(0, 26)]), Color("ff8a2a"))
		4:  # muzzle
			draw_circle(Vector2(0, 18), 20, Color("e8c9a5"))
			draw_circle(Vector2(0, 10), 7, dark)
			draw_arc(Vector2(0, 18), 9, 0.3, PI - 0.3, 12, dark, 3.0, true)
		_:
			draw_arc(Vector2(0, 8), 18, 0.3, PI - 0.3, 16, dark, 4.0, true)
	draw_set_transform(Vector2.ZERO)
