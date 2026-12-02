"""Genera los audios de la voz de Moki (voz original, nunca imitando a un actor real).

HERRAMIENTA (no forma parte del juego).

Motores:
  piper  (por defecto) Voz neuronal LOCAL y gratuita (Piper, licencia MIT). No
         envía nada a internet. Se ejecuta con el Python de
         %LOCALAPPDATA%/moki-tools/venv (piper-tts, praat-parselmouth y
         soundfile); si se lanza con otro Python, el script se relanza solo con
         ese. Escribe OGG Vorbis (ligero para Android).
  azure  Azure Speech (servicio de pago con licencia comercial). Necesita las
         variables AZURE_SPEECH_KEY y AZURE_SPEECH_REGION. Escribe WAV.

Estilo Moki (piper): la frase se sintetiza con algo más de variación natural
(noise) y luego Praat ("Change gender", PSOLA) sube el tono y aclara el timbre
SIN acelerar el audio ni deformar la voz, y amplía la entonación. Por último se
recortan los silencios y se nivela el volumen.

Lee uno o más guiones TSV (clave<TAB>texto):
  - docs/voice/voice_script.tsv  (tools/voice_script_exporter.tscn)
  - %APPDATA%/Godot/app_userdata/Moki/voice_missing.tsv  (frases anotadas al jugar)
y escribe resources/education/voice/<clave>.ogg (o .wav con azure), que
Narrator reproduce solo. Al escribir una frase se borra su audio anterior en
otro formato (y su .import), para que no compitan.

Ejemplos:
  python tools/generate_voice.py --dry-run
  python tools/generate_voice.py --contains "letra A" --limit 10
  python tools/generate_voice.py
  python tools/generate_voice.py --pitch-factor 1.45 --force

Sin --force, las frases que ya tienen audio no se vuelven a generar.
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path
from xml.sax.saxutils import escape

PROJECT = Path(__file__).resolve().parent.parent
DEFAULT_INPUT = PROJECT / "docs" / "voice" / "voice_script.tsv"
DEFAULT_OUTPUT = PROJECT / "resources" / "education" / "voice"
TOOLS_DIR = Path(os.environ.get("LOCALAPPDATA", Path.home())) / "moki-tools"
TOOLS_PYTHON = TOOLS_DIR / "venv" / "Scripts" / "python.exe"
VOICES_DIR = TOOLS_DIR / "voices"
AZURE_FORMAT = "riff-24khz-16bit-mono-pcm"  # WAV: Godot no reproduce Ogg Opus
AUDIO_EXTENSIONS = (".wav", ".ogg", ".mp3")

# Estilo Moki aprobado (variante "D": voz de criatura pequeña, natural).
MOKI_STYLE = {
    "model": "es_MX-claude-high",
    "length_scale": 1.05,   # duración de los sonidos (>1 = más lento)
    "noise_scale": 0.75,    # variación de la voz (más = menos monótona)
    "noise_w": 0.9,         # variación del ritmo
    "pitch_factor": 1.55,   # cuánto sube el tono
    "formant_ratio": 1.17,  # timbre: >1 = cuerpo más pequeño
    "pitch_range": 1.45,    # amplitud de la entonación (>1 = más expresiva)
}
FALLBACK_PITCH_HZ = 125.0  # mediana de tono si una frase es demasiado corta para medirla
# Compresión Vorbis (0 = máxima calidad, 1 = mínimo tamaño). 0.85 ≈ 36 kbps: voz
# clara a 22 kHz mono y menos de la mitad de peso que el valor por defecto (APK).
OGG_COMPRESSION = 0.85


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


def existing_audio(folder: Path, key: str) -> list[Path]:
    return [folder / f"{key}{ext}" for ext in AUDIO_EXTENSIONS if (folder / f"{key}{ext}").exists()]


def remove_other_formats(folder: Path, key: str, keep: Path) -> None:
    for old in existing_audio(folder, key):
        if old == keep:
            continue
        old.unlink()
        imported = old.with_name(old.name + ".import")
        if imported.exists():
            imported.unlink()


# --- Piper (local) --------------------------------------------------------------

class MokiPiper:
    """Piper + Praat en el mismo proceso (el modelo se carga una sola vez)."""

    def __init__(self, args: argparse.Namespace) -> None:
        import numpy
        import parselmouth
        import soundfile
        from piper import PiperVoice, SynthesisConfig

        self.np = numpy
        self.parselmouth = parselmouth
        self.soundfile = soundfile
        model = Path(args.model)
        if model.suffix != ".onnx":
            model = VOICES_DIR / f"{args.model}.onnx"
        if not model.exists():
            raise SystemExit(f"No existe el modelo de voz: {model}")
        self.voice = PiperVoice.load(str(model))
        self.rate = self.voice.config.sample_rate
        self.config = SynthesisConfig(
            length_scale=args.length_scale, noise_scale=args.noise_scale, noise_w_scale=args.noise_w)
        self.args = args

    def synthesize(self, text: str, out: Path) -> None:
        np = self.np
        chunks = [chunk.audio_float_array for chunk in self.voice.synthesize(text, syn_config=self.config)]
        audio = np.concatenate(chunks).astype(np.float64)
        audio = self._moki_pitch(audio)
        audio = self._finish(audio)
        # Se escribe por bloques: libsndfile puede fallar al escribir OGG de una vez.
        with self.soundfile.SoundFile(out, "w", self.rate, 1, format="OGG", subtype="VORBIS",
                                      compression_level=OGG_COMPRESSION) as target:
            data = audio.astype(np.float32)
            for start in range(0, len(data), 4096):
                target.write(data[start:start + 4096])

    def _moki_pitch(self, audio):
        from parselmouth.praat import call
        sound = self.parselmouth.Sound(audio, sampling_frequency=self.rate)
        pitch = sound.to_pitch(pitch_floor=75, pitch_ceiling=500)
        median = call(pitch, "Get quantile", 0, 0, 0.5, "Hertz")
        if not median or median != median:  # sin tono medible (NaN)
            median = FALLBACK_PITCH_HZ
        changed = call(sound, "Change gender", 75, 500, self.args.formant_ratio,
                       median * self.args.pitch_factor, self.args.pitch_range, 1.0)
        return changed.values[0]

    def _finish(self, audio):
        """Recorta silencios, suaviza los bordes y nivela el volumen."""
        np = self.np
        peak = float(np.max(np.abs(audio))) if len(audio) else 0.0
        if peak <= 0.0:
            return audio
        voiced = np.where(np.abs(audio) > peak * 0.01)[0]
        pad = int(0.05 * self.rate)
        audio = audio[max(voiced[0] - pad, 0): voiced[-1] + pad * 3].copy()
        fade = min(int(0.01 * self.rate), len(audio) // 2)
        if fade > 0:
            audio[:fade] *= np.linspace(0.0, 1.0, fade)
            audio[-fade:] *= np.linspace(1.0, 0.0, fade)
        return audio / np.max(np.abs(audio)) * 0.89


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


def relaunch_with_tools_python() -> int | None:
    """Piper necesita el Python de moki-tools: si no es este, se relanza con aquel."""
    try:
        import numpy, parselmouth, soundfile, piper  # noqa: F401
        return None
    except ImportError:
        pass
    if not TOOLS_PYTHON.exists() or Path(sys.executable).resolve() == TOOLS_PYTHON.resolve():
        raise SystemExit("Faltan piper-tts, praat-parselmouth o soundfile (ver docs/voice/README.md).")
    return subprocess.run([str(TOOLS_PYTHON), str(Path(__file__).resolve()), *sys.argv[1:]]).returncode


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
    piper_group = parser.add_argument_group("piper (estilo Moki)")
    piper_group.add_argument("--model", default=MOKI_STYLE["model"], help="Modelo en moki-tools/voices o ruta .onnx")
    piper_group.add_argument("--length-scale", type=float, default=MOKI_STYLE["length_scale"])
    piper_group.add_argument("--noise-scale", type=float, default=MOKI_STYLE["noise_scale"])
    piper_group.add_argument("--noise-w", type=float, default=MOKI_STYLE["noise_w"])
    piper_group.add_argument("--pitch-factor", type=float, default=MOKI_STYLE["pitch_factor"])
    piper_group.add_argument("--formant-ratio", type=float, default=MOKI_STYLE["formant_ratio"])
    piper_group.add_argument("--pitch-range", type=float, default=MOKI_STYLE["pitch_range"])
    azure_group = parser.add_argument_group("azure")
    azure_group.add_argument("--voice", default="es-MX-MarinaNeural", help="Voz de Azure")
    azure_group.add_argument("--pitch", default="+12%", help="Tono (SSML), p. ej. +12%%")
    azure_group.add_argument("--rate", default="-8%", help="Velocidad (SSML), p. ej. -8%%")
    args = parser.parse_args()

    lines = read_script(args.inputs)
    extension = ".ogg" if args.engine == "piper" else ".wav"
    todo = {
        key: text
        for key, text in sorted(lines.items())
        if args.contains in text and (args.force or not (args.out / f"{key}{extension}").exists())
    }
    if args.limit > 0:
        todo = dict(list(todo.items())[: args.limit])
    characters = sum(len(text) for text in todo.values())
    print(f"{len(todo)} frases por generar ({characters} caracteres) de {len(lines)} en el guion.")
    if args.dry_run or not todo:
        return 0

    engine = None
    if args.engine == "piper":
        relaunched = relaunch_with_tools_python()
        if relaunched is not None:
            return relaunched
        engine = MokiPiper(args)
    args.out.mkdir(parents=True, exist_ok=True)
    failed: list[str] = []
    for index, (line_key, text) in enumerate(todo.items(), start=1):
        target = args.out / f"{line_key}{extension}"
        # Se escribe en un temporal y se mueve al final: nunca queda un audio a medias.
        try:
            with tempfile.TemporaryDirectory() as temp_dir:
                temp = Path(temp_dir) / f"line{extension}"
                if engine is not None:
                    engine.synthesize(text, temp)
                else:
                    azure_synthesize(text, temp, args.voice, args.pitch, args.rate)
                shutil.move(str(temp), str(target))
            remove_other_formats(args.out, line_key, target)
        except Exception as error:  # una frase con problemas no detiene el resto
            failed.append(line_key)
            print(f"[{index}/{len(todo)}] ERROR {line_key}: {error}", file=sys.stderr)
            continue
        print(f"[{index}/{len(todo)}] {line_key}  {text}")
    if failed:
        print(f"\n{len(failed)} frases fallaron: {', '.join(failed[:20])}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
