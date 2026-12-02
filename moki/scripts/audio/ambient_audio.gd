extends Node
## Autoload "AmbientAudio": sonido ambiental en bucle según la pantalla.
## - Inicio y cuarto de Moki: interior tranquilo.
## - Mapa de mundos: bosque.
## - Escenario de un mundo: WorldStageTheme.ambience de ese mundo.
## - Lección: el ambiente de su mundo, más bajo (LESSON_OFFSET_DB).
## Si la pantalla nueva usa el mismo ambiente, no se reinicia (solo cambia el
## volumen); si es otro, se funden. Mientras Moki habla (Narrator) el ambiente
## baja (DUCK_DB) para que el niño entienda bien la voz.
## Suena por el bus "Ambiente" (default_bus_layout.tres).

const BUS: StringName = &"Ambiente"
const INDOOR: Ambience = preload("res://resources/audio/ambience/interior.tres")
const OUTDOOR: Ambience = preload("res://resources/audio/ambience/bosque.tres")
## Pantallas de interior (inicio y cuarto de Moki).
const INDOOR_SCENES: PackedStringArray = [ScenePaths.MAIN, ScenePaths.HOME, ScenePaths.MOKI_ROOM]
## En las lecciones el ambiente acompaña sin distraer.
const LESSON_OFFSET_DB: float = -8.0
## Cuánto baja el ambiente mientras habla Moki, y en cuánto tiempo baja y vuelve.
const DUCK_DB: float = -9.0
const DUCK_IN_TIME: float = 0.2
const DUCK_OUT_TIME: float = 0.6
const CROSSFADE_TIME: float = 1.5
const SILENT_DB: float = -60.0

## Se puede desactivar (p. ej. ajustes de padres).
var enabled: bool = true:
	set(value):
		enabled = value
		if not enabled:
			_stop_all()
		elif is_inside_tree():
			_apply_scene(_current_scene_path())

var _players: Array[AudioStreamPlayer] = []
var _active: int = 0
var _current: Ambience
var _volume_tweens: Array[Tween] = [null, null]
var _duck_tween: Tween
var _ducked: bool = false
var _bus_index: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bus_index = AudioServer.get_bus_index(BUS)
	for index: int in 2:
		var player := AudioStreamPlayer.new()
		player.bus = BUS if _bus_index != -1 else &"Master"
		player.volume_db = SILENT_DB
		add_child(player)
		_players.append(player)
	SceneManager.scene_changed.connect(_apply_scene)
	# La primera escena no pasa por SceneManager.
	_apply_scene.call_deferred(_current_scene_path())


## Ambiente y ajuste de volumen de una pantalla. [null, 0] = dejar el actual.
func ambience_for(path: String) -> Array:
	if INDOOR_SCENES.has(path):
		return [INDOOR, 0.0]
	if path == ScenePaths.WORLD_MAP:
		return [OUTDOOR, 0.0]
	var params: Dictionary = SceneManager.get_params()
	var catalog: EducationCatalog = EducationProgress.catalog
	if path == ScenePaths.LEVEL_MAP:
		return [_world_ambience(catalog.get_world(StringName(params.get("world_id", "letters")))), 0.0]
	if path == ScenePaths.LESSON:
		return [_world_ambience(catalog.world_of(StringName(params.get("level_id", "")))), LESSON_OFFSET_DB]
	return [null, 0.0]


func _world_ambience(world: WorldDefinition) -> Ambience:
	if world != null and world.stage_theme != null and world.stage_theme.ambience != null:
		return world.stage_theme.ambience
	return OUTDOOR


func _apply_scene(path: String) -> void:
	if not enabled or path.is_empty():
		return
	var choice: Array = ambience_for(path)
	var ambience: Ambience = choice[0]
	if ambience == null or ambience.stream == null:
		return
	var target_db: float = ambience.volume_db + float(choice[1])
	if ambience == _current and _players[_active].playing:
		_fade(_active, target_db, CROSSFADE_TIME)
		return
	var previous: int = _active
	_active = 1 - _active
	var player: AudioStreamPlayer = _players[_active]
	var stream: AudioStream = ambience.stream
	if "loop" in stream:
		stream.set("loop", true)
	player.stream = stream
	player.volume_db = SILENT_DB
	# Empieza en un punto al azar: al volver a una pantalla no suena idéntico.
	player.play(randf() * maxf(stream.get_length() - 1.0, 0.0))
	_current = ambience
	_fade(_active, target_db, CROSSFADE_TIME)
	_fade(previous, SILENT_DB, CROSSFADE_TIME, true)


func _fade(index: int, target_db: float, duration: float, stop_after: bool = false) -> void:
	var player: AudioStreamPlayer = _players[index]
	if _volume_tweens[index] != null and _volume_tweens[index].is_valid():
		_volume_tweens[index].kill()
	if not player.playing:
		return
	var tween: Tween = create_tween()
	tween.tween_property(player, "volume_db", target_db, duration).set_trans(Tween.TRANS_SINE)
	if stop_after:
		tween.tween_callback(player.stop)
	_volume_tweens[index] = tween


func _stop_all() -> void:
	for index: int in _players.size():
		_fade(index, SILENT_DB, 0.4, true)
	_current = null


# --- Moki habla: bajar el ambiente ----------------------------------------------

## Se consulta Narrator.is_speaking() en cada cuadro en lugar de sus señales:
## una frase sin audio avisa que empieza pero nunca que termina, y stop() no
## avisa; así el ambiente nunca se queda bajo por error.
func _process(_delta: float) -> void:
	var speaking: bool = Narrator.is_speaking()
	if speaking != _ducked:
		_ducked = speaking
		_duck_to(DUCK_DB if speaking else 0.0, DUCK_IN_TIME if speaking else DUCK_OUT_TIME)


func _duck_to(target_db: float, duration: float) -> void:
	if _bus_index == -1:
		return
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_method(_set_bus_db, AudioServer.get_bus_volume_db(_bus_index), target_db, duration)


func _set_bus_db(value: float) -> void:
	AudioServer.set_bus_volume_db(_bus_index, value)


func _current_scene_path() -> String:
	var scene: Node = get_tree().current_scene
	return scene.scene_file_path if scene != null else ""
