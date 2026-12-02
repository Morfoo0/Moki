@tool
class_name ForestDecorations
extends Control
## Decoración PROVISIONAL del bosque, dibujada con formas: dos árboles que
## enmarcan la escena, arbustos y flores. Va dentro del área 16:9, detrás de
## las estaciones, y evita la zona de Moki, el tablero y el botón de regreso.
## Las posiciones son proporciones (0-1) del área.

@export var leaves: Color = Color(0.56, 0.66, 0.39)
@export var trunk: Color = Color(0.58, 0.42, 0.28)
@export var bush_color: Color = Color(0.6, 0.7, 0.43)
@export var flower_colors: PackedColorArray = [Color(1, 0.98, 0.93), Color(0.95, 0.66, 0.6), Color(0.98, 0.84, 0.45)]
## Pies de los árboles (x, y) y su altura en proporción del alto.
@export var trees: Array[Vector3] = [Vector3(0.03, 0.62, 0.75), Vector3(0.975, 0.6, 0.72)]
@export var bushes: PackedVector2Array = [Vector2(0.21, 0.64), Vector2(0.405, 0.63), Vector2(0.6, 0.63), Vector2(0.79, 0.64)]
@export var flowers: PackedVector2Array = [
	Vector2(0.24, 0.8), Vector2(0.27, 0.86), Vector2(0.73, 0.79), Vector2(0.76, 0.85),
	Vector2(0.71, 0.92), Vector2(0.06, 0.66), Vector2(0.95, 0.68), Vector2(0.3, 0.95)]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	for bush_foot: Vector2 in bushes:
		StageDraw.bush(self, bush_foot * size, 70.0, bush_color)
	for tree_data: Vector3 in trees:
		StageDraw.tree(self, Vector2(tree_data.x, tree_data.y) * size, tree_data.z * size.y, leaves, trunk)
	var index: int = 0
	for flower_point: Vector2 in flowers:
		var color: Color = flower_colors[index % flower_colors.size()] if not flower_colors.is_empty() else Color.WHITE
		StageDraw.flower(self, flower_point * size, 6.0, color)
		index += 1
