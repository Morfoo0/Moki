@tool
class_name ForestBackdrop
extends Control
## Fondo PROVISIONAL de bosque dibujado con formas (sin PNG): cielo cálido,
## copas lejanas, colinas y pradera. Se sustituirá por una ilustración pintada
## (WorldStageTheme.backdrop). Ocupa toda la pantalla y no recibe toques.

@export var sky_top: Color = Color(0.98, 0.94, 0.84)
@export var sky_bottom: Color = Color(0.94, 0.91, 0.78)
@export var far_trees: Color = Color(0.7, 0.75, 0.56)
@export var hills: Color = Color(0.77, 0.8, 0.58)
@export var meadow_top: Color = Color(0.82, 0.84, 0.61)
@export var meadow_bottom: Color = Color(0.72, 0.77, 0.51)
## Altura del horizonte en proporción del alto.
@export_range(0.2, 0.8) var horizon: float = 0.42


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var horizon_y: float = h * horizon
	StageDraw.gradient_rect(self, Rect2(0.0, 0.0, w, horizon_y + 60.0), sky_top, sky_bottom)
	_draw_clouds(w, h)
	# Copas lejanas: círculos solapados (semilla fija: siempre igual).
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var x: float = -30.0
	while x < w + 60.0:
		var radius: float = rng.randf_range(34.0, 64.0)
		draw_circle(Vector2(x, horizon_y - radius * 0.3), radius, far_trees.lightened(rng.randf_range(0.0, 0.08)))
		x += radius * 0.95
	StageDraw.ellipse(self, Vector2(w * 0.22, horizon_y + 46.0), Vector2(w * 0.36, 70.0), hills)
	StageDraw.ellipse(self, Vector2(w * 0.78, horizon_y + 40.0), Vector2(w * 0.42, 78.0), hills.darkened(0.03))
	StageDraw.gradient_rect(self, Rect2(0.0, horizon_y + 44.0, w, h - horizon_y - 44.0), meadow_top, meadow_bottom)


func _draw_clouds(w: float, h: float) -> void:
	var cloud := Color(1.0, 0.98, 0.93, 0.85)
	for center: Vector2 in [Vector2(0.3, 0.12), Vector2(0.72, 0.09), Vector2(0.9, 0.2)]:
		var c := Vector2(center.x * w, center.y * h)
		StageDraw.ellipse(self, c, Vector2(70.0, 20.0), cloud)
		draw_circle(c + Vector2(-22.0, -12.0), 24.0, cloud)
		draw_circle(c + Vector2(18.0, -18.0), 30.0, cloud)
