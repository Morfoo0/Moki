"""Genera los sonidos ambientales de Moki (bucles originales, creados por código).

HERRAMIENTA (no forma parte del juego). Usa numpy y soundfile del entorno
%LOCALAPPDATA%/moki-tools/venv (el mismo de la voz); si se lanza con otro
Python, se relanza solo con ese.

Cada ambiente es un bucle de LOOP_SECONDS sin corte: el ruido se crea y se
filtra en el dominio de la frecuencia sobre todo el bucle (es circular), las
modulaciones lentas tienen periodos que dividen el bucle y los sonidos sueltos
(pájaros, grillos...) que pasan del final continúan al principio.

Escribe assets/audio/ambience/<nombre>.ogg (OGG Vorbis mono, 22 kHz).
Semilla fija: generar dos veces da el mismo resultado.

Ejemplos:
  python tools/generate_ambience.py                 # los tres ambientes
  python tools/generate_ambience.py bosque --out muestras_ambiente
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
from pathlib import Path

PROJECT = Path(__file__).resolve().parent.parent
DEFAULT_OUTPUT = PROJECT / "assets" / "audio" / "ambience"
TOOLS_PYTHON = Path(os.environ.get("LOCALAPPDATA", Path.home())) / "moki-tools" / "venv" / "Scripts" / "python.exe"
RATE = 22050
LOOP_SECONDS = 60
OGG_COMPRESSION = 0.6
PEAK = 0.6  # margen: el volumen real lo decide el juego (Ambience.volume_db)


def relaunch_with_tools_python() -> int | None:
    try:
        import numpy, soundfile  # noqa: F401
        return None
    except ImportError:
        pass
    if not TOOLS_PYTHON.exists() or Path(sys.executable).resolve() == TOOLS_PYTHON.resolve():
        raise SystemExit("Faltan numpy o soundfile (ver docs/voice/README.md, entorno moki-tools).")
    return subprocess.run([str(TOOLS_PYTHON), str(Path(__file__).resolve()), *sys.argv[1:]]).returncode


class Loop:
    """Utilidades para construir un bucle circular de LOOP_SECONDS."""

    def __init__(self, seed: int) -> None:
        import numpy as np
        self.np = np
        self.rng = np.random.default_rng(seed)
        self.n = RATE * LOOP_SECONDS
        self.t = np.arange(self.n) / RATE
        self.freqs = np.fft.rfftfreq(self.n, 1.0 / RATE)

    def noise(self, low: float, high: float, tilt: float = 0.5):
        """Ruido filtrado entre low y high Hz; tilt 0.5 = rosa, 1.0 = marrón."""
        np = self.np
        spectrum = np.fft.rfft(self.rng.standard_normal(self.n))
        f = np.maximum(self.freqs, 1.0)
        gain = f ** -tilt
        gain *= 1.0 / (1.0 + (low / f) ** 4)       # paso alto suave
        gain *= 1.0 / (1.0 + (f / high) ** 4)      # paso bajo suave
        signal = np.fft.irfft(spectrum * gain, self.n)
        return signal / np.max(np.abs(signal))

    def sway(self, depth: float, cycles: tuple[int, ...] = (1, 3, 7), floor: float = 0.0):
        """Vaivén lento (0-1) con periodos que caben exactos en el bucle."""
        np = self.np
        curve = np.zeros(self.n)
        for count in cycles:
            curve += np.sin(2 * np.pi * count * self.t / LOOP_SECONDS + self.rng.uniform(0, 2 * np.pi)) / len(cycles)
        curve = (curve - curve.min()) / (curve.max() - curve.min())
        return floor + (1.0 - floor) * (1.0 - depth + depth * curve)

    def place(self, target, sound, start: int) -> None:
        """Suma un sonido en "start"; lo que pase del final sigue al principio."""
        idx = (start + self.np.arange(len(sound))) % self.n
        self.np.add.at(target, idx, sound)

    def envelope(self, length: int, attack: float = 0.15, release: float = 0.5):
        np = self.np
        a = max(1, int(length * attack))
        r = max(1, int(length * release))
        env = np.ones(length)
        env[:a] = np.sin(np.linspace(0, np.pi / 2, a)) ** 2
        env[-r:] = np.cos(np.linspace(0, np.pi / 2, r)) ** 2
        return env

    def lowpass(self, signal, cutoff: float):
        np = self.np
        spectrum = np.fft.rfft(signal)
        spectrum *= 1.0 / (1.0 + (np.maximum(self.freqs, 1.0) / cutoff) ** 4)
        return np.fft.irfft(spectrum, self.n)

    # --- Sonidos sueltos ---------------------------------------------------------

    def chirp(self, f0: float, f1: float, seconds: float, vibrato: float = 0.0):
        np = self.np
        count = int(seconds * RATE)
        k = np.linspace(0, 1, count)
        shape = k ** 0.7
        freq = f0 + (f1 - f0) * shape
        if vibrato:
            freq = freq * (1 + vibrato * np.sin(2 * np.pi * 35 * k * seconds))
        phase = 2 * np.pi * np.cumsum(freq) / RATE
        tone = np.sin(phase) + 0.18 * np.sin(2 * phase)
        return tone * self.envelope(count, 0.2, 0.55)

    def bird_phrase(self, base: float):
        """Un pajarito: 2-6 gorjeos con algo de variación."""
        np = self.np
        rng = self.rng
        parts = []
        for _ in range(rng.integers(2, 7)):
            rise = rng.choice([1.0, -1.0])
            f0 = base * rng.uniform(0.85, 1.15)
            f1 = f0 * (1 + rise * rng.uniform(0.15, 0.45))
            parts.append(self.chirp(f0, f1, rng.uniform(0.05, 0.13), vibrato=rng.uniform(0, 0.03)))
            parts.append(np.zeros(int(rng.uniform(0.03, 0.12) * RATE)))
        return np.concatenate(parts)

    def birds(self, per_minute: int, bases: tuple[float, ...], level: float, distance_cutoff: float = 0.0):
        np = self.np
        out = np.zeros(self.n)
        for _ in range(per_minute):
            phrase = self.bird_phrase(float(self.rng.choice(bases))) * level * self.rng.uniform(0.4, 1.0)
            self.place(out, phrase, int(self.rng.uniform(0, self.n)))
        return self.lowpass(out, distance_cutoff) if distance_cutoff else out

    def crickets(self, level: float):
        """Grillos: trinos cortos y regulares, suaves."""
        np = self.np
        out = np.zeros(self.n)
        for voice_index in range(3):
            carrier = self.rng.uniform(4200, 5200)
            pulse_len = int(0.018 * RATE)
            k = np.arange(pulse_len) / RATE
            pulse = np.sin(2 * np.pi * carrier * k) * np.hanning(pulse_len)
            period = self.rng.uniform(0.9, 1.6)
            start = self.rng.uniform(0, period)
            amp = level * self.rng.uniform(0.5, 1.0)
            while start < LOOP_SECONDS:
                for p in range(int(self.rng.integers(3, 6))):
                    self.place(out, pulse * amp, int((start + p * 0.032) * RATE))
                start += period * self.rng.uniform(0.85, 1.15)
        return out * self.sway(0.5, (2, 5))

    def bee(self, level: float):
        """Un zumbido lejano que pasa (sube y baja)."""
        np = self.np
        seconds = self.rng.uniform(3.0, 5.0)
        count = int(seconds * RATE)
        k = np.arange(count) / RATE
        freq = self.rng.uniform(190, 240) * (1 + 0.02 * np.sin(2 * np.pi * 6 * k))
        phase = 2 * np.pi * np.cumsum(freq) / RATE
        buzz = sum(np.sin(h * phase) / h for h in range(1, 7))
        return buzz * np.hanning(count) * level


# --- Ambientes --------------------------------------------------------------------

def bosque(loop: Loop):
    breeze = loop.noise(80, 1400, 0.6) * loop.sway(0.65) * 0.55
    leaves = loop.noise(1800, 6500, 0.3) * loop.sway(0.85, (2, 5, 11)) ** 2 * 0.12
    stream = loop.noise(400, 2500, 0.4) * (0.8 + 0.2 * loop.noise(0.5, 8, 0.0)) * 0.06
    birds = loop.birds(14, (2600.0, 3300.0, 4100.0), 0.22)
    return breeze + leaves + stream + birds


def pradera(loop: Loop):
    np = loop.np
    breeze = loop.noise(70, 1100, 0.6) * loop.sway(0.6) * 0.5
    grass = loop.noise(2500, 7000, 0.3) * loop.sway(0.7, (3, 8)) ** 2 * 0.07
    crickets = loop.crickets(0.05)
    birds = loop.birds(6, (2900.0, 3800.0), 0.16)
    bees = np.zeros(loop.n)
    for _ in range(3):
        loop.place(bees, loop.bee(0.035), int(loop.rng.uniform(0, loop.n)))
    return breeze + grass + crickets + birds + bees


def interior(loop: Loop):
    room = loop.noise(30, 350, 1.0) * 0.25
    air = loop.noise(200, 2500, 0.6) * loop.sway(0.4) * 0.05
    window_birds = loop.birds(8, (2600.0, 3400.0), 0.12, distance_cutoff=2200.0)
    return room + air + window_birds


AMBIENCES = {"bosque": (bosque, 11), "pradera": (pradera, 23), "interior": (interior, 37)}


def write(path: Path, audio) -> None:
    import numpy as np
    import soundfile as sf
    audio = audio - np.mean(audio)
    audio = audio / np.max(np.abs(audio)) * PEAK
    data = audio.astype(np.float32)
    with sf.SoundFile(path, "w", RATE, 1, format="OGG", subtype="VORBIS", compression_level=OGG_COMPRESSION) as target:
        for start in range(0, len(data), 4096):  # por bloques: libsndfile falla con OGG grandes de una vez
            target.write(data[start:start + 4096])


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*", help=f"Ambientes a generar (por defecto todos: {', '.join(AMBIENCES)})")
    parser.add_argument("--out", type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()
    unknown = [name for name in args.names if name not in AMBIENCES]
    if unknown:
        parser.error(f"ambiente desconocido: {', '.join(unknown)}")
    relaunched = relaunch_with_tools_python()
    if relaunched is not None:
        return relaunched
    args.out.mkdir(parents=True, exist_ok=True)
    for name in args.names or list(AMBIENCES):
        build, seed = AMBIENCES[name]
        path = args.out / f"{name}.ogg"
        write(path, build(Loop(seed)))
        print(f"{name}: {path} ({path.stat().st_size // 1024} KB)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
