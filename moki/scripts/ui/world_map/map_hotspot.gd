class_name MapHotspot
extends Control
## Zona tocable transparente sobre una ilustración (p. ej. el mapa de mundos).
## No dibuja nada propio: recorta su región de la ilustración y la hace
## "saltar" con un brillo suave al tocarla. El toque se reconoce dentro de la
## elipse inscrita en el rectángulo (las islas del mapa son redondeadas).
##
## Requisito: el padre del hotspot debe cubrir exactamente la ilustración, de
## modo que las anclas (0-1) del hotspot sean también su región en la textura.

signal activated

const SOFT_CROP: Shader = preload("res://assets/ui/shaders/soft_crop.gdshader")
const PRESS_DURATION: float = 0.1
const RELEASE_DURATION: float = 0.25
const GLOW_ALPHA: float = 0.45

## Cuánto crece la zona al mantenerla pulsada.
@export var press_scale: float = 1.06
@export var glow_color: Color = Color(1.0, 0.95, 0.8)
## Ancho del borde difuminado del recorte (proporción del radio).
@export_range(0.0, 1.0) var feather: float = 0.35

var _lift: TextureRect
var _glow: TextureRect
var _material: ShaderMaterial
var _held: bool = false
var _tween: Tween
## El recorte se ve siempre (zona bloqueada), no solo durante la animación.
var _lift_always_visible: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_lift = TextureRect.new()
	_lift.name = "Lift"
	_lift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lift.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lift.stretch_mode = TextureRect.STRETCH_SCALE
	_lift.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lift.visible = false
	_material = ShaderMaterial.new()
	_material.shader = SOFT_CROP
	_material.set_shader_parameter("feather", feather)
	_lift.material = _material
	add_child(_lift)
	move_child(_lift, 0)

	_glow = TextureRect.new()
	_glow.name = "Glow"
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glow.texture = make_glow_texture()
	_glow.modulate = Color(glow_color, 0.0)
	add_child(_glow)
	move_child(_glow, 1)

	resized.connect(_update_pivots)
	_update_pivots()


## Asigna la ilustración de fondo; recorta la región que cubre este hotspot.
func set_illustration(texture: Texture2D) -> void:
	if texture == null:
		return
	var region := Rect2(anchor_left, anchor_top, anchor_right - anchor_left, anchor_bottom - anchor_top)
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = Rect2(region.position * texture.get_size(), region.size * texture.get_size())
	_lift.texture = atlas
	_material.set_shader_parameter("region", Vector4(region.position.x, region.position.y, region.size.x, region.size.y))


## Toque dentro de la elipse inscrita (no en las esquinas del rectángulo).
func _has_point(point: Vector2) -> bool:
	if size.x <= 0.0 or size.y <= 0.0:
		return false
	var half: Vector2 = size / 2.0
	return ((point - half) / half).length_squared() <= 1.0


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_set_held(true)
		accept_event()
	elif _held:
		_set_held(false)
		accept_event()
		if _has_point(button.position):
			_on_activated()


## Qué ocurre al soltar dentro. Las subclases pueden cambiarlo.
func _on_activated() -> void:
	activated.emit()


## Recorte apagado y siempre visible (zona bloqueada) o solo al animar.
func _set_dimmed(dimmed: bool, amount: float = 0.6) -> void:
	_lift_always_visible = dimmed
	_material.set_shader_parameter("dim", amount if dimmed else 0.0)
	_lift.visible = dimmed


## Animación de "no se puede": la región recortada se sacude un poco.
func _shake(offset: float = 10.0) -> void:
	_restart_tween()
	_lift.visible = true
	# Primero vuelve a su tamaño (la pulsación pudo dejarla crecida).
	_tween.set_parallel(true)
	_tween.tween_property(_lift, "scale", Vector2.ONE, PRESS_DURATION)
	_tween.tween_property(_glow, "modulate:a", 0.0, PRESS_DURATION)
	_tween.set_parallel(false)
	for step: float in [offset, -offset, offset * 0.6, -offset * 0.6, 0.0]:
		_tween.tween_property(_lift, "position:x", step, 0.06)
	_tween.tween_callback(_finish_animation)


func _set_held(held: bool) -> void:
	_held = held
	z_index = 1 if held else 0
	_restart_tween()
	_tween.set_parallel(true)
	if held:
		_lift.visible = true
		_tween.tween_property(_lift, "scale", Vector2.ONE * press_scale, PRESS_DURATION)
		_tween.tween_property(_glow, "modulate:a", GLOW_ALPHA, PRESS_DURATION)
	else:
		_tween.tween_property(_lift, "scale", Vector2.ONE, RELEASE_DURATION) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_glow, "modulate:a", 0.0, RELEASE_DURATION)
		_tween.chain().tween_callback(_finish_animation)


func _restart_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_lift.position = Vector2.ZERO
	_tween = create_tween()


func _finish_animation() -> void:
	_lift.position = Vector2.ZERO
	_lift.visible = _lift_always_visible or _held


func _update_pivots() -> void:
	_lift.pivot_offset = size / 2.0
	_glow.pivot_offset = size / 2.0


## Brillo radial suave (blanco, se tiñe con modulate).
static func make_glow_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	return texture
