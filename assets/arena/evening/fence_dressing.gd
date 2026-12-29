class_name FenceDressing
extends RefCounted
## Planter boxes, tubs, clay pots, straw bales and flowers beside the fences of the evening ring.
## Everything shares one picture and is joined into one mesh, so the lot costs one draw call.
## The leaf and flower pictures are rendered from scanned plants (see assets/CREDITS.md).

## Squares of the dressing picture, four across and four down.
const HYDRANGEA_BLUE := Vector2i(0, 0)
const HYDRANGEA_PINK := Vector2i(1, 0)
const RED := Vector2i(2, 0)
const HYDRANGEA_WHITE := Vector2i(3, 0)
const DAISY := Vector2i(0, 1)
const GERANIUM := Vector2i(1, 1)
const BOX := Vector2i(2, 1)
const LEAVES := Vector2i(3, 1)
const CONIFER := Vector2i(0, 2) # one wide, two tall
const CLAY := Vector2i(1, 2)
const BOARDS := Vector2i(2, 2)
const TUB := Vector2i(3, 2)
const BOX_SOLID := Vector2i(1, 3)
const STRAW := Vector2i(2, 3)
const SOIL := Vector2i(3, 3)

var _tool := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()
var _at := Transform3D()


func _init() -> void:
	_rng.seed = 23
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


## What stands on one side of fence `number`; `side` is -1 or 1, `x` the reach of its wing.
## The four arrangements take turns round the course, and no two pots are turned alike.
func beside(place: Transform3D, side: float, x: float, number: int) -> void:
	_at = place * Transform3D(Basis(), Vector3(side * (x + 0.45), 0, -0.05))
	match (number - 1) % 4:
		0:
			_planter(Vector3(0, 0, 0.02), Vector3(1.0, 0.40, 0.44))
			_bush(Vector3(-0.22, 0.36, 0.04), Vector3(0.34, 0.42, 0.28), HYDRANGEA_BLUE, 8)
			_bush(Vector3(0.24, 0.36, 0.0), Vector3(0.32, 0.36, 0.26), HYDRANGEA_WHITE if number > 4 else HYDRANGEA_BLUE, 7)
			_tub(Vector3(side * 0.66, 0, -0.34), 0.25, 0.40)
			_conifer(Vector3(side * 0.66, 0.36, -0.34), 1.25)
		1:
			_tub(Vector3(side * 0.08, 0, -0.14), 0.34, 0.46)
			_standard(Vector3(side * 0.08, 0.42, -0.14), 0.78, 0.31)
			_bush(Vector3(side * 0.08, 0.40, -0.14), Vector3(0.34, 0.22, 0.34), LEAVES, 6)
			_pot(Vector3(-side * 0.30, 0, 0.26), 0.34)
			_bush(Vector3(-side * 0.30, 0.30, 0.26), Vector3(0.27, 0.36, 0.27), RED, 7)
			_pot(Vector3(side * 0.46, 0, 0.26), 0.28)
			_bush(Vector3(side * 0.46, 0.25, 0.26), Vector3(0.22, 0.26, 0.22), HYDRANGEA_PINK, 6)
		2:
			_bale(Transform3D(Basis(Vector3.UP, 0.07), Vector3.ZERO))
			_bale(Transform3D(Basis(Vector3.UP, -0.11), Vector3(side * 0.13, 0.40, -0.04)))
			_pot(Vector3(-side * 0.14, 0.80, -0.02), 0.27)
			_bush(Vector3(-side * 0.14, 1.03, -0.02), Vector3(0.24, 0.30, 0.24), HYDRANGEA_WHITE, 6)
			_tub(Vector3(side * 0.28, 0, 0.45), 0.22, 0.26)
			_bush(Vector3(side * 0.28, 0.22, 0.45), Vector3(0.30, 0.52, 0.24), GERANIUM, 7)
		3:
			_pot(Vector3(side * 0.12, 0, -0.18), 0.56)
			_conifer(Vector3(side * 0.12, 0.50, -0.18), 1.35)
			_bush(Vector3(side * 0.12, 0.50, -0.18), Vector3(0.30, 0.18, 0.30), DAISY, 6)
			_pot(Vector3(-side * 0.30, 0, 0.24), 0.36)
			_bush(Vector3(-side * 0.30, 0.31, 0.24), Vector3(0.29, 0.36, 0.29), DAISY, 7)
			_pot(Vector3(side * 0.44, 0, 0.28), 0.32)
			_bush(Vector3(side * 0.44, 0.28, 0.28), Vector3(0.26, 0.34, 0.26), RED if number > 6 else HYDRANGEA_PINK, 6)


## A planted corner of the ring.
func corner(at: Vector3) -> void:
	_at = Transform3D(Basis(), at)
	_planter(Vector3.ZERO, Vector3(1.55, 0.62, 1.55))
	_standard(Vector3(0, 0.55, 0), 0.70, 0.42)
	for i in 4:
		var out := Vector3(cos(i * PI / 2.0 + 0.7), 0, sin(i * PI / 2.0 + 0.7)) * 0.46
		_bush(out + Vector3(0, 0.56, 0), Vector3(0.40, 0.46, 0.40), HYDRANGEA_PINK if i % 2 else HYDRANGEA_WHITE, 7)


## One of the pair either side of the way in.
func gatepost(at: Vector3) -> void:
	_at = Transform3D(Basis(), at)
	_planter(Vector3.ZERO, Vector3(0.78, 0.62, 0.78))
	_conifer(Vector3(0, 0.56, 0), 1.6)
	_bush(Vector3(0, 0.56, 0), Vector3(0.40, 0.28, 0.40), HYDRANGEA_WHITE, 8)


func mesh() -> ArrayMesh:
	return _tool.commit()


func _uv(cell: Vector2i, u: float, v: float, tall := 1) -> Vector2:
	return Vector2(cell.x + clampf(u, 0.008, 0.992), cell.y + clampf(v, 0.008 / tall, 1.0 - 0.008 / tall) * tall) / 4.0


## Corners in order round the face. `shade` darkens, `thin` lets the sun through, `sway` moves in the breeze.
func _quad(points: Array, normals: Array, uvs: Array, shade: Array, thin := 0.0, sway: Array = [0.0, 0.0, 0.0, 0.0]) -> void:
	for k: int in [0, 1, 2, 0, 2, 3]:
		var s: float = shade[k]
		_tool.set_color(Color(s, s, s, thin))
		_tool.set_uv(uvs[k])
		_tool.set_uv2(Vector2(sway[k], 0))
		_tool.set_normal((_at.basis * (normals[k] as Vector3)).normalized())
		_tool.add_vertex(_at * (points[k] as Vector3))


## Leaf and flower pictures standing round `root`, each bent outward and lit as part of one round bush.
func _bush(root: Vector3, size: Vector3, cell: Vector2i, count: int) -> void:
	var heart := root + Vector3(0, size.y * 0.35, 0)
	for i in count:
		var angle := i * 2.39996 + _rng.randf() * 0.7
		var far := sqrt((i + 0.5) / count) if i > 0 else 0.0
		var out := Vector3(cos(angle), 0, sin(angle))
		var across := Vector3(-out.z, 0, out.x)
		var foot := root + Vector3(out.x * size.x, 0, out.z * size.z) * far * 0.45 + Vector3(0, -0.04, 0)
		var tall := size.y * _rng.randf_range(0.85, 1.12) * (1.1 - 0.3 * far)
		var half := maxf(size.x, size.z) * _rng.randf_range(0.62, 0.80)
		var lean := out * size.x * (0.10 + 0.42 * far)
		var flip := _rng.randf() < 0.5
		var bright := _rng.randf_range(0.90, 1.08)
		# Two halves, the upper one bent further out, so that no picture is seen as a flat board.
		var rows := [[foot - out * 0.03, 0.0], [foot + Vector3(0, tall * 0.56, 0) + lean * 0.35 + out * 0.05, 0.56], [foot + Vector3(0, tall, 0) + lean, 1.0]]
		for r in 2:
			var points: Array = []
			var uvs: Array = []
			var normals: Array = []
			var shade: Array = []
			var sway: Array = []
			for corner: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(-1, 1)]:
				var row: Array = rows[r + corner.y]
				var p: Vector3 = row[0] + across * corner.x * half
				var up: float = row[1]
				points.append(p)
				uvs.append(_uv(cell, 0.5 + (-0.5 if flip else 0.5) * corner.x, 1.0 - up))
				normals.append((p - heart) / Vector3(size.x, size.y, size.z) + Vector3(0, 0.55, 0))
				shade.append(bright * lerpf(0.55, 1.05, clampf(up * 1.3 + far * 0.25, 0.0, 1.0)))
				sway.append(up)
			_quad(points, normals, uvs, shade, 0.45, sway)


## A clipped box ball on a bare stem: a lumpy solid under a ragged coat of sprigs.
func _standard(at: Vector3, stem: float, radius: float) -> void:
	_turned(at, [Vector2(0.032, 0.0), Vector2(0.022, stem * 0.5), Vector2(0.026, stem + radius * 0.3)], TUB, 6, Vector3(0.55, 0.5, 0.45))
	var middle := at + Vector3(0, stem + radius * 0.82, 0)
	var lumps: Array = []
	for ring in 7:
		var row: Array = []
		for j in 10:
			row.append(radius * (_rng.randf_range(0.76, 0.92) if ring > 0 and ring < 6 else 0.84))
		lumps.append(row)
	for ring in 6:
		for j in 10:
			var points: Array = []
			var normals: Array = []
			var uvs: Array = []
			var shade: Array = []
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var row := ring + corner.y
				var lift := -cos(PI * row / 6.0)
				var a := TAU * (j + corner.x) / 10.0
				var dir := Vector3(cos(a) * sqrt(1.0 - lift * lift), lift, sin(a) * sqrt(1.0 - lift * lift))
				points.append(middle + dir * float(lumps[row][(j + corner.x) % 10]))
				normals.append(dir)
				uvs.append(_uv(BOX_SOLID, ((j % 3) + corner.x) / 3.0, ((ring % 3) + 1 - corner.y) / 3.0))
				shade.append(lerpf(0.55, 1.0, lift * 0.5 + 0.5))
			_quad(points, normals, uvs, shade, 0.2)
	for i in 30:
		var lift := 1.0 - 2.0 * (i + 0.5) / 30.0
		var a := i * 2.39996
		var out := Vector3(cos(a) * sqrt(1.0 - lift * lift), lift, sin(a) * sqrt(1.0 - lift * lift))
		var across := out.cross(Vector3.UP).normalized().rotated(out, _rng.randf_range(-1.2, 1.2))
		var up := across.cross(out)
		var centre := middle + out * radius * _rng.randf_range(0.88, 0.99)
		var half := radius * _rng.randf_range(0.38, 0.50)
		var points: Array = []
		var normals: Array = []
		var uvs: Array = []
		var shade: Array = []
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var p := centre + (across * corner.x + up * corner.y) * half
			points.append(p)
			normals.append((p - middle).normalized() + out)
			uvs.append(_uv(BOX, corner.x * 0.5 + 0.5, 0.5 - corner.y * 0.5))
			shade.append(lerpf(0.62, 1.1, lift * 0.5 + 0.5))
		_quad(points, normals, uvs, shade, 0.4)


## A slim conifer: the same tree pictured three ways round its trunk.
func _conifer(at: Vector3, tall: float) -> void:
	var turn := _rng.randf() * PI
	var half := tall * 0.25
	for i in 3:
		var a := turn + i * PI / 3.0
		var across := Vector3(cos(a), 0, sin(a))
		var points: Array = []
		var normals: Array = []
		var uvs: Array = []
		var shade: Array = []
		var sway: Array = []
		for corner: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			points.append(at + across * corner.x * half + Vector3(0, corner.y * tall - 0.03, 0))
			normals.append(across * corner.x + Vector3(0, 0.5, 0) + across.cross(Vector3.UP) * 0.35)
			uvs.append(_uv(CONIFER, corner.x * 0.5 + 0.5, 1.0 - corner.y, 2))
			shade.append(lerpf(0.8, 1.12, corner.y))
			sway.append(corner.y * 0.6)
		_quad(points, normals, uvs, shade, 0.3, sway)


## Turned on a lathe round `at`; `outline` is radius and height from the foot up.
func _turned(at: Vector3, outline: Array, cell: Vector2i, sides := 9, tint := Vector3.ONE) -> void:
	var height: float = outline[-1].y - outline[0].y
	var spin := _rng.randf() * TAU
	for i in outline.size() - 1:
		var low: Vector2 = outline[i]
		var high: Vector2 = outline[i + 1]
		var lean := Vector2(high.y - low.y, low.x - high.x).normalized()
		for j in sides:
			var points: Array = []
			var normals: Array = []
			var uvs: Array = []
			var shade: Array = []
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var a := spin + TAU * (j + corner.x) / sides
				var p := high if corner.y else low
				points.append(at + Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
				normals.append(Vector3(cos(a) * lean.x, lean.y, sin(a) * lean.x))
				uvs.append(_uv(cell, float(j + corner.x) / sides, 1.0 - (p.y - outline[0].y) / height))
				shade.append(lerpf(0.72, 1.0, clampf((p.y - outline[0].y) / height * 2.5, 0.0, 1.0)))
			for k: int in [0, 1, 2, 0, 2, 3]:
				_tool.set_color(Color(shade[k] * tint.x, shade[k] * tint.y, shade[k] * tint.z, 0.0))
				_tool.set_uv(uvs[k])
				_tool.set_uv2(Vector2.ZERO)
				_tool.set_normal((_at.basis * (normals[k] as Vector3)).normalized())
				_tool.add_vertex(_at * (points[k] as Vector3))


func _earth(at: Vector3, radius: float) -> void:
	for j in 8:
		var a := TAU * j / 8.0
		var b := TAU * (j + 1) / 8.0
		var points: Array = [at, at + Vector3(cos(a), 0, sin(a)) * radius, at + Vector3(cos(b), 0, sin(b)) * radius, at]
		var uvs: Array = [_uv(SOIL, 0.5, 0.5), _uv(SOIL, 0.5 + cos(a) * 0.5, 0.5 + sin(a) * 0.5), _uv(SOIL, 0.5 + cos(b) * 0.5, 0.5 + sin(b) * 0.5), _uv(SOIL, 0.5, 0.5)]
		_quad(points, [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], uvs, [1.0, 0.8, 0.8, 1.0])


## A weathered clay pot, `tall` metres high.
func _pot(at: Vector3, tall: float) -> void:
	var r := tall * 0.52
	_turned(at, [Vector2(r * 0.66, 0.0), Vector2(r * 0.93, tall * 0.78), Vector2(r * 1.10, tall * 0.80), Vector2(r * 1.10, tall), Vector2(r * 0.95, tall), Vector2(r * 0.92, tall * 0.90)], CLAY)
	_earth(at + Vector3(0, tall * 0.92, 0), r * 0.93)


## Half a barrel.
func _tub(at: Vector3, radius: float, tall: float) -> void:
	_turned(at, [Vector2(radius * 0.84, 0.0), Vector2(radius * 0.98, tall * 0.35), Vector2(radius, tall), Vector2(radius * 0.90, tall), Vector2(radius * 0.88, tall * 0.86)], TUB, 10)
	_earth(at + Vector3(0, tall * 0.88, 0), radius * 0.89)


## A box of weathered boards on short feet, with a capping piece round the rim.
func _planter(at: Vector3, size: Vector3) -> void:
	var h := size / 2.0
	_box(Transform3D(Basis(), at + Vector3(0, 0.04, 0)), Vector3(size.x, size.y - 0.08, size.z), BOARDS, 0.95)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_box(Transform3D(Basis(), at + Vector3(x * (h.x - 0.02), 0, z * (h.z - 0.02))), Vector3(0.075, size.y, 0.075), BOARDS, 0.72)
	for z: float in [-1.0, 1.0]:
		_box(Transform3D(Basis(), at + Vector3(0, size.y - 0.045, z * (h.z - 0.005))), Vector3(size.x + 0.03, 0.04, 0.07), BOARDS, 1.15)
	for x: float in [-1.0, 1.0]:
		_box(Transform3D(Basis(), at + Vector3(x * (h.x - 0.005), size.y - 0.045, 0)), Vector3(0.07, 0.038, size.z + 0.03), BOARDS, 1.15)
	_quad([at + Vector3(-h.x, size.y - 0.07, -h.z), at + Vector3(h.x, size.y - 0.07, -h.z), at + Vector3(h.x, size.y - 0.07, h.z), at + Vector3(-h.x, size.y - 0.07, h.z)],
			[Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], [_uv(SOIL, 0, 0), _uv(SOIL, 1, 0), _uv(SOIL, 1, 1), _uv(SOIL, 0, 1)], [0.8, 0.8, 0.8, 0.8])


## `place` sits at the middle of the underside.
func _box(place: Transform3D, size: Vector3, cell: Vector2i, bright: float) -> void:
	var h := size / 2.0
	for face: Array in [[Vector3.RIGHT, Vector3.UP, Vector3.BACK, h.x, h.y, h.z], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD, h.x, h.y, h.z], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT, h.z, h.y, h.x], [Vector3.BACK, Vector3.UP, Vector3.LEFT, h.z, h.y, h.x], [Vector3.RIGHT, Vector3.FORWARD, Vector3.UP, h.x, h.z, h.y]]:
		var points: Array = []
		var uvs: Array = []
		var normal: Vector3 = place.basis * (face[2] as Vector3)
		var shade: Array = []
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			points.append(place * (face[0] * c.x * face[3] + face[1] * c.y * face[4] + face[2] * face[5] + Vector3(0, h.y, 0)))
			uvs.append(_uv(cell, 0.5 + c.x * minf(float(face[3]), 0.5), 0.5 - c.y * minf(float(face[4]), 0.5)))
			shade.append(bright * (0.82 if c.y < 0.0 and face[1] == Vector3.UP else 1.0))
		_quad(points, [normal, normal, normal, normal], uvs, shade)


## A straw bale a metre long: rounded off, swelling a little between its two strings.
func _bale(place: Transform3D) -> void:
	# Stations along the length: x, and how full the section is there.
	var along := [[-0.50, 0.86], [-0.46, 0.99], [-0.30, 1.03], [-0.22, 0.95], [-0.14, 1.03], [0.0, 1.05], [0.14, 1.03], [0.22, 0.95], [0.30, 1.03], [0.46, 0.99], [0.50, 0.86]]
	var section := [Vector2(-0.20, 0.0), Vector2(0.20, 0.0), Vector2(0.245, 0.045), Vector2(0.245, 0.355), Vector2(0.20, 0.40), Vector2(-0.20, 0.40), Vector2(-0.245, 0.355), Vector2(-0.245, 0.045)]
	var rough := func(i: int, k: int) -> Vector3:
		var s: Vector2 = section[k % 8]
		var full: float = along[i][1]
		var jog := sin(i * 12.9 + (k % 8) * 4.1 + place.origin.y * 9.0) * 0.008
		return place * Vector3(along[i][0], 0.20 + (s.y - 0.20) * full + jog, s.x * full + jog)
	for i in along.size() - 1:
		for k in 8:
			var points: Array = [rough.call(i, k), rough.call(i + 1, k), rough.call(i + 1, k + 1), rough.call(i, k + 1)]
			var mid: Vector2 = (section[k] + section[(k + 1) % 8]) / 2.0 - Vector2(0, 0.20)
			var normal := place.basis * Vector3(0, mid.y / 0.20, mid.x / 0.245).normalized()
			var u0: float = 0.04 + 0.55 * absf(along[i][0]) * 2.0
			var u1: float = 0.04 + 0.55 * absf(along[i + 1][0]) * 2.0
			var v0 := 0.1 + 0.2 * (k % 4)
			var string: bool = absf(absf(along[i][0] + along[i + 1][0]) / 2.0 - 0.22) < 0.05
			var bright := 0.62 if string else (0.80 if k == 0 else 1.0)
			_quad(points, [normal, normal, normal, normal], [_uv(STRAW, u0, v0), _uv(STRAW, u1, v0), _uv(STRAW, u1, v0 + 0.2), _uv(STRAW, u0, v0 + 0.2)], [bright, bright, bright, bright])
	for end: int in [0, along.size() - 1]:
		var normal := place.basis * (Vector3.LEFT if end == 0 else Vector3.RIGHT)
		var centre: Vector3 = place * Vector3(along[end][0] * 1.015, 0.20, 0)
		for k in 8:
			var a: Vector2 = section[k]
			var b: Vector2 = section[(k + 1) % 8]
			_quad([centre, rough.call(end, k), rough.call(end, k + 1), centre], [normal, normal, normal, normal],
					[_uv(STRAW, 0.3, 0.5), _uv(STRAW, 0.3 + a.x, 0.5 + a.y - 0.2), _uv(STRAW, 0.3 + b.x, 0.5 + b.y - 0.2), _uv(STRAW, 0.3, 0.5)], [0.9, 0.85, 0.85, 0.9])
