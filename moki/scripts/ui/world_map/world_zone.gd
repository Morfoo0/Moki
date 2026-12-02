class_name WorldZone
extends MapHotspot
## Isla de un mundo en el mapa ilustrado. El letrero y el dibujo ya están en la
## ilustración: la zona solo añade el estado (bloqueada: apagada con candado;
## jugable: puntos de progreso) y la respuesta al toque.
## No decide desbloqueos: WorldMap le dice si se puede jugar.

signal world_selected(world: WorldDefinition)
signal locked_tapped(world: WorldDefinition)

## Mundo del catálogo (EducationCatalog) que representa esta isla.
@export var world_id: StringName = &""
## Centro superior de los puntos de progreso, en proporción de la zona (0-1):
## justo bajo el letrero pintado.
@export var dots_position: Vector2 = Vector2(0.5, 0.3)
## Centro del candado en proporción de la zona (0-1).
@export var lock_position: Vector2 = Vector2(0.5, 0.62)

var world: WorldDefinition
var playable: bool = false

@onready var _dots: ProgressDots = $ProgressDots
@onready var _lock: Control = $Lock


func setup(definition: WorldDefinition, can_play: bool, completed_levels: int) -> void:
	world = definition
	playable = can_play
	_set_dimmed(not playable)
	_lock.visible = not playable
	_dots.visible = playable and not world.levels.is_empty()
	_dots.total = world.levels.size()
	_dots.filled = completed_levels
	AnchorUtils.place(_dots, dots_position, _dots.custom_minimum_size, false)
	AnchorUtils.place(_lock, lock_position, _lock.custom_minimum_size, true)


func _on_activated() -> void:
	if world == null:
		return
	if playable:
		world_selected.emit(world)
	else:
		_shake()
		locked_tapped.emit(world)

