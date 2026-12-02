@tool
class_name StageDraw
extends RefCounted
## Primitivas de dibujo compartidas por las piezas provisionales del escenario
## (fondo, sendero, decoración). Se llaman desde _draw() del CanvasItem.

## Contorno café translúcido: da un aire de dibujo a mano.
const INK: Color = Color(0.45, 0.32, 0.2, 0.28)


static func ellipse(item: CanvasItem, center: Vector2, radii: Vector2, color: Color) -> void:
	if radii.y <= 0.0:
		return
	item.draw_set_transform(center, 0.0, Vector2(radii.x / radii.y, 1.0))
	item.draw_circle(Vector2.ZERO, radii.y, color)
	item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func ellipse_outline(item: CanvasItem, center: Vector2, radii: Vector2, color: Color, width: float) -> void:
	if radii.y <= 0.0:
		return
	var points := PackedVector2Array()
	for index: int in 33:
		var angle: float = TAU * index / 32.0
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	item.draw_polyline(points, color, width, true)


## Rectángulo con degradado vertical.
static func gradient_rect(item: CanvasItem, rect: Rect2, top: Color, bottom: Color) -> void:
	var points := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
		Vector2(rect.position.x, rect.end.y)])
	item.draw_polygon(points, PackedColorArray([top, top, bottom, bottom]))


## Árbol redondeado: tronco y copa de círculos en dos tonos.
static func tree(item: CanvasItem, foot: Vector2, height: float, leaves: Color, trunk: Color) -> void:
	var trunk_width: float = height * 0.13
	var trunk_rect := Rect2(foot.x - trunk_width / 2.0, foot.y - height * 0.55, trunk_width, height * 0.55)
	item.draw_rect(trunk_rect, trunk)
	item.draw_rect(trunk_rect, INK, false, 2.0)
	var crown := Vector2(foot.x, foot.y - height * 0.68)
	var radius: float = height * 0.3
	var dark: Color = leaves.darkened(0.12)
	for offset: Vector2 in [Vector2(-0.7, 0.25), Vector2(0.7, 0.25), Vector2(0.0, 0.3)]:
		item.draw_circle(crown + offset * radius, radius * 0.75, dark)
	for offset: Vector2 in [Vector2(-0.45, -0.2), Vector2(0.45, -0.2), Vector2(0.0, -0.55), Vector2(0.0, 0.05)]:
		item.draw_circle(crown + offset * radius, radius * 0.72, leaves)
	item.draw_arc(crown + Vector2(0.0, -0.55) * radius, radius * 0.72, PI * 1.1, PI * 1.9, 12, INK, 2.0, true)


static func bush(item: CanvasItem, foot: Vector2, width: float, color: Color) -> void:
	var r: float = width * 0.28
	for offset: Vector2 in [Vector2(-0.6, -0.4), Vector2(0.6, -0.4), Vector2(0.0, -0.75)]:
		item.draw_circle(foot + offset * r * 1.2, r, color)
	ellipse(item, foot + Vector2(0.0, -r * 0.4), Vector2(width * 0.5, r * 0.7), color.darkened(0.05))


## Flor sencilla: cinco pétalos y centro.
static func flower(item: CanvasItem, center: Vector2, radius: float, petals: Color) -> void:
	var core := Color(0.96, 0.78, 0.3)
	for index: int in 5:
		var angle: float = -PI / 2.0 + TAU * index / 5.0
		item.draw_circle(center + Vector2(cos(angle), sin(angle)) * radius, radius * 0.75, petals)
	item.draw_circle(center, radius * 0.55, core)
