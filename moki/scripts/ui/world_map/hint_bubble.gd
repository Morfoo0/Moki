class_name HintBubble
extends PanelContainer
## Globo breve con un mensaje (p. ej. por qué un mundo está cerrado).
## Aparece sobre un punto, sin salirse de su contenedor, y se oculta solo.

const SHOW_DURATION: float = 0.18
const HOLD_DURATION: float = 2.6
const HIDE_DURATION: float = 0.3
## Separación mínima con los bordes del contenedor.
const MARGIN: float = 12.0

@onready var _label: Label = $Label

var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Muestra el texto con la punta inferior centrada en "point" (coordenadas del padre).
func show_message(text: String, point: Vector2) -> void:
	_label.text = text
	reset_size()
	size = get_combined_minimum_size()
	pivot_offset = Vector2(size.x / 2.0, size.y)
	var area: Vector2 = (get_parent() as Control).size if get_parent() is Control else get_viewport_rect().size
	var target := Vector2(point.x - size.x / 2.0, point.y - size.y)
	target.x = clampf(target.x, MARGIN, maxf(MARGIN, area.x - size.x - MARGIN))
	target.y = clampf(target.y, MARGIN, maxf(MARGIN, area.y - size.y - MARGIN))
	position = target

	if _tween != null and _tween.is_valid():
		_tween.kill()
	visible = true
	modulate.a = 0.0
	scale = Vector2.ONE * 0.85
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 1.0, SHOW_DURATION)
	_tween.tween_property(self, "scale", Vector2.ONE, SHOW_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_interval(HOLD_DURATION)
	_tween.chain().tween_property(self, "modulate:a", 0.0, HIDE_DURATION)
	_tween.chain().tween_callback(hide)
