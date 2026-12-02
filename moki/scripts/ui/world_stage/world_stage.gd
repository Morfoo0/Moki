class_name WorldStage
extends Control
## Escenario de un mundo para elegir lección (plantilla reutilizable).
## - Aspecto: WorldStageTheme del mundo (fondo, decoración, estilos, textos).
## - Estaciones: una LessonStation por nivel de world.levels, en orden.
## - Estados: LevelStatus (solo lee EducationProgress; no guarda nada).
## - Moki: el oficial (moki.tscn) como guía, con frases en el tablero.
## La navegación usa SceneManager como antes (lección y regreso al mapa de mundos).

const STATION: PackedScene = preload("res://scenes/education/lesson_station.tscn")
## Segundos que se muestra un mensaje antes de volver a la bienvenida.
const MESSAGE_TIME: float = 4.5

var world: WorldDefinition
var _greeting: String = ""
var _board_timer: Timer

@onready var _backdrop_slot: Control = %BackdropSlot
@onready var _decoration_slot: Control = %DecorationSlot
@onready var _stations: Control = %Stations
@onready var _sign: PanelContainer = %TitleSign
@onready var _sign_icon: TextureRect = %SignIcon
@onready var _title: Label = %TitleLabel
@onready var _moki: Moki = %Moki
@onready var _board: PanelContainer = %WelcomeBoard
@onready var _board_text: Label = %BoardText


func _ready() -> void:
	_board_timer = Timer.new()
	_board_timer.one_shot = true
	_board_timer.timeout.connect(_show_greeting)
	add_child(_board_timer)


## completed_level: nivel recién terminado (Moki lo celebra); vacío = bienvenida.
func setup(definition: WorldDefinition, completed_level: StringName = &"") -> void:
	world = definition
	var stage_theme: WorldStageTheme = world.stage_theme
	_title.text = stage_theme.title if not stage_theme.title.is_empty() else world.title
	_sign_icon.texture = stage_theme.sign_icon
	_sign_icon.visible = stage_theme.sign_icon != null
	_greeting = stage_theme.greeting
	_instance_into(stage_theme.backdrop, _backdrop_slot)
	_instance_into(stage_theme.decorations, _decoration_slot)
	if stage_theme.sign_style != null:
		_sign.add_theme_stylebox_override("panel", stage_theme.sign_style)
	if stage_theme.board_style != null:
		_board.add_theme_stylebox_override("panel", stage_theme.board_style)

	var celebrated: LessonStation = null
	var count: int = world.levels.size()
	for index: int in count:
		var level: LevelDefinition = world.levels[index]
		if level == null:
			continue
		var station: LessonStation = STATION.instantiate()
		station.name = "Station_%s" % level.id
		_stations.add_child(station)
		AnchorUtils.place(station, stage_theme.station_position(index, count), station.custom_minimum_size)
		station.setup(level, index + 1, stage_theme.station_color(index), stage_theme)
		station.selected.connect(_open_lesson)
		station.locked_tapped.connect(_explain_locked)
		if level.id == completed_level:
			celebrated = station

	if celebrated != null:
		celebrated.celebrate()
		_say(celebration_text(celebrated.level), &"bounce", false)
	else:
		_show_greeting()
		_moki.react(&"wave")


func _open_lesson(level: LevelDefinition) -> void:
	SceneManager.change_scene(ScenePaths.LESSON, {"level_id": level.id})


## Ánimo ante una estación bloqueada: qué lección hay que terminar antes.
func _explain_locked(level: LevelDefinition) -> void:
	_say(locked_text(world, level), &"tilt", true)


## Frase al volver de terminar una lección. Estática: también la usa el
## exportador del guion de voz.
static func celebration_text(level: LevelDefinition) -> String:
	return "¡Muy bien! Terminaste %s." % _lower_first(level.title)


## Frase ante una lección bloqueada (qué hay que terminar antes).
static func locked_text(stage_world: WorldDefinition, level: LevelDefinition) -> String:
	var previous: LevelDefinition = _previous_of(stage_world, level)
	if previous != null:
		return "¡Ya casi! Primero termina %s." % _lower_first(previous.title)
	return "¡Muy pronto podremos jugar aquí!"


## Muestra una frase de Moki en el tablero y la narra (si hay voz).
func _say(text: String, reaction: StringName, talk: bool) -> void:
	_board_text.text = text
	_board.visible = true
	_moki.react(reaction)
	var line := DialogueLine.make(text, DialogueLine.Kind.ENCOURAGE, Moki.Mood.HAPPY)
	Narrator.speak(line)
	if talk:
		_moki.talk(Narrator.duration_of(line))
	_board_timer.start(MESSAGE_TIME)


func _show_greeting() -> void:
	_board_text.text = _greeting
	_board.visible = not _greeting.is_empty()


## Nivel del mismo mundo cuya finalización desbloquea "level".
static func _previous_of(stage_world: WorldDefinition, level: LevelDefinition) -> LevelDefinition:
	for candidate: LevelDefinition in stage_world.levels:
		if candidate != null and candidate.unlocks.has(level.id):
			return candidate
	return null


static func _instance_into(scene: PackedScene, slot: Control) -> void:
	if scene == null:
		return
	var node: Node = scene.instantiate()
	slot.add_child(node)
	var control := node as Control
	if control != null:
		control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE


## "La letra A" → "la letra A" (para usarlo dentro de una frase).
static func _lower_first(text: String) -> String:
	return text.substr(0, 1).to_lower() + text.substr(1)
