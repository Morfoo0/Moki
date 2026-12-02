class_name LessonStation
extends Control
## Estación de una lección en el escenario de un mundo: placa con el número,
## letra o símbolo principal (del ContentBank real), un dibujo de una palabra
## de la lección si existe, estrellas y candado.
##
## Estados (LevelStatus): bloqueada (apagada, candado; se sacude al tocarla),
## disponible (brillo que respira), en progreso (brillo + cinta) y completada
## (estrellas). No decide nada: emite selected / locked_tapped.

signal selected(level: LevelDefinition)
signal locked_tapped(level: LevelDefinition)

const PRESS_SCALE: float = 0.93
const HOVER_SCALE: float = 1.04
const PRESS_TIME: float = 0.08
const RELEASE_TIME: float = 0.22
const LOCKED_TINT: Color = Color(0.86, 0.82, 0.76)
const LOCKED_LETTER: Color = Color(0.62, 0.55, 0.48)
const GLOW_COLOR: Color = Color(1.0, 0.93, 0.7)
## Espacio libre a los lados de la letra al ajustar su tamaño.
const LETTER_MARGIN: float = 44.0
## Tamaño relativo de un símbolo de varios caracteres (deja sitio al objeto).
const MULTI_SYMBOL_SCALE: float = 0.68
## Figura de la estación: proporción de rectángulo y óvalo, tamaño y margen.
const SHAPE_ASPECT: float = 1.6
const SHAPE_SCALE: float = 0.8
const SHAPE_MARGIN: float = 0.12

var level: LevelDefinition
var state: LevelStatus.State = LevelStatus.State.LOCKED

var _held: bool = false
var _body_tween: Tween
var _glow_tween: Tween
## Tamaño de la letra definido en la escena (antes de ajustarlo al símbolo).
var _letter_font_size: int = 0
## Figura dibujada (solo si la estación la usa; se crea al necesitarla).
var _shape: ShapeDrawing

@onready var _glow: TextureRect = $Glow
@onready var _body: Control = $Body
@onready var _back: Panel = $Body/Back
@onready var _base: Panel = $Body/Base
@onready var _plaque: PanelContainer = $Body/Plaque
@onready var _number: Label = $Body/Plaque/Number
@onready var _letter: Label = $Body/Letter
@onready var _prop: TextureRect = $Body/Prop
@onready var _ribbon: Control = $Body/Ribbon
@onready var _stars: ProgressDots = $Body/Stars
@onready var _lock: Control = $Body/Lock


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_letter_font_size = _letter.get_theme_font_size("font_size")
	_glow.texture = MapHotspot.make_glow_texture()
	_glow.modulate = Color(GLOW_COLOR, 0.0)
	resized.connect(_update_pivots)
	_update_pivots()
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))


func setup(definition: LevelDefinition, number: int, color: Color, stage_theme: WorldStageTheme) -> void:
	level = definition
	state = LevelStatus.of(level)
	var locked: bool = state == LevelStatus.State.LOCKED
	var bank := level.content as ContentBank
	var index: int = number - 1
	_number.text = str(number)
	var symbol: String = bank.station_symbol() if bank != null else str(number)
	var shape: int = bank.station_shape() if bank != null else -1
	if stage_theme != null:
		symbol = stage_theme.station_symbol(index, symbol)
		shape = stage_theme.station_shape(index, shape)
	var tint: Color = LOCKED_LETTER if locked else color
	_letter.text = symbol
	_fit_letter()
	_letter.add_theme_color_override("font_color", tint)
	_show_shape(shape if symbol.is_empty() else -1, tint)
	var themed_prop: Texture2D = stage_theme.station_prop(index) if stage_theme != null else null
	_prop.texture = themed_prop if themed_prop != null else _prop_texture(bank)
	_prop.modulate.a = 0.45 if locked else 1.0
	_body.modulate = LOCKED_TINT if locked else Color.WHITE
	_lock.visible = locked
	_ribbon.visible = state == LevelStatus.State.IN_PROGRESS
	_stars.visible = not locked
	_stars.total = LevelStatus.MAX_STARS
	_stars.filled = LevelStatus.stars(level)
	_apply_styles(stage_theme)
	if state == LevelStatus.State.AVAILABLE or state == LevelStatus.State.IN_PROGRESS:
		_breathe()


## Celebración al volver de terminar esta lección: salto y estrellas que aparecen.
func celebrate() -> void:
	_restart_body_tween()
	_body_tween.tween_property(_body, "scale", Vector2.ONE * 1.12, 0.18).set_trans(Tween.TRANS_SINE)
	_body_tween.tween_property(_body, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_stars.scale = Vector2.ONE * 0.3
	var stars_tween: Tween = create_tween()
	stars_tween.tween_interval(0.2)
	stars_tween.tween_property(_stars, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_held = true
		_scale_body(PRESS_SCALE, PRESS_TIME)
		accept_event()
	elif _held:
		_held = false
		accept_event()
		_scale_body(1.0, RELEASE_TIME)
		if Rect2(Vector2.ZERO, size).has_point(button.position):
			_activate()


func _activate() -> void:
	if level == null:
		return
	if state == LevelStatus.State.LOCKED:
		_shake()
		locked_tapped.emit(level)
	else:
		selected.emit(level)


func _on_hover(inside: bool) -> void:
	if _held or state == LevelStatus.State.LOCKED:
		return
	_scale_body(HOVER_SCALE if inside else 1.0, RELEASE_TIME)


func _scale_body(target: float, duration: float) -> void:
	_restart_body_tween()
	_body_tween.tween_property(_body, "scale", Vector2.ONE * target, duration) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _shake() -> void:
	_restart_body_tween()
	for step: float in [10.0, -10.0, 6.0, -6.0, 0.0]:
		_body_tween.tween_property(_body, "position:x", step, 0.06)


func _restart_body_tween() -> void:
	if _body_tween != null and _body_tween.is_valid():
		_body_tween.kill()
	_body.position.x = 0.0
	_body_tween = create_tween()


## Brillo suave en bucle: "aquí puedes jugar".
func _breathe() -> void:
	if _glow_tween != null and _glow_tween.is_valid():
		_glow_tween.kill()
	_glow_tween = create_tween().set_loops()
	_glow_tween.tween_property(_glow, "modulate:a", 0.6, 1.1).set_trans(Tween.TRANS_SINE)
	_glow_tween.tween_property(_glow, "modulate:a", 0.15, 1.1).set_trans(Tween.TRANS_SINE)


func _apply_styles(stage_theme: WorldStageTheme) -> void:
	if stage_theme == null:
		return
	if stage_theme.station_back_style != null:
		_back.add_theme_stylebox_override("panel", stage_theme.station_back_style)
	if stage_theme.station_base_style != null:
		_base.add_theme_stylebox_override("panel", stage_theme.station_base_style)
	if stage_theme.plaque_style != null:
		_plaque.add_theme_stylebox_override("panel", stage_theme.plaque_style)


func _update_pivots() -> void:
	# El cuerpo se escala desde la base (como si se apoyara en el suelo).
	_body.pivot_offset = Vector2(size.x / 2.0, size.y)
	_stars.pivot_offset = _stars.size / 2.0


## Figura dibujada en lugar de la letra (Mundo de Figuras). -1 = ninguna.
## Ocupa el área de la letra y reutiliza la geometría de las actividades.
func _show_shape(shape: int, tint: Color) -> void:
	if shape < 0:
		if _shape != null:
			_shape.visible = false
		return
	if _shape == null:
		_shape = ShapeDrawing.new()
		_shape.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(_shape)
		_body.move_child(_shape, _letter.get_index() + 1)
	_shape.position = Vector2(_letter.offset_left, _letter.offset_top)
	_shape.size = Vector2(_letter.offset_right - _letter.offset_left, _letter.offset_bottom - _letter.offset_top)
	var aspect: float = SHAPE_ASPECT if shape == ShapeGeometry.Shape.RECTANGLE or shape == ShapeGeometry.Shape.OVAL else 1.0
	_shape.setup(CardData.shape_card(shape, tint, 0, aspect, 0.0, SHAPE_SCALE), SHAPE_MARGIN)
	_shape.visible = true


## Un símbolo de varios caracteres (p. ej. "9 10") se achica para caber en la
## tabla y sube para no quedar tapado por el objeto de la estación.
func _fit_letter() -> void:
	var font_size: int = _letter_font_size
	var several: bool = _letter.text.length() > 1
	if several:
		var font: Font = _letter.get_theme_font("font")
		var width: float = font.get_string_size(_letter.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		# Ancho de diseño (offsets de la escena): en setup() aún no hay layout.
		var available: float = (_letter.offset_right - _letter.offset_left) - LETTER_MARGIN
		font_size = floori(font_size * MULTI_SYMBOL_SCALE)
		if available > 0.0 and width * MULTI_SYMBOL_SCALE > available:
			font_size = floori(_letter_font_size * available / width)
	_letter.add_theme_font_size_override("font_size", font_size)
	_letter.vertical_alignment = VERTICAL_ALIGNMENT_TOP if several else VERTICAL_ALIGNMENT_CENTER


## Primer dibujo real de una palabra de la lección (p. ej. ábaco para la A).
static func _prop_texture(bank: ContentBank) -> Texture2D:
	if bank == null:
		return null
	for word: WordEntry in bank.words_with_target:
		if word != null and word.texture != null:
			return word.texture
	return null
