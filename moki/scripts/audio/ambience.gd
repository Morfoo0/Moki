@tool
class_name Ambience
extends Resource
## Sonido ambiental en bucle (bosque, pradera, interior...). Lo reproduce el
## autoload AmbientAudio. Para cambiar el sonido basta con asignar otro stream
## (grabación u OGG generado con tools/generate_ambience.py).

@export var stream: AudioStream
## Volumen base: bajo, para que nunca tape la voz de Moki.
@export_range(-40.0, 0.0, 0.5) var volume_db: float = -14.0
