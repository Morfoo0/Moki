class_name WorldMap
extends Control
## Mapa de mundos ilustrado. La ilustración ya trae el título, los letreros,
## la flecha de regreso y a Moki; encima solo hay zonas tocables (WorldZone)
## enlazadas con EducationCatalog por world_id. Los mundos bloqueados o sin
## niveles no se abren y explican qué falta.

@onready var _illustration: TextureRect = %Illustration
@onready var _zones: Control = %Zones
@onready var _back: MapHotspot = %BackHotspot
@onready var _bubble: HintBubble = %HintBubble


func _ready() -> void:
	var texture: Texture2D = _illustration.texture
	_back.set_illustration(texture)
	_back.activated.connect(SceneManager.change_scene.bind(ScenePaths.HOME))

	var placed: Array[StringName] = []
	for child: Node in _zones.get_children():
		var zone := child as WorldZone
		if zone == null:
			continue
		var world: WorldDefinition = EducationProgress.catalog.get_world(zone.world_id)
		if world == null:
			push_warning("WorldMap: no existe el mundo '%s' en el catálogo." % zone.world_id)
			zone.hide()
			continue
		zone.set_illustration(texture)
		zone.setup(world, _is_playable(world), _completed_levels(world))
		zone.world_selected.connect(_open_world)
		zone.locked_tapped.connect(_explain_locked.bind(zone))
		placed.append(world.id)

	for world: WorldDefinition in EducationProgress.catalog.worlds:
		if world != null and not placed.has(world.id):
			push_warning("WorldMap: el mundo '%s' no tiene zona en la ilustración." % world.id)


## Misma regla que antes del rediseño: desbloqueado y con niveles.
func _is_playable(world: WorldDefinition) -> bool:
	return EducationProgress.is_world_unlocked(world.id) and not world.levels.is_empty()


func _completed_levels(world: WorldDefinition) -> int:
	var count: int = 0
	for level: LevelDefinition in world.levels:
		if level != null and EducationProgress.times_completed(level.id) > 0:
			count += 1
	return count


func _open_world(world: WorldDefinition) -> void:
	SceneManager.change_scene(ScenePaths.LEVEL_MAP, {"world_id": world.id})


func _explain_locked(world: WorldDefinition, zone: WorldZone) -> void:
	var message: String = locked_note(world, EducationProgress.catalog)
	_bubble.show_message(message, zone.position + Vector2(zone.size.x / 2.0, zone.size.y * 0.2))
	Narrator.speak(DialogueLine.make(message, DialogueLine.Kind.TIP, Moki.Mood.CURIOUS))


## Por qué no se puede jugar: aún sin niveles, o falta terminar otro mundo.
## Estática: también la usa el exportador del guion de voz.
static func locked_note(world: WorldDefinition, catalog: EducationCatalog) -> String:
	if not world.levels.is_empty() and not world.unlocked_after_level.is_empty():
		var previous: WorldDefinition = catalog.world_of(world.unlocked_after_level)
		if previous != null:
			return "Primero termina %s" % previous.title
	return "¡Muy pronto!"
