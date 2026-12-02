extends Node
## Autoload "Narrator": lee en voz alta las frases de Moki.
##
## Orden de preferencia por frase:
##   1. Audio pregrabado: res://resources/education/voice/<clave>.wav/.ogg/.mp3,
##      con clave = DialogueLine.get_audio_key() (voice_key o, si está vacía, una
##      clave automática a partir del texto hablado).
##   2. Voz sintética del sistema (TTS), solo si allow_system_tts.
##   3. Nada (solo texto), sin errores.
##
## Las frases no se cortan entre sí: si Moki está hablando, la nueva espera
## (solo se guarda la última pendiente, para no acumular retraso). Las
## instrucciones (empieza una actividad) y las repeticiones que pide el niño
## sí interrumpen.
##
## El audio suena por el bus "Moki" (default_bus_layout.tres), que lo hace un
## poco más agudo. En depuración, las frases sin audio se anotan en
## MISSING_LOG para generarlas después (ver docs/voice/README.md).

signal speaking_started(text: String)
## Terminó una frase (audio pregrabado o voz del sistema).
signal finished_speaking

const VOICE_DIR: String = "res://resources/education/voice/"
const VOICE_EXTENSIONS: PackedStringArray = [".wav", ".ogg", ".mp3"]
const LANGUAGE: String = "es"
const BUS: StringName = &"Moki"
const MISSING_LOG: String = "user://voice_missing.tsv"

## Se puede desactivar (p. ej. ajustes de padres).
var enabled: bool = true
## Voz sintética del sistema como respaldo. Desactivada: suena muy robótica.
var allow_system_tts: bool = false
## Solo en depuración: anota en MISSING_LOG las frases que aún no tienen audio.
var collect_missing: bool = true
## Velocidad (0.5 - 2.0) y volumen (0 - 100) de la voz sintética.
var rate: float = 0.9
var volume: int = 90

var _voice_id: String = ""
var _player: AudioStreamPlayer
var _pending: DialogueLine
var _tts_active: bool = false
var _has_recordings: bool = false
## Claves ya anotadas en MISSING_LOG (no se repiten).
var _logged: Dictionary = {}


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	if AudioServer.get_bus_index(BUS) != -1:
		_player.bus = BUS
	_player.finished.connect(_on_line_finished)
	add_child(_player)
	_has_recordings = DirAccess.dir_exists_absolute(VOICE_DIR)
	if ProjectSettings.get_setting("audio/general/text_to_speech", false) and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		var voices: PackedStringArray = DisplayServer.tts_get_voices_for_language(LANGUAGE)
		if not voices.is_empty():
			_voice_id = voices[0]
			DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_ENDED, _on_tts_ended)
			DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_CANCELED, _on_tts_ended)
	if collect_missing and OS.is_debug_build():
		_load_logged()


## True si hay alguna forma de voz disponible (oculta el botón "escuchar" si no).
func can_speak() -> bool:
	return enabled and (_has_recordings or _can_use_tts())


func has_tts() -> bool:
	return not _voice_id.is_empty()


func is_speaking() -> bool:
	return _player.playing or _tts_active


## interrupt: corta lo que se esté diciendo (p. ej. el niño pide repetir).
## Las instrucciones siempre interrumpen; el resto espera su turno.
func speak(line: DialogueLine, interrupt: bool = false) -> void:
	if line == null or not enabled:
		return
	if interrupt or line.kind == DialogueLine.Kind.INSTRUCTION:
		stop()
	elif is_speaking():
		_pending = line
		return
	_play(line)


func stop() -> void:
	_pending = null
	if _player != null and _player.playing:
		_player.stop()
	if _tts_active:
		_tts_active = false
		DisplayServer.tts_stop()


## Cuánto dura una frase: la del audio pregrabado o una estimación por texto.
## Sirve para que la animación de habla de Moki dure lo mismo que la voz.
func duration_of(line: DialogueLine) -> float:
	if line == null:
		return 0.0
	if enabled:
		var stream: AudioStream = _recorded(line)
		if stream != null:
			return stream.get_length()
	return Moki.talk_time(line.text)


func _play(line: DialogueLine) -> void:
	var stream: AudioStream = _recorded(line)
	if stream != null:
		_player.stream = stream
		_player.play()
	else:
		_note_missing(line)
		if _can_use_tts():
			_tts_active = true
			DisplayServer.tts_speak(line.get_spoken_text(), _voice_id, volume, 1.0, rate, 0, true)
	speaking_started.emit(line.get_spoken_text())


func _on_line_finished() -> void:
	finished_speaking.emit()
	if _pending != null:
		var next: DialogueLine = _pending
		_pending = null
		_play(next)


func _on_tts_ended(_utterance_id: int) -> void:
	if not _tts_active:
		return
	_tts_active = false
	_on_line_finished()


func _can_use_tts() -> bool:
	return allow_system_tts and not _voice_id.is_empty()


func _recorded(line: DialogueLine) -> AudioStream:
	if not _has_recordings:
		return null
	var key := String(line.get_audio_key())
	for extension: String in VOICE_EXTENSIONS:
		var path: String = VOICE_DIR + key + extension
		if ResourceLoader.exists(path):
			return load(path) as AudioStream
	return null


# --- Frases sin audio (solo depuración) ----------------------------------------

func _note_missing(line: DialogueLine) -> void:
	if not collect_missing or not OS.is_debug_build():
		return
	var key := String(line.get_audio_key())
	if _logged.has(key):
		return
	_logged[key] = true
	var exists: bool = FileAccess.file_exists(MISSING_LOG)
	var file := FileAccess.open(MISSING_LOG, FileAccess.READ_WRITE if exists else FileAccess.WRITE)
	if file == null:
		return
	if exists:
		file.seek_end()
	else:
		file.store_line("clave\ttexto")
	file.store_line("%s\t%s" % [key, line.get_spoken_text().replace("\t", " ").replace("\n", " ")])


func _load_logged() -> void:
	var file := FileAccess.open(MISSING_LOG, FileAccess.READ)
	if file == null:
		return
	while not file.eof_reached():
		var key: String = file.get_line().get_slice("\t", 0)
		if not key.is_empty():
			_logged[key] = true
