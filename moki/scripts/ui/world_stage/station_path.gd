@tool
class_name StationPath
extends Control
## Sendero PROVISIONAL que une las estaciones: banda de tierra ondulada a la
## altura de sus bases, con piedras, y un ramal hacia abajo (hacia Moki y el
## tablero). Se dibuja con formas; no recibe toques.

## Altura del sendero en proporción del alto (bajo las bases de las estaciones).
@export_range(0.0, 1.0) var path_y: float = 0.7:
	set(value):
		path_y = value
		queue_redraw()
@export var amplitude: float = 14.0:
	set(value):
		amplitude = value
		queue_redraw()
@export var width: float = 70.0:
	set(value):
		width = value
		queue_redraw()
## Posición horizontal (0-1) del ramal hacia abajo; negativo = sin ramal.
@export var branch_x: float = 0.5:
	set(value):
		branch_x = value
		queue_redraw()
@export var soil: Color = Color(0.93, 0.86, 0.7)
@export var edge: Color = Color(0.84, 0.75, 0.58)
@export var stone: Color = Color(0.86, 0.8, 0.68)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var main := PackedVector2Array()
	var steps: int = 40
	for index: int in steps + 1:
		var x: float = lerpf(-20.0, size.x + 20.0, float(index) / steps)
		main.append(Vector2(x, size.y * path_y + sin(x / size.x * TAU * 2.0) * amplitude))
	var branch := PackedVector2Array()
	if branch_x >= 0.0:
		var start := Vector2(size.x * branch_x, size.y * path_y)
		for index: int in 11:
			var t: float = index / 10.0
			branch.append(start + Vector2(sin(t * PI) * 40.0, (size.y - start.y + 20.0) * t))
	for points: PackedVector2Array in [main, branch]:
		if points.size() < 2:
			continue
		_band(points, width + 8.0, edge)
	for points: PackedVector2Array in [main, branch]:
		if points.size() < 2:
			continue
		_band(points, width, soil)
		_stones(points)


## Banda gruesa con extremos y uniones redondeados.
func _band(points: PackedVector2Array, band_width: float, color: Color) -> void:
	draw_polyline(points, color, band_width, true)
	for point: Vector2 in points:
		draw_circle(point, band_width / 2.0, color)


func _stones(points: PackedVector2Array) -> void:
	var spacing: float = 64.0
	var travelled: float = spacing / 2.0
	var side: float = 1.0
	for index: int in points.size() - 1:
		var a: Vector2 = points[index]
		var b: Vector2 = points[index + 1]
		var length: float = a.distance_to(b)
		while travelled < length:
			var p: Vector2 = a.lerp(b, travelled / length)
			var normal: Vector2 = (b - a).normalized().orthogonal()
			var c: Vector2 = p + normal * side * width * 0.16
			StageDraw.ellipse(self, c, Vector2(15.0, 8.0), stone)
			StageDraw.ellipse_outline(self, c, Vector2(15.0, 8.0), StageDraw.INK, 1.5)
			side = -side
			travelled += spacing
		travelled -= length
