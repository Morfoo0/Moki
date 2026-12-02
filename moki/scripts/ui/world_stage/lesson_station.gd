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

var level: LevelDefinition
var state: LevelStatus.State = LevelStatus.State.LOCKED

var _held: bool = false
var _body_tween: Tween
var _glow_tween: Tween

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
	_number.text = str(number)
	_letter.text = bank.target if bank != null else str(number)
	_letter.add_theme_color_override("font_color", LOCKED_LETTER if locked else color)
	_prop.texture = _prop_texture(bank)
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


## Primer dibujo real de una palabra de la lección (p. ej. ábaco para la A).
static func _prop_texture(bank: ContentBank) -> Texture2D:
	if bank == null:
		return null
	for word: WordEntry in bank.words_with_target:
		if word != null and word.texture != null:
			return word.texture
	return null
