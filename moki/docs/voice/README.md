# Voz de Moki

Moki usa una **voz original pregrabada**. No usa ni imita la voz de ningún personaje o actor real.

## Cómo funciona en el juego
- `Narrator` busca `res://resources/education/voice/<clave>.wav` (también acepta `.ogg` y `.mp3`).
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

- **Estilo Moki:** la frase se genera más lenta (`--length-scale 1.18`) y luego se sube el tono remuestreando (`--pitch-factor 1.18`). Resultado: una voz más aguda, de criatura pequeña, a velocidad normal.

### Reinstalar en otro equipo
```
python -m venv %LOCALAPPDATA%\moki-tools\venv
%LOCALAPPDATA%\moki-tools\venv\Scripts\python -m pip install piper-tts
```
Descarga las voces (`.onnx` y `.onnx.json`) de https://huggingface.co/rhasspy/piper-voices en `%LOCALAPPDATA%\moki-tools\voices\`.

## Generar la voz
1. **Exportar el guion:** abre `tools/voice_script_exporter.tscn` y ejecútala con **F6**. Se crea `docs/voice/voice_script.tsv`.
2. **Probar con pocas frases:** `python tools/generate_voice.py --contains "letra A" --limit 10`
3. **Generar todo:** `python tools/generate_voice.py`. Las frases que ya tienen audio se omiten; con `--force` se regeneran.
   - Para otra voz o tono: `--model es_MX-ald-medium --pitch-factor 1.25 --force`.
4. **Frases que dependen del progreso:** al jugar en modo depuración, Narrator anota las frases sin audio en `%APPDATA%\Godot\app_userdata\Moki\voice_missing.tsv`. Para generarlas:
   ```
   python tools/generate_voice.py "%APPDATA%\Godot\app_userdata\Moki\voice_missing.tsv"
   ```

Alternativa de pago con más calidad: `--engine azure` (requiere `AZURE_SPEECH_KEY` y `AZURE_SPEECH_REGION`).
