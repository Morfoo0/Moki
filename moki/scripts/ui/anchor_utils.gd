class_name AnchorUtils
extends RefCounted
## Coloca Controls de tamaño fijo en puntos proporcionales (0-1) de su padre,
## de modo que sigan al padre cuando cambia de tamaño.


## "point" es el centro del control (o su centro superior si centered_y es false).
static func place(control: Control, point: Vector2, child_size: Vector2, centered_y: bool = true) -> void:
	control.anchor_left = point.x
	control.anchor_right = point.x
	control.anchor_top = point.y
	control.anchor_bottom = point.y
	var top: float = -child_size.y / 2.0 if centered_y else 0.0
	control.offset_left = -child_size.x / 2.0
	control.offset_right = child_size.x / 2.0
	control.offset_top = top
	control.offset_bottom = top + child_size.y
