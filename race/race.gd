class_name Race
extends Node3D
## One race: six horses from one church to the next, whichever way they like.

signal finished(place: int, time: float)
signal placed(place: int)

const FIELD: Array[Dictionary] = [
	{"who": "Dolly", "jacket": &"scarlet", "pad": &"white_navy", "coat": &"comet", "nerve": 0.95, "eye": 0.45, "early": 1.0, "barge": 0.5, "fit": 0.985},
	{"who": "Mouse", "jacket": &"bottle_green", "pad": &"sand", "coat": &"atlas", "nerve": 0.8, "eye": 0.9, "early": 0.2, "barge": 0.9, "fit": 0.965},
	{"who": "Stan", "jacket": &"country_tweed", "pad": &"navy_gold", "coat": &"juniper", "nerve": 0.25, "eye": 0.8, "early": 0.35, "barge": 0.1, "fit": 0.965},
	{"who": "Kevin", "jacket": &"burgundy", "pad": &"sky", "coat": &"juniper", "nerve": 0.7, "eye": 0.3, "early": 0.7, "barge": 0.7, "fit": 0.975},
	{"who": "Pickle", "jacket": &"black", "pad": &"white_navy", "coat": &"comet", "nerve": 0.5, "eye": 0.65, "early": 0.5, "barge": 0.3, "fit": 0.97},
]

var country := RaceCountry.new()
var ground: RaceGround
var player: RaceHorse
var horses: Array[RaceHorse] = []
var rivals: Array[RaceRival] = []
var clock := 0.0
var running := false
var place := 6
var over := false
var _alone := 0.0
var _sent := 0.0
var luck := 0
## Someone to ride for the player, in tests.
var stand_in: Callable
var _home: Array[RaceHorse] = []


func _ready() -> void:
	ground = RaceGround.new(country)
	add_child(ground)
	var was := HorseRoster.chosen
	for i in 6:
		var horse := RaceHorse.new()
		horse.country = country
		HorseRoster.chosen = HorseRoster.BRAMBLE if i == 0 else FIELD[i - 1].coat
		add_child(horse)
		if i > 0:
			horse.visual._model.dress(FIELD[i - 1].jacket, &"havana", FIELD[i - 1].pad)
		horses.append(horse)
		_lighten(horse, i > 0)
	HorseRoster.chosen = was
	player = horses[0]
	player.add_to_group(&"player_horse")
	add_child(RaceFx.new(self))
	if DisplayServer.get_name() != "headless":
		add_child(RaceSound.new(self))
	line_up()


func line_up() -> void:
	luck = randi() if luck == 0 else luck
	const DRAW: Array[float] = [-0.8, -3.0, 1.4, 3.6, -5.4, 6.0]
	rivals.clear()
	_home.clear()
	clock = 0.0
	running = false
	over = false
	for i in 6:
		horses[i].loose = false
		horses[i].visual._model.rider_visible = true
		horses[i].mount()
		horses[i].put(DRAW[i], 0.0 if i == 0 else [1.0, -0.6, 0.4, 0.8, -0.3][i - 1])
		if i > 0:
			rivals.append(RaceRival.new(horses[i], FIELD[i - 1], luck + i * 77))


func start() -> void:
	running = true
	for horse in horses:
		horse.going = true
		horse.speed = 6.0


func _physics_process(delta: float) -> void:
	if running:
		clock += delta
		_challenge(delta)
		for rival in rivals:
			rival.think(horses, player)
			if rival.horse.down > 0.0 and not rival.horse.loose and rival.horse.down < 1.0:
				_go_loose(rival.horse)
		if stand_in.is_valid():
			stand_in.call(player)
		elif not over:
			player.steer = Input.get_axis(&"steer_right", &"steer_left")
			player.drive = Input.get_axis(&"pace_down", &"pace_up")
			if Input.is_action_just_pressed(&"jump"):
				player.jump()
	for horse in horses:
		horse.step(delta)
	# The picture is black just then.
	if player.down > 0.0 and player.down < 0.75:
		player.mount()
	for horse in horses:
		_shelter(horse, delta)
	for i in 6:
		for j in range(i + 1, 6):
			RaceHorse.jostle(horses[i], horses[j])
	if running:
		_judge()


## Out in front alone is the dull place to be, so whoever is nearest comes up to her girths and has to be
## shaken off. A new one is sent when that one has had enough.
func _challenge(delta: float) -> void:
	_alone = 0.0 if place > 1 or over else _alone + delta
	if _alone < 0.3:
		for rival in rivals:
			rival.duel = false
		_sent = 0.0
		return
	_sent -= delta
	if _sent > 0.0:
		return
	_sent = 9.0
	var best: RaceRival = null
	for rival in rivals:
		if not rival.horse.loose and not rival.duel and (best == null or rival.horse.at.y > best.horse.at.y):
			best = rival
	for rival in rivals:
		rival.duel = rival == best


## Six horses at once: the others are drawn more simply, and their plaits not at all from a little way off.
func _lighten(horse: RaceHorse, other: bool) -> void:
	var light := ArenaSurround.light_picture
	for node: GeometryInstance3D in horse.visual.find_children("*", "GeometryInstance3D", true, false):
		node.lod_bias = (0.1 if light else 0.2) if other else (0.35 if light else 0.6)
		if other and node.name == &"Plaits":
			node.visibility_range_end = 6.0 if light else 10.0


## Tucked in close behind somebody the wind is theirs, and a horse likes company.
func _shelter(horse: RaceHorse, delta: float) -> void:
	var behind := 0.0
	for other in horses:
		var gap := other.at - horse.at
		if gap.y > 1.8 and gap.y < 9.0 and absf(gap.x) < 1.5:
			behind = 1.0
	horse.cover = move_toward(horse.cover, behind, delta * 2.0)


## The field in the order they pass the church: those in, then those still coming. Loose horses do not count.
func home() -> Array[RaceHorse]:
	var out := _home.duplicate()
	var coming := horses.filter(func(h: RaceHorse) -> bool: return not h.loose and not h in out)
	coming.sort_custom(func(a: RaceHorse, b: RaceHorse) -> bool: return a.at.y > b.at.y)
	out.append_array(coming)
	return out


func name_of(horse: RaceHorse) -> String:
	return "Bramble" if horse == player else str(FIELD[horses.find(horse) - 1].who)


## The horse gets up and carries on by itself.
func _go_loose(horse: RaceHorse) -> void:
	horse.loose = true
	horse.down = 0.01
	if not horse.visual.has_method(&"throw_rider"):
		horse.visual._model.rider_visible = false


func _judge() -> void:
	for horse in horses:
		if horse.at.y >= RaceCountry.FINISH and not horse in _home:
			if not horse.loose:
				_home.append(horse)
			if horse == player:
				over = true
				finished.emit(_home.size(), clock)
	for horse in horses:
		if horse.at.y > RaceCountry.FINISH:
			horse.drive = -1.0
			horse.spare = -minf((horse.at.y - RaceCountry.FINISH) * 0.09, 8.7)
			# Pulled up between the crowd and the church door, not all on one mark.
			var room := 1331.0 - horses.find(horse) * 2.2 - horse.at.y
			horse.speed = minf(horse.speed, sqrt(6.4 * maxf(room, 0.0)))
			if horse == player:
				horse.steer = clampf(-horse.way * 2.0, -1.0, 1.0)
	if over:
		return
	var now := 1
	for rival in rivals:
		if not rival.horse.loose and rival.horse.at.y > player.at.y:
			now += 1
	if now != place:
		place = now
		placed.emit(now)
