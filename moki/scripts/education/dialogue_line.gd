@tool
class_name DialogueLine
extends Resource
## Una frase de Moki. Preparada para narración: "spoken" permite un texto
## distinto para la voz (p. ej. "aaa" escrito como se pronuncia). El audio
## pregrabado se busca por get_audio_key() (ver Narrator).

enum Kind { INSTRUCTION, EXPLANATION, TIP, HINT, RIDDLE, PRAISE, ENCOURAGE }

@export_multiline var text: String = ""
## Texto para la voz (vacío = se lee "text").
@export var spoken: String = ""
@export var kind: Kind = Kind.INSTRUCTION
## Expresión de Moki mientras dice la frase (Moki.Mood). Nunca ANGRY.
@export var mood: Moki.Mood = Moki.Mood.HAPPY
## Clave de un audio grabado. Vacío = clave automática a partir del texto hablado.
@export var voice_key: StringName = &""


static func make(line_text: String, line_kind: Kind = Kind.INSTRUCTION, line_mood: Moki.Mood = Moki.Mood.HAPPY,
		line_spoken: String = "") -> DialogueLine:
	var line := DialogueLine.new()
	line.text = line_text
	line.kind = line_kind
	line.mood = line_mood
	line.spoken = line_spoken
	return line


func get_spoken_text() -> String:
	return spoken if not spoken.is_empty() else text


## Clave del audio pregrabado: la explícita o una automática a partir del texto
## hablado (así las frases tienen voz sin editar cada recurso).
func get_audio_key() -> StringName:
	return voice_key if not voice_key.is_empty() else key_for_text(get_spoken_text())


## Clave automática: "t_" + 12 caracteres del md5 del texto (sin espacios de los extremos).
static func key_for_text(spoken_text: String) -> StringName:
	return StringName("t_" + spoken_text.strip_edges().md5_text().substr(0, 12))
