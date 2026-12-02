# Voz de Moki

Moki usa una **voz original pregrabada**. No usa ni imita la voz de ningún personaje o actor real.

## Cómo funciona en el juego
- `Narrator` busca `res://resources/education/voice/<clave>.wav`, `.ogg` o `.mp3`. Las voces generadas con Piper son `.ogg` (Vorbis, unos 36 kbps): pesan poco en el APK.
- La clave es `DialogueLine.voice_key` o, si está vacía, `t_` + 12 caracteres del md5 del texto hablado (`DialogueLine.get_audio_key()`).
- **Si cambia el texto de una frase, cambia su clave y hay que regenerar ese audio.**
- Sin audio no suena nada: la voz de Windows está desactivada (`Narrator.allow_system_tts = false`).
- Las frases no se cortan: la nueva espera a que termine la actual. Las instrucciones y el botón "Oír" sí interrumpen.
- El audio pasa por el bus **Moki** (`default_bus_layout.tres`). Su `PitchShift` está en 1,0 porque el tono ya se sube al generar los audios; sirve para ajustes finos.

## Motor: Piper (local, gratuito)
- [Piper](https://github.com/rhasspy/piper) (licencia MIT) funciona sin internet. Está instalado fuera del repositorio:
  - Motor: `%LOCALAPPDATA%\moki-tools\venv` (paquete `piper-tts`).
  - Voces: `%LOCALAPPDATA%\moki-tools\voices\`.
- **Voces descargadas** (todas permiten uso comercial):

| Voz | Acento | Licencia del conjunto de datos |
|---|---|---|
| `es_MX-claude-high` | México | Apache-2.0 |
| `es_MX-ald-medium` | México | Unlicense |
| `es_ES-davefx-medium` | España | CC0 |

- **Estilo Moki** (`MOKI_STYLE` en `tools/generate_voice.py`; elegido al comparar muestras):
  1. Piper (`es_MX-claude-high`) sintetiza con algo más de variación natural (`noise_scale 0.75`, `noise_w 0.9`, `length_scale 1.05`).
  2. Praat (`Change gender`, PSOLA) sube el tono ×1,55, aclara el timbre (formantes ×1,17) y amplía la entonación ×1,45, **sin acelerar el audio**. Así suena a criatura pequeña y no a cinta acelerada (el método anterior, remuestrear, sonaba robótico).
  3. Se recortan los silencios, se suavizan los bordes y se nivela el volumen.

### Reinstalar en otro equipo
```
python -m venv %LOCALAPPDATA%\moki-tools\venv
%LOCALAPPDATA%\moki-tools\venv\Scripts\python -m pip install piper-tts praat-parselmouth soundfile
```
Descarga las voces (`.onnx` y `.onnx.json`) de https://huggingface.co/rhasspy/piper-voices en `%LOCALAPPDATA%\moki-tools\voices\`.

## Generar la voz con Piper
1. **Exportar el guion:** ejecuta `tools/voice_script_exporter.tscn` (F6 en el editor, o `Godot --headless --path . tools/voice_script_exporter.tscn`). Se crea `docs/voice/voice_script.tsv` con TODAS las frases.
2. **Probar con pocas frases:** `python tools/generate_voice.py --contains "letra A" --limit 10`
3. **Generar todo:** `python tools/generate_voice.py` (se relanza solo con el Python de moki-tools). Las frases que ya tienen audio se omiten; con `--force` se regeneran.
   - Para ajustar: `--pitch-factor`, `--formant-ratio`, `--pitch-range`, `--model`... (con `--force`).
4. Abre el proyecto en Godot para que importe los audios nuevos.
5. **Frases que falten al jugar:** al jugar en modo depuración, Narrator anota las frases sin audio en `%APPDATA%\Godot\app_userdata\Moki\voice_missing.tsv`. Para generarlas:
   ```
   python tools/generate_voice.py "%APPDATA%\Godot\app_userdata\Moki\voice_missing.tsv"
   ```

Alternativa de pago con más calidad: `--engine azure` (requiere `AZURE_SPEECH_KEY` y `AZURE_SPEECH_REGION`).

## Alternativa: voz generada en una web (frase por frase)
1. **Exportar el guion:** ejecuta `tools/voice_script_exporter.tscn` (F6 en el editor, o `Godot --headless --path . tools/voice_script_exporter.tscn`). Escribe:
   - `frases_moki.csv` (para Excel): número, prioridad, contexto, frase y nombre de archivo sugerido.
   - `voice_numbered.tsv`: la misma lista con la clave de cada frase.
   - Los números se conservan entre exportaciones; las frases nuevas van al final.
2. **Generar:** copia cada frase tal cual en la web y guarda el audio con su número (`0001.mp3`, `Moki 0001.mp3`...). Empieza por la prioridad **alta**:
   - **alta:** introducciones, cierres, felicitaciones y mapas;
   - **media:** instrucciones;
   - **baja:** pistas y variantes de Repaso.
3. **Importar:** `python tools/import_voice.py "<carpeta de descargas>" --dry-run` y luego sin `--dry-run`. Copia cada audio a `resources/education/voice/<clave>.<ext>`, reemplaza el audio anterior de esa frase y avisa de lo que falta.
4. Abre el proyecto en Godot para que importe los audios nuevos.

**El texto debe ser exacto:** si cambia una frase en el juego, cambia su clave y ese audio deja de sonar. Vuelve a exportar y genera las frases nuevas (aparecen al final de la lista).
