"""Genera los audios de la voz de Moki (voz original, nunca imitando a un actor real).

HERRAMIENTA (no forma parte del juego). Solo usa la biblioteca estándar de Python.

Motores:
  piper  (por defecto) Voz neuronal LOCAL y gratuita (Piper, licencia MIT). No
         envía nada a internet. Necesita el ejecutable de piper-tts y un modelo
         .onnx (ver docs/voice/README.md).
  azure  Azure Speech (servicio de pago con licencia comercial). Necesita las
         variables AZURE_SPEECH_KEY y AZURE_SPEECH_REGION.

Lee uno o más guiones TSV (clave<TAB>texto):
  - docs/voice/voice_script.tsv  (tools/voice_script_exporter.tscn)
  - %APPDATA%/Godot/app_userdata/Moki/voice_missing.tsv  (frases anotadas al jugar)
y escribe resources/education/voice/<clave>.wav, que Narrator reproduce solo.

Ejemplos:
  python tools/generate_voice.py --dry-run
  python tools/generate_voice.py --contains "letra A" --limit 10
  python tools/generate_voice.py
  python tools/generate_voice.py --model es_MX-ald-medium --pitch-factor 1.2 --force

Sin --force, las frases que ya tienen audio no se vuelven a generar.
"""

from __future__ import annotations

import argparse
import array
import os
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
import wave
from pathlib import Path
from xml.sax.saxutils import escape

PROJECT = Path(__file__).resolve().parent.parent
DEFAULT_INPUT = PROJECT / "docs" / "voice" / "voice_script.tsv"
DEFAULT_OUTPUT = PROJECT / "resources" / "education" / "voice"
TOOLS_DIR = Path(os.environ.get("LOCALAPPDATA", Path.home())) / "moki-tools"
DEFAULT_PIPER = TOOLS_DIR / "venv" / "Scripts" / "piper.exe"
VOICES_DIR = TOOLS_DIR / "voices"
AZURE_FORMAT = "riff-24khz-16bit-mono-pcm"  # WAV: Godot no reproduce Ogg Opus


def read_script(paths: list[Path]) -> dict[str, str]:
    lines: dict[str, str] = {}
    for path in paths:
        if not path.exists():
            print(f"Aviso: no existe {path}", file=sys.stderr)
            continue
        for row in path.read_text(encoding="utf-8").splitlines()[1:]:
            key, _, text = row.partition("\t")
            if key and text.strip():
                lines[key.strip()] = text.strip()
    return lines


# --- Piper (local) --------------------------------------------------------------

def resolve_model(model: str) -> Path:
    path = Path(model)
    if path.suffix != ".onnx":
        path = VOICES_DIR / f"{model}.onnx"
    if not path.exists():
        raise SystemExit(f"No existe el modelo de voz: {path}")
    return path


def piper_synthesize(text: str, out: Path, piper: Path, model: Path, length_scale: float, pitch_factor: float) -> None:
    subprocess.run(
        [str(piper), "--model", str(model), "--length-scale", str(length_scale), "--output-file", str(out)],
        input=text.encode("utf-8"), check=True, capture_output=True,
    )
    if pitch_factor != 1.0:
        pitch_up(out, pitch_factor)


def pitch_up(path: Path, factor: float) -> None:
    """Sube el tono remuestreando (también acelera; se compensa con --length-scale)."""
    with wave.open(str(path)) as source:
        params = source.getparams()
        samples = array.array("h", source.readframes(source.getnframes()))
    count = int(len(samples) / factor)
    last = len(samples) - 1
    result = array.array("h", bytes(count * 2))
    for index in range(count):
        position = index * factor
        base = int(position)
        fraction = position - base
        a = samples[base]
        b = samples[min(base + 1, last)]
        result[index] = int(a + (b - a) * fraction)
    with wave.open(str(path), "wb") as target:
        target.setparams(params)
        target.writeframes(result.tobytes())


# --- Azure (servicio) -----------------------------------------------------------

def azure_synthesize(text: str, out: Path, voice: str, pitch: str, rate: str) -> None:
    key = os.environ.get("AZURE_SPEECH_KEY", "")
    region = os.environ.get("AZURE_SPEECH_REGION", "")
    if not key or not region:
        raise SystemExit("Faltan las variables AZURE_SPEECH_KEY y AZURE_SPEECH_REGION.")
    body = (
        '<speak version="1.0" xml:lang="es-MX" xmlns="http://www.w3.org/2001/10/synthesis">'
        f'<voice name="{escape(voice)}"><prosody pitch="{escape(pitch)}" rate="{escape(rate)}">'
        f"{escape(text)}</prosody></voice></speak>"
    ).encode("utf-8")
    request = urllib.request.Request(
        f"https://{region}.tts.speech.microsoft.com/cognitiveservices/v1",
        data=body,
        method="POST",
        headers={
            "Ocp-Apim-Subscription-Key": key,
            "Content-Type": "application/ssml+xml",
            "X-Microsoft-OutputFormat": AZURE_FORMAT,
            "User-Agent": "moki-voice-tool",
        },
    )
    for attempt in range(5):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                out.write_bytes(response.read())
                return
        except urllib.error.HTTPError as error:
            if error.code == 429 and attempt < 4:  # límite de peticiones: esperar y reintentar
                time.sleep(2 ** attempt)
                continue
            raise
    raise RuntimeError("Sin respuesta del servicio")


def main() -> int:
    sys.stdout.reconfigure(errors="replace")  # la consola de Windows no muestra todos los caracteres
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("inputs", nargs="*", type=Path, default=[DEFAULT_INPUT], help="Guiones TSV")
    parser.add_argument("--out", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--engine", choices=["piper", "azure"], default="piper")
    parser.add_argument("--contains", default="", help="Solo frases que contengan este texto")
    parser.add_argument("--limit", type=int, default=0, help="Máximo de frases a generar (0 = todas)")
    parser.add_argument("--force", action="store_true", help="Regenerar aunque ya exista el audio")
    parser.add_argument("--dry-run", action="store_true", help="Solo contar frases y caracteres")
    piper_group = parser.add_argument_group("piper")
    piper_group.add_argument("--piper", type=Path, default=DEFAULT_PIPER, help="Ejecutable de piper-tts")
    piper_group.add_argument("--model", default="es_MX-claude-high", help="Nombre del modelo en moki-tools/voices o ruta .onnx")
    piper_group.add_argument("--length-scale", type=float, default=1.18, help="Duración de los sonidos (>1 = más lento)")
    piper_group.add_argument("--pitch-factor", type=float, default=1.18, help="Subida de tono (1 = sin cambio)")
    azure_group = parser.add_argument_group("azure")
    azure_group.add_argument("--voice", default="es-MX-MarinaNeural", help="Voz de Azure")
    azure_group.add_argument("--pitch", default="+12%", help="Tono (SSML), p. ej. +12%%")
    azure_group.add_argument("--rate", default="-8%", help="Velocidad (SSML), p. ej. -8%%")
    args = parser.parse_args()

    lines = read_script(args.inputs)
    todo = {
        key: text
        for key, text in sorted(lines.items())
        if args.contains in text and (args.force or not (args.out / f"{key}.wav").exists())
    }
    if args.limit > 0:
        todo = dict(list(todo.items())[: args.limit])
    characters = sum(len(text) for text in todo.values())
    print(f"{len(todo)} frases por generar ({characters} caracteres) de {len(lines)} en el guion.")
    if args.dry_run or not todo:
        return 0

    model = resolve_model(args.model) if args.engine == "piper" else None
    if args.engine == "piper" and not args.piper.exists():
        raise SystemExit(f"No existe el ejecutable de Piper: {args.piper}")
    args.out.mkdir(parents=True, exist_ok=True)
    for index, (line_key, text) in enumerate(todo.items(), start=1):
        target = args.out / f"{line_key}.wav"
        # Se escribe en un temporal y se mueve al final: nunca queda un WAV a medias.
        with tempfile.TemporaryDirectory() as temp_dir:
            temp = Path(temp_dir) / "line.wav"
            if args.engine == "piper":
                piper_synthesize(text, temp, args.piper, model, args.length_scale, args.pitch_factor)
            else:
                azure_synthesize(text, temp, args.voice, args.pitch, args.rate)
            shutil.move(str(temp), str(target))
        print(f"[{index}/{len(todo)}] {line_key}  {text}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
