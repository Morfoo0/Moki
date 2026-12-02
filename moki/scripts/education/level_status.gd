class_name LevelStatus
extends RefCounted
## Estado visible de un nivel en el mapa de su mundo. Se calcula SOLO con
## EducationProgress (no guarda nada ni lleva un progreso paralelo).

enum State {
	LOCKED,       ## Aún no desbloqueado.
	AVAILABLE,    ## Desbloqueado y sin jugar.
	IN_PROGRESS,  ## Empezado (hay actividades guardadas) pero sin terminar ninguna lección.
	COMPLETED,    ## Terminado al menos una vez.
}

## Estrellas máximas por nivel.
const MAX_STARS: int = 3


static func of(level: LevelDefinition) -> State:
	if not EducationProgress.is_level_unlocked(level.id):
		return State.LOCKED
	if EducationProgress.times_completed(level.id) > 0:
		return State.COMPLETED
	if not EducationProgress.get_recent_signatures(level.id).is_empty():
		return State.IN_PROGRESS
	return State.AVAILABLE


## Una estrella por cada vez que se terminó (máx. MAX_STARS). Solo sube:
## nunca resta progreso ni funciona como nota.
static func stars(level: LevelDefinition) -> int:
	return mini(EducationProgress.times_completed(level.id), MAX_STARS)
