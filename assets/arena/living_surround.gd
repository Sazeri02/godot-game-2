@tool
class_name LivingSurround
extends ArenaSurround
## A venue whose people follow the round: they clap where a fence was jumped, hush before the next, and the nearest are
## figures rather than pictures.

const PEOPLE := DIR + "evening/"
const WARM_GUESTS: Array[int] = [0, 2, 4, 6, 7, 8, 9]
const WARM_SEATED: Array[int] = [0, 2, 4, 6, 7, 8, 11, 13, 15, 16, 17]
const WARM_STANDING: Array[int] = [19, 20, 22, 23, 24, 25, 26]
var _watching: Array[ShaderMaterial] = []
## In winter, only those who dressed for it.
var _winter := false
var _now := 0.0
var _hush := 0.0
var _deck: Array[int] = []
var _dealt := [-1, -1, -1]
var _last := 0
var _near: NearGuests
var _horse: Node3D
var _round: Node
var _under: MeshInstance3D


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_now += delta
	_find_ride()
	var near := 0.0
	var where := Vector2.ZERO
	if is_instance_valid(_horse):
		where = Vector2(_horse.global_position.x, _horse.global_position.z)
		near = float(_horse.get("strides_to_takeoff") < 4.0)
		if _under:
			_under.visible = true
			_under.global_transform = Transform3D(Basis(Vector3.UP, _horse.global_rotation.y), Vector3(where.x, 0.02, where.y))
			_under.set_instance_shader_parameter("high", _horse.global_position.y)
	_hush = move_toward(_hush, near, delta * (2.2 if near > _hush else 1.1))
	for material in _watching:
		material.set_shader_parameter("now", _now)
		material.set_shader_parameter("horse", where)
		material.set_shader_parameter("hush", _hush)


## Where no sun falls the horse still darkens the ground it stands over. Call once; it finds the horse itself.
func _ground_the_horse() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.7, 3.1)
	var m := ShaderMaterial.new()
	m.shader = load(DIR + "under_horse.gdshader")
	m.render_priority = 2
	_under = MeshInstance3D.new()
	_under.mesh = quad
	_under.material_override = m
	_under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_under.visible = false
	add_child(_under)


func _on_finished(result: Dictionary) -> void:
	if result.get("eliminated", false):
		_wave(_horse.global_position, 0, 0.4)
	elif result.get("clear", false):
		_wave(_horse.global_position, 2, 1.0)
	else:
		_wave(_horse.global_position, 0, 1.0)


func _find_ride() -> void:
	if not is_instance_valid(_horse):
		_horse = get_tree().get_first_node_in_group(&"player_horse") as Node3D
		if _horse:
			_horse.connect(&"jump_finished", _on_jump)
			_horse.connect(&"rail_knocked", func(_fence: Node3D) -> void: _wave(_horse.global_position, 1, 0.9))
			_horse.connect(&"refused", func(_fence: Node3D, _why: StringName) -> void: _wave(_horse.global_position, 1, 0.7))
	if not is_instance_valid(_round):
		_round = get_tree().get_first_node_in_group(&"round_state")
		if _round:
			_round.connect(&"round_finished", _on_finished)


func _on_jump(jump: Dictionary) -> void:
	if jump.get("rail_down", false):
		return
	var perfect: bool = jump.get("quality", &"") == &"perfect"
	_wave(_horse.global_position, 0, 1.0 if perfect else 0.55)


## Something happened at `at`: those nearest answer first. 0 claps, 1 groans, 2 is everybody up.
func _wave(at: Vector3, kind: int, strength: float) -> void:
	for material in _watching:
		material.set_shader_parameter("before", material.get_shader_parameter("event"))
		material.set_shader_parameter("event", Vector4(at.x, at.z, _now, kind + clampf(strength, 0.0, 0.99)))


## The crowd here answers each fence by itself; ArenaLife's even mood only lifts the background.
func set_crowd(clapping: float, _cheering: float) -> void:
	for material in _watching:
		material.set_shader_parameter("murmur", minf(clapping, 0.25))


## The row nearest the ring, which also has figures. `from` is one seat, the blocks run along x or z; the rows behind are
## in `spots` and `picks` already.
func _front_row(from: Vector3, facing: float, blocks: Array, light: Dictionary, spots: Array, picks: Array[Color], look: Dictionary) -> void:
	var seats: Array = []
	var guests: Array[Color] = []
	for block: Array in blocks:
		_fill(block[0], block[1], 0.86, func(along: float) -> void:
			seats.append(_stood(from + (Vector3(0, 0, along) if from.x != 0.0 else Vector3(along, 0, 0)), facing + _rng.randf_range(-0.12, 0.12)))
			guests.append(_guest(false)))
	_with_figures(seats, guests, light, spots, picks, look)


## Draws `spots` as pictures and, in front of them, `seats` as pictures or figures, whichever is near enough.
func _with_figures(seats: Array, guests: Array[Color], light: Dictionary, spots: Array, picks: Array[Color], look: Dictionary) -> void:
	var first := spots.size()
	for i in seats.size():
		spots.append(seats[i])
		picks.append(NearGuests.picture(guests[i]))
	var pictures := _people_live(spots, picks, look)
	_watching.append(_near.add(seats, guests, pictures, first, light))


## Dealt like cards, so that the same face does not turn up twice within a few seats.
func _guest(stands: bool) -> Color:
	var who := -1
	while who < 0:
		if _deck.is_empty():
			for i in Guests.KINDS:
				_deck.insert(_rng.randi_range(0, i), i)
			for i in 3: # whoever was dealt last does not come first
				if _deck.back() in _dealt:
					_deck.push_front(_deck.pop_back())
		who = _deck.pop_back()
		if (who == Guests.ON_FOOT and not stands) or (_winter and who not in WARM_GUESTS):
			who = -1
	_dealt = [who, _dealt[0], _dealt[1]]
	return Color(who, _rng.randf(), _rng.randf_range(0.9, 1.08), float(stands))


## People come in twos and fours and leave gaps between.
func _fill(from: float, to: float, full: float, put: Callable) -> void:
	var at := from + 0.3
	while at < to:
		var together := _rng.randi_range(1, 5)
		if _rng.randf() < full:
			for i in together:
				if at < to:
					put.call(at + _rng.randf_range(-0.05, 0.05))
				at += 0.60
			at += 0.12
		else:
			at += 0.60 * _rng.randi_range(1, 2)


## `facing` turns the instance's +Z, the way this person looks when nothing is happening.
func _stood(at: Vector3, facing: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, facing).scaled(Vector3.ONE * _rng.randf_range(0.95, 1.06)), at)


func _person(first: int, kinds: int, bright: float) -> Color:
	var warm := WARM_SEATED if first == 0 else WARM_STANDING
	if _winter:
		kinds = warm.size()
	_last = (_last + _rng.randi_range(1, kinds - 1)) % kinds
	return Color(warm[_last] if _winter else first + _last, _rng.randf(), bright * _rng.randf_range(0.88, 1.1), 0)


func _people_live(spots: Array, picks: Array[Color], look: Dictionary) -> MultiMesh:
	var material := ShaderMaterial.new()
	material.shader = load(PEOPLE + "people_live.gdshader")
	material.set_shader_parameter("sheet", load(PEOPLE + "crowd.webp"))
	material.set_shader_parameter("dye", load(PEOPLE + "crowd_dye.webp"))
	material.set_shader_parameter("event", Vector4(0, 0, -99, 0))
	material.set_shader_parameter("before", Vector4(0, 0, -99, 0))
	for key: String in look:
		material.set_shader_parameter(key, look[key])
	_watching.append(material)
	var node := _scatter(_card(), spots, material, picks)
	node.extra_cull_margin = 2.0
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return node.multimesh
