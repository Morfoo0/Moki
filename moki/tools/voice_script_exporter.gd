extends Node
## HERRAMIENTA (no forma parte del juego): exporta el guion de voz de Moki.
## Uso: abrir tools/voice_script_exporter.tscn en el editor y ejecutarla (F6).
##
## Escribe docs/voice/voice_script.tsv (clave<TAB>texto hablado) con las frases
## que Moki puede decir:
## - introducción y cierre de cada nivel,
## - felicitaciones de la lección (con cada frase de refuerzo del nivel),
## - instrucciones y pistas de cada plantilla, generando muchas actividades de
##   prueba para cubrir sus variantes (palabras, números, figuras...),
## - frases de los mapas de mundos y de lecciones.
## No modifica ningún recurso. Las frases que dependen del progreso (p. ej. la
## introducción de Repaso) las anota Narrator al jugar (user://voice_missing.tsv).

const OUTPUT: String = "res://docs/voice/voice_script.tsv"
const CATALOG_PATH: String = "res://resources/education/education_catalog.tres"
## Actividades de prueba por plantilla y dificultad (más = más variantes cubiertas).
const SAMPLES: int = 40

## clave -> texto hablado
var _lines: Dictionary = {}


func _ready() -> void:
	var catalog := load(CATALOG_PATH) as EducationCatalog
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for text: String in LessonSession.COUNT_WORDS:
		_add_text(text)
	for text: String in LessonSession.PARTIAL + LessonSession.SORT_OK:
		_add_text(text)
	_add_text(LessonSession.SKIP_LINE)
	_add_text(LessonSession.WRONG_FALLBACK)
	for world: WorldDefinition in catalog.worlds:
		if world == null:
			continue
		_add_text(WorldMap.locked_note(world, catalog))
		if world.stage_theme != null:
			_add_text(world.stage_theme.greeting)
		for level: LevelDefinition in world.levels:
			if level == null:
				continue
			_add_level(level, rng)
			if world.stage_theme != null:
				_add_text(WorldStage.celebration_text(level))
				_add_text(WorldStage.locked_text(world, level))
	_write()
	get_tree().quit()


func _add_level(level: LevelDefinition, rng: RandomNumberGenerator) -> void:
	for line: DialogueLine in level.intro + level.outro:
		_add_line(line)
	for praise: String in LessonSession.PRAISE_FIRST_TRY + LessonSession.PRAISE_EFFORT:
		if level.reinforce_lines.is_empty():
			_add_text(praise)
		for reinforce: String in level.reinforce_lines:
			_add_text(praise + " " + reinforce)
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
				_add_line(instance.instruction)
				for step: int in ActivityTemplate.HintStep.values():
					_add_line(template.hint_line(step, instance))


func _add_line(line: DialogueLine) -> void:
	if line == null:
		return
	var text: String = line.get_spoken_text().strip_edges()
	if not text.is_empty():
		_lines[String(line.get_audio_key())] = text


func _add_text(text: String) -> void:
	_add_line(DialogueLine.make(text))


func _write() -> void:
	var file := FileAccess.open(ProjectSettings.globalize_path(OUTPUT), FileAccess.WRITE)
	if file == null:
		push_error("VoiceScriptExporter: no se pudo escribir %s" % OUTPUT)
		return
	file.store_line("clave\ttexto")
	var keys: Array = _lines.keys()
	keys.sort()
	var characters: int = 0
	for key: String in keys:
		var text: String = String(_lines[key]).replace("\t", " ").replace("\n", " ")
		characters += text.length()
		file.store_line("%s\t%s" % [key, text])
	print("Guion de voz: %d frases, %d caracteres -> %s" % [keys.size(), characters, OUTPUT])
