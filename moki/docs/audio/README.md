# Sonido ambiental de Moki

Bucles suaves que acompañan cada pantalla. Son **originales**, creados por código con `tools/generate_ambience.py`, sin grabaciones de terceros.

## Cómo funciona en el juego
- El autoload `AmbientAudio` (`scripts/audio/ambient_audio.gd`) elige el ambiente según la pantalla:

| Pantalla | Ambiente |
|---|---|
| Inicio y cuarto de Moki | `interior` |
| Mapa de mundos | `bosque` |
| Escenario de un mundo | El de su `WorldStageTheme.ambience` |
| Lección | El de su mundo, 8 dB más bajo |

- Mundos: Letras y Números usan `bosque`; Figuras, Combinación y Repaso usan `pradera`.
- **Cambios de pantalla:** si la pantalla nueva usa el mismo ambiente, sigue sonando sin cortes; si es otro, se funden en 1,5 s.
- **Mientras Moki habla**, el ambiente baja 9 dB para que el niño entienda la voz.
- **Buses:** el ambiente suena por el bus **Ambiente** (`default_bus_layout.tres`), separado del bus **Moki**. Para cambiar el volumen general del ambiente, ajusta ese bus.
- **Apagado:** `AmbientAudio.enabled = false` lo silencia (p. ej. desde un futuro ajuste de padres).

## Archivos
- **Audios:** `assets/audio/ambience/{bosque,pradera,interior}.ogg`, bucles de 60 s sin corte, OGG mono a 22 kHz.
- **Recursos `Ambience`:** `resources/audio/ambience/*.tres`. Cada uno tiene el audio y su volumen base (alrededor de −14 dB).

## Cambiar o regenerar
- **Regenerar:** `python tools/generate_ambience.py` (o solo uno: `... bosque`). Usa el entorno de `%LOCALAPPDATA%\moki-tools`, igual que la voz (ver `docs/voice/README.md`).
- **Usar una grabación real:** asigna otro `stream` en el `.tres` del ambiente. No hace falta tocar código.
- **Otro ambiente para un mundo:** crea un `.tres` de `Ambience` y asígnalo en `ambience` del tema del mundo (`resources/education/world_themes/*_stage.tres`).
