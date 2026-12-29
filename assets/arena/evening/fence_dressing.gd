class_name FenceDressing
extends RefCounted
## Potted conifers beside the fences of the evening ring.
## Everything shares one picture and is joined into one mesh, so the lot costs one draw call.
## The leaf and flower pictures are rendered from scanned plants (see assets/CREDITS.md).

## Squares of the dressing picture, four across and four down.
const CONIFER := Vector2i(0, 2) # one wide, two tall
const CLAY := Vector2i(1, 2)
const SOIL := Vector2i(3, 3)

var _tool := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()
var _at := Transform3D()


func _init() -> void:
	_rng.seed = 23
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


## The shrub on one side of a fence; `side` is -1 or 1, `x` the reach of its wing. No two are the same height.
func beside(place: Transform3D, side: float, x: float) -> void:
	_at = place * Transform3D(Basis(), Vector3(side * (x + 0.45), 0, -0.05))
	var tall := _rng.randf_range(0.34, 0.42)
	_pot(Vector3.ZERO, tall)
	_conifer(Vector3(0, tall - 0.05, 0), _rng.randf_range(0.95, 1.3))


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
## A clipped box ball on a bare stem: a lumpy solid under a ragged coat of sprigs.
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
## A box of weathered boards on short feet, with a capping piece round the rim.
## `place` sits at the middle of the underside.
## A straw bale a metre long: rounded off, swelling a little between its two strings.
