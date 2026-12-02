extends Node
## HERRAMIENTA (no forma parte del juego): exporta el guion de voz de Moki.
## Uso: abrir tools/voice_script_exporter.tscn en el editor y ejecutarla (F6),
## o sin editor: Godot --headless --path . tools/voice_script_exporter.tscn
##
## Recorre las frases que Moki puede decir:
## - frases generales de las lecciones (contar, aciertos, saltar...),
## - frases de los mapas de mundos y de lecciones,
## - introducción y cierre de cada nivel, y las de Repaso según el progreso,
## - felicitaciones de la lección (con cada frase de refuerzo del nivel),
## - instrucciones y pistas de cada plantilla, generando muchas actividades de
##   prueba para cubrir sus variantes (palabras, números, figuras...).
##
## Escribe en docs/voice/:
## - voice_script.tsv: clave<TAB>texto (lo lee tools/generate_voice.py);
## - voice_numbered.tsv: n<TAB>clave<TAB>prioridad<TAB>contexto<TAB>texto. El
##   número de cada clave se conserva entre exportaciones (las nuevas van al
##   final), así los audios descargados con ese número siguen valiendo
##   (tools/import_voice.py);
## - frases_moki.csv: la misma lista para abrir en Excel.
## No modifica ningún recurso del juego.

const OUTPUT: String = "res://docs/voice/voice_script.tsv"
const NUMBERED: String = "res://docs/voice/voice_numbered.tsv"
const SPREADSHEET: String = "res://docs/voice/frases_moki.csv"
const CATALOG_PATH: String = "res://resources/education/education_catalog.tres"
## Actividades de prueba por plantilla y dificultad (más = más variantes cubiertas).
const SAMPLES: int = 40

## Prioridad para grabar: 1 = lo que todo niño oye; 3 = variantes poco frecuentes.
const HIGH: int = 1
const MEDIUM: int = 2
const LOW: int = 3
const PRIORITY_NAMES: Dictionary = {1: "alta", 2: "media", 3: "baja"}

## clave -> {"text", "context", "priority"} (en orden de aparición).
var _lines: Dictionary = {}


func _ready() -> void:
	var catalog := load(CATALOG_PATH) as EducationCatalog
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for text: String in LessonSession.COUNT_WORDS:
		_add_text(text, "General · Contar", HIGH)
	for text: String in LessonSession.PARTIAL + LessonSession.SORT_OK:
		_add_text(text, "General · Acierto", HIGH)
	_add_text(LessonSession.SKIP_LINE, "General · Saltar", HIGH)
	_add_text(LessonSession.WRONG_FALLBACK, "General · Error", HIGH)
	for world: WorldDefinition in catalog.worlds:
		if world == null:
			continue
		var map_context: String = "Mapa · %s" % world.title
		_add_text(WorldMap.locked_note(world, catalog), map_context, HIGH)
		if world.stage_theme != null:
			_add_text(world.stage_theme.greeting, map_context + " · Saludo", HIGH)
		for level: LevelDefinition in world.levels:
			if level == null:
				continue
			var context: String = "%s · %s" % [world.title, level.title]
			if world.stage_theme != null:
				_add_text(WorldStage.celebration_text(level), context + " · Estación terminada", HIGH)
				_add_text(WorldStage.locked_text(world, level), context + " · Estación bloqueada", HIGH)
			_add_level(level, context, rng)
	_write_script()
	_write_numbered()
	get_tree().quit()


func _add_level(level: LevelDefinition, context: String, rng: RandomNumberGenerator) -> void:
	for line: DialogueLine in level.intro:
		_add_line(line, context + " · Introducción", HIGH)
	for line: DialogueLine in level.outro:
		_add_line(line, context + " · Cierre", HIGH)
	var review := level.content as ReviewBank
	if review != null:
		var fixed: int = 2
		for text: String in review.all_intro_texts():
			_add_text(text, context + " · Introducción según progreso", HIGH if fixed > 0 else LOW)
			fixed -= 1
	for praise: String in LessonSession.PRAISE_FIRST_TRY + LessonSession.PRAISE_EFFORT:
		if level.reinforce_lines.is_empty():
			_add_text(praise, context + " · Felicitación", HIGH)
		for reinforce: String in level.reinforce_lines:
			_add_text(praise + " " + reinforce, context + " · Felicitación", HIGH)
	for template: ActivityTemplate in level.templates:
		if template == null or template.generator == null:
			continue
		for difficulty: int in range(template.difficulty_min, template.difficulty_max + 1):
			for _sample: int in SAMPLES:
				# Mismo banco que usa la lección real (Combinación/Repaso lo eligen por plantilla).
				var bank: ContentBank = level.content.resolve_for(template, rng)
				var instance: ActivityInstance = template.generate(rng, difficulty, bank)
				if instance == null:
					continue
				var activity: String = "%s · %s" % [context, template.id]
				_add_line(instance.instruction, activity + " · Instrucción", MEDIUM)
				for step: int in ActivityTemplate.HintStep.values():
					_add_line(template.hint_line(step, instance), activity + " · Pista", LOW)


## La primera aparición de una frase decide su contexto; la prioridad más alta gana.
func _add_line(line: DialogueLine, context: String, priority: int) -> void:
	if line == null:
		return
	var text: String = line.get_spoken_text().strip_edges().replace("\t", " ").replace("\n", " ")
	if text.is_empty():
		return
	var key := String(line.get_audio_key())
	if _lines.has(key):
		_lines[key]["priority"] = mini(int(_lines[key]["priority"]), priority)
		return
	_lines[key] = {"text": text, "context": context, "priority": priority}


func _add_text(text: String, context: String, priority: int) -> void:
	_add_line(DialogueLine.make(text), context, priority)


func _write_script() -> void:
	var file := FileAccess.open(ProjectSettings.globalize_path(OUTPUT), FileAccess.WRITE)
	if file == null:
		push_error("VoiceScriptExporter: no se pudo escribir %s" % OUTPUT)
		return
	file.store_line("clave\ttexto")
	var keys: Array = _lines.keys()
	keys.sort()
	for key: String in keys:
		file.store_line("%s\t%s" % [key, _lines[key]["text"]])


## Numeración estable: conserva el número de las claves ya exportadas.
func _write_numbered() -> void:
	var numbers: Dictionary = _previous_numbers()
	var next: int = 1
	for value: int in numbers.values():
		next = maxi(next, value + 1)
	for key: String in _lines:
		if not numbers.has(key):
			numbers[key] = next
			next += 1
	var keys: Array = _lines.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return numbers[a] < numbers[b])
	var tsv := FileAccess.open(ProjectSettings.globalize_path(NUMBERED), FileAccess.WRITE)
	var csv := FileAccess.open(ProjectSettings.globalize_path(SPREADSHEET), FileAccess.WRITE)
	if tsv == null or csv == null:
		push_error("VoiceScriptExporter: no se pudo escribir la lista numerada")
		return
	tsv.store_line("n\tclave\tprioridad\tcontexto\ttexto")
	csv.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]))  # BOM: Excel abre bien los acentos.
	csv.store_line("Número,Prioridad,Contexto,Frase,Archivo")
	var characters: int = 0
	var per_priority: Dictionary = {HIGH: 0, MEDIUM: 0, LOW: 0}
	for key: String in keys:
		var entry: Dictionary = _lines[key]
		var number: String = "%04d" % numbers[key]
		var priority: String = PRIORITY_NAMES[entry["priority"]]
		characters += String(entry["text"]).length()
		per_priority[entry["priority"]] += 1
		tsv.store_line("\t".join([number, key, priority, entry["context"], entry["text"]]))
		csv.store_line(",".join([number, priority, _csv(entry["context"]), _csv(entry["text"]), number + ".mp3"]))
	print("Guion de voz: %d frases (alta %d, media %d, baja %d), %d caracteres" % [
		keys.size(), per_priority[HIGH], per_priority[MEDIUM], per_priority[LOW], characters])


func _previous_numbers() -> Dictionary:
	var result: Dictionary = {}
	var file := FileAccess.open(ProjectSettings.globalize_path(NUMBERED), FileAccess.READ)
	if file == null:
		return result
	file.get_line()  # encabezado
	while not file.eof_reached():
		var parts: PackedStringArray = file.get_line().split("\t")
		if parts.size() >= 2 and parts[0].is_valid_int():
			result[parts[1]] = parts[0].to_int()
	return result


static func _csv(value: String) -> String:
	return "\"%s\"" % value.replace("\"", "\"\"")
