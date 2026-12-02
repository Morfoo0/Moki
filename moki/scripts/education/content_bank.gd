@tool
class_name ContentBank
extends Resource
## Contenido reutilizable para actividades de una letra: letra objetivo,
## distractores por dificultad, palabras con imagen, palabras para buscar
## letras, tipografías y colores. Otro nivel (p. ej. la E) = otro ContentBank.

@export var target: String = "A"
@export var target_lower: String = "a"
## Cómo se escribe el sonido de la letra (actividad "¿qué vocal suena así?").
@export var sound: String = "aaa"

@export_group("Distractores")
## Letras muy diferentes de la objetivo.
@export var easy_letters: PackedStringArray = ["O", "S", "C", "U"]
## Letras algo diferentes.
@export var medium_letters: PackedStringArray = ["E", "F", "L", "T"]
## Letras visualmente parecidas.
@export var similar_letters: PackedStringArray = ["H", "V", "M", "N", "K", "R"]
@export var lower_distractors: PackedStringArray = ["e", "o", "c", "u", "n"]
## Minúsculas que no deben mezclarse con la mayúscula objetivo (p. ej. "l" junto
## a "I": en muchas tipografías son el mismo palito).
@export var confusable_with_upper: PackedStringArray = []

@export_group("Palabras")
## Palabras (con imagen) que empiezan por la letra.
@export var words_with_target: Array[WordEntry] = []
## Palabras (con imagen) que NO empiezan por la letra.
@export var words_without_target: Array[WordEntry] = []
## Palabras para "toca las letras de la palabra" (todas contienen la letra).
@export var spelling_words_easy: PackedStringArray = []
@export var spelling_words_hard: PackedStringArray = []

@export_group("Presentación")
## Tipografías del sistema (índice 1..n). El índice 0 es la tipografía del juego.
@export var font_names: PackedStringArray = ["Comic Sans MS", "Georgia", "Courier New", "Verdana", "Arial"]
@export var colors: PackedColorArray = [Color("#5B3A29"), Color("#E85D3F"), Color("#2F7FD1"), Color("#3E9B4F"), Color("#8E5BC8"), Color("#E0961B")]

var _fonts: Array[Font] = []


## Quita tildes y pasa a mayúsculas, para comparar letras.
static func normalize(value: String) -> String:
	return value.to_upper().replace("Á", "A").replace("É", "E").replace("Í", "I").replace("Ó", "O").replace("Ú", "U")


const VOWELS: PackedStringArray = ["A", "E", "I", "O", "U"]


## Las otras vocales (distractores de la actividad de sonido).
func vowel_peers() -> PackedStringArray:
	var peers := PackedStringArray()
	for vowel: String in VOWELS:
		if vowel != normalize(target):
			peers.append(vowel)
	return peers


## Distractores según la dificultad (1-5), de más fáciles a más parecidos.
func distractors_for(difficulty: int) -> PackedStringArray:
	var pool := PackedStringArray()
	if difficulty <= 2:
		pool.append_array(easy_letters)
	if difficulty >= 2 and difficulty <= 4:
		pool.append_array(medium_letters)
	if difficulty >= 3:
		pool.append_array(similar_letters)
	return pool


## Banco con el que se genera una actividad de "template". Por defecto, este
## mismo. Un banco que combina varios (CombinationBank) entrega a cada
## plantilla el banco que entiende su generador.
func resolve_for(_template: ActivityTemplate, _rng: RandomNumberGenerator) -> ContentBank:
	return self


## Símbolo principal que muestra la estación de la lección en el escenario del
## mundo (la letra; otros bancos lo sobrescriben).
func station_symbol() -> String:
	return target


## Figura (ShapeGeometry.Shape) que dibuja la estación cuando no hay símbolo.
## -1 = ninguna.
func station_shape() -> int:
	return -1


## Antes de una lección: necesidades de práctica por concepto
## (EducationProgress.concept_need). Por defecto no se usan (solo Repaso).
func prepare(_needs: Dictionary) -> void:
	pass


## Frases de Moki que se añaden a la introducción (p. ej. qué se repasará hoy).
func extra_intro() -> Array[DialogueLine]:
	return []


## Conceptos (de otros niveles) que practicó una actividad, para actualizar su
## desempeño. Por defecto ninguno: solo cuentan los conceptos del nivel.
func concepts_for(_instance: ActivityInstance) -> Array[StringName]:
	return []


func font_count() -> int:
	return font_names.size() + 1


## Tipografía por índice (0 = la del juego; null = usar la por defecto).
func get_font(index: int) -> Font:
	if index <= 0 or index > font_names.size():
		return null
	if _fonts.is_empty():
		for font_name: String in font_names:
			var font := SystemFont.new()
			font.font_names = PackedStringArray([font_name])
			_fonts.append(font)
	return _fonts[index - 1]


func words_for(with_target: bool, difficulty: int) -> Array[WordEntry]:
	var source: Array[WordEntry] = words_with_target if with_target else words_without_target
	var result: Array[WordEntry] = []
	for entry: WordEntry in source:
		if entry != null and entry.min_difficulty <= difficulty:
			result.append(entry)
	return result
