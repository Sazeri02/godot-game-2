class_name Race
extends Node3D
## One race: six horses from one church to the next, whichever way they like.

signal finished(place: int, time: float)
signal placed(place: int)

const FIELD: Array[Dictionary] = [
	{"who": "Dolly", "coat": &"comet", "nerve": 0.95, "eye": 0.45, "early": 1.0, "barge": 0.5, "fit": 0.985},
	{"who": "Mouse", "coat": &"atlas", "nerve": 0.8, "eye": 0.9, "early": 0.2, "barge": 0.9, "fit": 0.965},
	{"who": "Stan", "coat": &"juniper", "nerve": 0.25, "eye": 0.8, "early": 0.35, "barge": 0.1, "fit": 0.965},
	{"who": "Kevin", "coat": &"juniper", "nerve": 0.7, "eye": 0.3, "early": 0.7, "barge": 0.7, "fit": 0.975},
	{"who": "Pickle", "coat": &"comet", "nerve": 0.5, "eye": 0.65, "early": 0.5, "barge": 0.3, "fit": 0.97},
]

var country := RaceCountry.new()
var player: RaceHorse
var horses: Array[RaceHorse] = []
var rivals: Array[RaceRival] = []
var clock := 0.0
var running := false
var place := 6
var over := false
var luck := 0
## Someone to ride for the player, in tests.
var stand_in: Callable
var _home: Array[RaceHorse] = []


func _ready() -> void:
	add_child(RaceGround.new(country))
	var was := HorseRoster.chosen
	for i in 6:
		var horse := RaceHorse.new()
		horse.country = country
		HorseRoster.chosen = HorseRoster.BRAMBLE if i == 0 else FIELD[i - 1].coat
		add_child(horse)
		horses.append(horse)
	HorseRoster.chosen = was
	player = horses[0]
	player.add_to_group(&"player_horse")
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
	for horse in horses:
		_shelter(horse, delta)
	for i in 6:
		for j in range(i + 1, 6):
			RaceHorse.jostle(horses[i], horses[j])
	if running:
		_judge()


## Tucked in close behind somebody the wind is theirs, and a horse likes company.
func _shelter(horse: RaceHorse, delta: float) -> void:
	var behind := 0.0
	for other in horses:
		var gap := other.at - horse.at
		if gap.y > 1.8 and gap.y < 9.0 and absf(gap.x) < 1.5:
			behind = 1.0
	horse.cover = move_toward(horse.cover, behind, delta * 2.0)


## The horse gets up and carries on by itself.
func _go_loose(horse: RaceHorse) -> void:
	horse.loose = true
	horse.down = 0.01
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
