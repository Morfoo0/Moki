@tool
class_name ProgressDots
extends Control
## Fila de puntos (o estrellas) de progreso sobre una píldora crema.
## Los rellenos marcan lo conseguido. No recibe toques.

@export_range(0, 20) var total: int = 5:
	set(value):
		total = value
		queue_redraw()
@export_range(0, 20) var filled: int = 0:
	set(value):
		filled = value
		queue_redraw()
@export var fill_color: Color = Color(0.93, 0.68, 0.24):
	set(value):
		fill_color = value
		queue_redraw()
@export var empty_color: Color = Color(1, 0.957, 0.878):
	set(value):
		empty_color = value
		queue_redraw()
@export var outline_color: Color = Color(0.478, 0.318, 0.192):
	set(value):
		outline_color = value
		queue_redraw()
@export var pill_color: Color = Color(1, 0.957, 0.878, 0.92):
	set(value):
		pill_color = value
		queue_redraw()
## Dibuja estrellas en lugar de puntos.
@export var star_shape: bool = false:
	set(value):
		star_shape = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if total <= 0:
		return
	var radius: float = size.y / 2.0
	# Píldora: rectángulo con extremos redondos.
	draw_rect(Rect2(radius, 0.0, maxf(0.0, size.x - size.y), size.y), pill_color)
	draw_circle(Vector2(radius, radius), radius, pill_color)
	draw_circle(Vector2(size.x - radius, radius), radius, pill_color)
	var dot: float = size.y * 0.28
	var step: float = (size.x - size.y) / maxf(1.0, total - 1)
	for index: int in total:
		var center := Vector2(radius + step * index, radius)
		if total == 1:
			center.x = size.x / 2.0
		var fill: Color = fill_color if index < filled else empty_color
		var line_width: float = maxf(1.5, dot * 0.25)
		if star_shape:
			var star: PackedVector2Array = _star_points(center, dot * 1.35, dot * 0.6)
			draw_colored_polygon(star, fill)
			star.append(star[0])
			draw_polyline(star, outline_color, line_width, true)
		else:
			draw_circle(center, dot, fill)
			draw_arc(center, dot, 0.0, TAU, 24, outline_color, line_width, true)


static func _star_points(center: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index: int in 10:
		var radius: float = outer if index % 2 == 0 else inner
		var angle: float = -PI / 2.0 + index * PI / 5.0
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points
