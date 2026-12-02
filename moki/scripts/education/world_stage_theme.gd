@tool
class_name WorldStageTheme
extends Resource
## Aspecto del escenario de un mundo (pantalla de selección de lecciones).
## Solo presentación: las estaciones, su orden y su estado salen de
## WorldDefinition y EducationProgress.
##
## Los estilos vacíos usan las piezas de madera provisionales de las escenas.
## Para usar arte pintado basta con asignar aquí un StyleBoxTexture (o cambiar
## las escenas de fondo y decoración) sin tocar código.

## Texto del letrero (vacío = título del mundo).
@export var title: String = ""
## Icono pequeño junto al título del letrero (opcional).
@export var sign_icon: Texture2D
## Frase de bienvenida de Moki.
@export_multiline var greeting: String = ""

@export_group("Escenario")
## Fondo a pantalla completa (escena con un Control raíz).
@export var backdrop: PackedScene
## Decoración dentro del área 16:9, detrás de las estaciones.
@export var decorations: PackedScene
## Centro de cada estación en proporción del área 16:9 (0-1), en orden de nivel.
## Si faltan posiciones se reparten en una fila.
@export var station_positions: PackedVector2Array = []
## Color de la letra o símbolo principal de cada estación, en orden de nivel.
@export var station_colors: PackedColorArray = []

@export_group("Estilos")
@export var sign_style: StyleBox
@export var board_style: StyleBox
@export var station_back_style: StyleBox
@export var station_base_style: StyleBox
@export var plaque_style: StyleBox


func station_position(index: int, count: int) -> Vector2:
	if index < station_positions.size():
		return station_positions[index]
	return Vector2((index + 0.5) / maxf(1.0, count), 0.5)


func station_color(index: int) -> Color:
	if index < station_colors.size():
		return station_colors[index]
	return Color(0.604, 0.42, 0.271)
