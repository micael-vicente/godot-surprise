extends Node2D
## "A Little Sky For You": catch falling stars and they build a heart in the sky.
## Everything is drawn and synthesised in code, so there are no asset files.

# ---- Make it yours ---------------------------------------------------------
const HER_NAME := ""  # e.g. "Ana". Leave empty to skip the name.
const NOTES := [      # one appears after every 3 stars
	"I made you a little sky.",
	"Every star in it is a reason I like you.",
	"(There are a lot more than these.)",
	"Keep going, you're almost there...",
]
const FINALE := "Merry Christmas. I love you."
# ----------------------------------------------------------------------------

enum State { TITLE, PLAYING, FINALE }

const W := 1280.0
const H := 720.0
const GROUND := 640.0
const TOTAL := 16
const GOLD := Color(1.0, 0.86, 0.45)

var state := State.TITLE
var t := 0.0
var state_time := 0.0
var fox_x := W / 2
var fox_target := W / 2
var facing := 1.0
var caught := 0
var spawn_wait := 0.5
var note := ""
var note_time := 0.0
var falling: Array[Dictionary] = []
var flying: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var sky: Array[Vector3] = []   # x, y, twinkle phase
var snow: Array[Vector3] = []  # x, y, size
var slots: Array[Vector2] = []
var lit: Array[bool] = []
var rocket_wait := 0.0
var players: Array[AudioStreamPlayer] = []
var next_player := 0
var font: Font

func _ready() -> void:
	font = ThemeDB.fallback_font
	for i in 160:
		sky.append(Vector3(randf() * W, randf() * GROUND, randf() * TAU))
	for i in 90:
		snow.append(Vector3(randf() * W, randf() * H, randf_range(1.0, 3.0)))
	# stars evenly spaced along a heart curve, starting at the top dip
	var curve := Curve2D.new()
	for i in 201:
		var a := TAU * i / 200.0
		var p := Vector2(16.0 * pow(sin(a), 3), -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a)))
		curve.add_point(Vector2(W / 2, 240) + p * 11.0)
	for i in TOTAL:
		slots.append(curve.sample_baked(curve.get_baked_length() * i / TOTAL))
		lit.append(false)
	for i in 6:
		var player := AudioStreamPlayer.new()
		add_child(player)
		players.append(player)

func _start() -> void:
	state = State.PLAYING
	state_time = 0.0
	caught = 0
	spawn_wait = 0.5
	note = "Move with the mouse or arrow keys. Catch the stars."
	note_time = 4.0
	falling.clear()
	flying.clear()
	sparks.clear()
	lit.fill(false)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		fox_target = event.position.x
	var pressed: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER])
	if pressed and (state == State.TITLE or (state == State.FINALE and state_time > 6.0)):
		_start()

func _process(delta: float) -> void:
	t += delta
	state_time += delta
	note_time -= delta
	_move_fox(delta)
	for i in snow.size():
		var s := snow[i]
		s.y += s.z * 14.0 * delta
		s.x += sin(t + i) * 8.0 * delta
		if s.y > H:
			s.y = -4.0
			s.x = randf() * W
		snow[i] = s
	if state == State.PLAYING:
		_play(delta)
	elif state == State.FINALE:
		rocket_wait -= delta
		if rocket_wait <= 0.0:
			rocket_wait = randf_range(0.5, 1.1)
			var colour: Color = [GOLD, Color(1, 0.5, 0.65), Color(0.55, 0.85, 1), Color(0.65, 1, 0.7)].pick_random()
			var side := randf_range(80, 330)
			_burst(Vector2(side if randf() < 0.5 else W - side, randf_range(90, 380)), colour, 46, 210.0)
	_update_flying(delta)
	for s in sparks:
		s.life -= delta
		s.vel.y += 60.0 * delta
		s.pos += s.vel * delta
	sparks = sparks.filter(func(s): return s.life > 0.0)
	queue_redraw()

func _move_fox(delta: float) -> void:
	var axis := Input.get_axis("ui_left", "ui_right")
	if axis != 0.0:
		fox_target = fox_x + axis * 120.0
	fox_target = clampf(fox_target, 50.0, W - 50.0)
	var before := fox_x
	fox_x = move_toward(fox_x, fox_target, 620.0 * delta)
	if absf(fox_x - before) > 0.5:
		facing = signf(fox_x - before)

func _basket() -> Vector2:
	return Vector2(fox_x + facing * 46.0, GROUND - 40.0)

func _play(delta: float) -> void:
	spawn_wait -= delta
	if spawn_wait <= 0.0 and caught + falling.size() < TOTAL:
		spawn_wait = randf_range(0.7, 1.2)
		# never far from the last one, so every star is reachable
		var last: float = falling.back().pos.x if not falling.is_empty() else fox_x
		var x := clampf(last + randf_range(-320, 320), 90.0, W - 90.0)
		falling.append({"pos": Vector2(x, -20), "speed": randf_range(150, 200), "phase": randf() * TAU})
	for s in falling.duplicate():
		s.pos.y += s.speed * delta
		if s.pos.distance_to(_basket()) < 52.0:
			falling.erase(s)
			_catch(s.pos)
		elif s.pos.y > GROUND:
			# a missed star just puffs; another one will come. No way to lose.
			falling.erase(s)
			_burst(s.pos, Color(0.8, 0.9, 1.0), 8, 60.0)

func _catch(from: Vector2) -> void:
	flying.append({"from": from, "slot": caught, "k": 0.0})
	caught += 1
	var scale_steps := [0, 2, 4, 7, 9]
	var step: int = scale_steps[(caught - 1) % 5] + 12 * ((caught - 1) / 5)
	_chime(440.0 * pow(2.0, step / 12.0), 0.7)
	_burst(from, GOLD, 16, 120.0)
	if caught % 3 == 0 and caught / 3 <= NOTES.size():
		note = NOTES[caught / 3 - 1]
		note_time = 4.0

func _update_flying(delta: float) -> void:
	for f in flying.duplicate():
		f.k += delta / 0.9
		if f.k >= 1.0:
			flying.erase(f)
			lit[f.slot] = true
			_burst(slots[f.slot], GOLD, 10, 70.0)
	if state == State.PLAYING and not lit.has(false):
		state = State.FINALE
		state_time = 0.0
		note_time = 0.0
		for i in 6:
			get_tree().create_timer(i * 0.22).timeout.connect(_chime.bind(440.0 * pow(2.0, [0, 4, 7, 12, 16, 19][i] / 12.0), 2.0))

func _burst(at: Vector2, colour: Color, amount: int, power: float) -> void:
	for i in amount:
		var v := Vector2.from_angle(randf() * TAU) * randf_range(0.3, 1.0) * power
		sparks.append({"pos": at, "vel": v, "life": randf_range(0.6, 1.5), "colour": colour})

func _chime(freq: float, length: float) -> void:
	var rate := 22050
	var data := PackedByteArray()
	data.resize(int(rate * length) * 2)
	for i in data.size() / 2:
		var s := float(i) / rate
		var env := minf(s * 200.0, 1.0) * exp(-s * 5.0 / length)
		var v := (sin(TAU * freq * s) + 0.3 * sin(TAU * freq * 2.0 * s)) * env * 0.22
		data.encode_s16(i * 2, int(v * 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	var player := players[next_player]
	next_player = (next_player + 1) % players.size()
	player.stream = wav
	player.play()

# ---- Drawing ---------------------------------------------------------------

func _draw() -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(W, 0), Vector2(W, H), Vector2(0, H)]),
		PackedColorArray([Color("0a0d24"), Color("0a0d24"), Color("2b2458"), Color("2b2458")]))
	for s in sky:
		draw_circle(Vector2(s.x, s.y), 1.2, Color(1, 1, 1, 0.25 + 0.2 * sin(t * 1.5 + s.z)))
	draw_circle(Vector2(1130, 110), 46, Color("f4efd8"))
	draw_circle(Vector2(1150, 98), 42, Color("10132d"))
	_draw_hill(590, 34, 0.006, Color("39406e"))
	_draw_hill(GROUND, 14, 0.011, Color("dfe8fb"))
	for x in [110.0, 215.0, 1080.0, 1190.0]:
		_draw_tree(x)
	_draw_heart()
	for s in falling:
		for i in 5:
			draw_circle(s.pos - Vector2(0, 14 + i * 9), 4.0 - i * 0.6, Color(GOLD, 0.3 - i * 0.05))
		_draw_star(s.pos, 17.0, sin(t * 3.0 + s.phase) * 0.3)
	for f in flying:
		var k: float = ease(f.k, -2.0)
		_draw_star(f.from.lerp(slots[f.slot], k), lerpf(17.0, 10.0, k), t * 8.0)
	_draw_fox()
	for s in sparks:
		draw_circle(s.pos, 2.4, Color(s.colour, minf(s.life, 1.0)))
	for s in snow:
		draw_circle(Vector2(s.x, s.y), s.z, Color(1, 1, 1, 0.55))
	_draw_words()

func _draw_hill(base: float, height: float, freq: float, colour: Color) -> void:
	var points := PackedVector2Array()
	for x in range(0, int(W) + 41, 40):
		points.append(Vector2(x, base + sin(x * freq) * height))
	points.append(Vector2(W + 40, H))
	points.append(Vector2(0, H))
	draw_colored_polygon(points, colour)

func _draw_tree(x: float) -> void:
	var base := GROUND + sin(x * 0.011) * 14.0 + 8.0
	draw_rect(Rect2(x - 7, base - 22, 14, 24), Color("5a3b32"))
	for i in 3:
		var y := base - 20 - i * 34
		var half := 52.0 - i * 12
		draw_colored_polygon(PackedVector2Array([Vector2(x - half, y), Vector2(x, y - 56), Vector2(x + half, y)]), Color("1f5a4c"))
	for i in 7:
		var p := Vector2(x + sin(i * 2.4) * (30 - i * 3), base - 32 - i * 15)
		draw_circle(p, 3.5, Color.from_hsv(fposmod(i * 0.17, 1.0), 0.6, 1.0, 0.7 + 0.3 * sin(t * 4 + i + x)))
	_draw_star(Vector2(x, base - 146), 9.0, 0.0)

func _draw_star(at: Vector2, r: float, spin: float) -> void:
	draw_circle(at, r * 1.9, Color(GOLD, 0.12))
	var points := PackedVector2Array()
	for i in 10:
		var a := spin - PI / 2 + i * PI / 5
		points.append(at + Vector2.from_angle(a) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(points, GOLD)

func _draw_heart() -> void:
	if state == State.TITLE:
		return
	var done := state == State.FINALE
	var grow := clampf(state_time / 2.5, 0.0, 1.0) if done else 0.0
	var beat := 1.0 + (0.04 * pow(maxf(sin(t * 4.0), 0.0), 3.0) if done else 0.0)
	var centre := Vector2(W / 2, 240)
	var points: Array[Vector2] = []
	for p in slots:
		points.append(centre + (p - centre) * beat)
	if done:
		draw_colored_polygon(PackedVector2Array(points), Color(1.0, 0.35, 0.55, 0.28 * grow))
	for i in TOTAL:
		var j := (i + 1) % TOTAL
		if lit[i] and lit[j]:
			draw_line(points[i], points[j], Color(GOLD, 0.45), 2.0, true)
	for i in TOTAL:
		if lit[i]:
			_draw_star(points[i], 10.0 + sin(t * 3.0 + i) * 1.2, 0.0)
		else:
			draw_arc(points[i], 4.0, 0, TAU, 12, Color(1, 1, 1, 0.3), 1.0)

func _draw_fox() -> void:
	var f := facing
	var o := Vector2(fox_x, GROUND - 6 + sin(t * 3.0) * 1.5)
	var orange := Color("e8793a")
	var cream := Color("fff3e0")
	var at := func(x: float, y: float) -> Vector2: return o + Vector2(x * f, y)
	var shape := func(list: Array, colour: Color) -> void:
		var points := PackedVector2Array()
		for p in list:
			points.append(at.call(p[0], p[1]))
		draw_colored_polygon(points, colour)
	shape.call([[-22, -12], [-58, -40], [-72, -22], [-58, -4], [-30, 2]], orange)  # tail
	shape.call([[-72, -22], [-58, -40], [-55, -26]], cream)
	shape.call([[-26, 4], [-18, -34], [14, -34], [22, 4]], orange)                  # body
	shape.call([[-4, 4], [2, -26], [16, 4]], cream)
	shape.call([[-10, -62], [-6, -90], [8, -68]], orange)                           # ears
	shape.call([[10, -68], [26, -88], [28, -58]], orange)
	draw_circle(at.call(8, -48), 24, orange)
	shape.call([[-10, -42], [40, -40], [10, -24]], cream)                           # muzzle
	draw_circle(at.call(39, -40), 4, Color("2a1c1c"))
	draw_circle(at.call(16, -52), 3.5, Color("2a1c1c"))
	shape.call([[-20, -62], [14, -92], [26, -68]], Color("c8303c"))                 # hat
	draw_line(at.call(-18, -62), at.call(27, -67), cream, 7.0, true)
	draw_circle(at.call(-20, -62), 7, cream)
	var b := _basket()
	draw_arc(b, 22, PI, TAU, 16, Color("8a5a33"), 4.0, true)
	draw_colored_polygon(PackedVector2Array([b + Vector2(-26, 0), b + Vector2(26, 0), b + Vector2(17, 26), b + Vector2(-17, 26)]), Color("a9713f"))
	draw_line(b + Vector2(-26, 0), b + Vector2(26, 0), Color("c9925a"), 6.0)

func _text(words: String, y: float, size: int, alpha := 1.0, colour := Color.WHITE) -> void:
	var at := Vector2(0, y)
	draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_CENTER, W, size, 8, Color(0.04, 0.05, 0.14, alpha * 0.8))
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_CENTER, W, size, Color(colour, alpha))

func _draw_words() -> void:
	match state:
		State.TITLE:
			_text("A Little Sky For You" if HER_NAME.is_empty() else "A Little Sky For " + HER_NAME, 260, 64, 1.0, GOLD)
			_text("Click to begin  (sound on)", 340, 28, 0.6 + 0.4 * sin(t * 3.0))
		State.PLAYING:
			if note_time > 0.0:
				_text(note, 70, 30, clampf(note_time, 0.0, 1.0))
			_text("%d / %d" % [caught, TOTAL], 700, 22, 0.9, Color("2b2458"))
		State.FINALE:
			var a := clampf(state_time - 1.5, 0.0, 1.0)
			if not HER_NAME.is_empty():
				_text(HER_NAME + ",", 465, 34, a)
			_text(FINALE, 515, 46, a, GOLD)
			if state_time > 6.0:
				_text("click to play again", 700, 20, 0.8, Color("2b2458"))
