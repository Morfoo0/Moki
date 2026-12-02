"""Importa audios de la voz de Moki generados a mano (p. ej. en una web).

HERRAMIENTA (no forma parte del juego). Solo usa la biblioteca estándar de Python.

Cada audio descargado debe llevar en su nombre el número de la frase de
docs/voice/voice_numbered.tsv (o frases_moki.csv): "0001.mp3", "Moki 0001.wav",
"0001 - Hola.mp3"... Se toma el primer grupo de dígitos del nombre.

El audio se copia a resources/education/voice/<clave>.<ext>, que es lo que
Narrator reproduce. Si esa frase ya tenía audio con otra extensión (p. ej. el
.wav de prueba de Piper), ese archivo y su .import se borran para que no
compitan (Narrator prueba .wav antes que .mp3).

Ejemplos:
  python tools/import_voice.py "C:/Users/yo/Downloads/moki" --dry-run
  python tools/import_voice.py "C:/Users/yo/Downloads/moki"

Después abre el proyecto en Godot para que importe los audios nuevos.
"""

from __future__ import annotations

import argparse
import re
import shutil
import sys
from pathlib import Path

PROJECT = Path(__file__).resolve().parent.parent
NUMBERED = PROJECT / "docs" / "voice" / "voice_numbered.tsv"
VOICE_DIR = PROJECT / "resources" / "education" / "voice"
EXTENSIONS = (".wav", ".ogg", ".mp3")
NUMBER = re.compile(r"\d+")


def read_numbers(path: Path) -> dict[int, tuple[str, str]]:
    """número -> (clave, texto)"""
    if not path.exists():
        raise SystemExit(f"No existe {path}. Exporta antes el guion (tools/voice_script_exporter.tscn).")
    result: dict[int, tuple[str, str]] = {}
    for row in path.read_text(encoding="utf-8").splitlines()[1:]:
        parts = row.split("\t")
        if len(parts) >= 5 and parts[0].isdigit():
            result[int(parts[0])] = (parts[1], parts[4])
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folder", type=Path, help="Carpeta con los audios descargados")
    parser.add_argument("--dry-run", action="store_true", help="Solo muestra lo que haría")
    parser.add_argument("--list", type=Path, default=NUMBERED, help="Lista numerada (voice_numbered.tsv)")
    args = parser.parse_args()

    numbers = read_numbers(args.list)
    if not args.folder.is_dir():
        raise SystemExit(f"No existe la carpeta {args.folder}")

    imported: list[int] = []
    unknown: list[str] = []
    duplicated: list[str] = []
    seen: dict[int, str] = {}
    for source in sorted(args.folder.iterdir()):
        if not source.is_file() or source.suffix.lower() not in EXTENSIONS:
            continue
        match = NUMBER.search(source.stem)
        number = int(match.group()) if match else -1
        if number not in numbers:
            unknown.append(source.name)
            continue
        if number in seen:
            duplicated.append(f"{source.name} (el {number:04d} ya vino en {seen[number]})")
            continue
        seen[number] = source.name
        key, text = numbers[number]
        extension = source.suffix.lower()
        target = VOICE_DIR / f"{key}{extension}"
        print(f"{number:04d} {source.name} -> {target.name}  «{text[:60]}»")
        if not args.dry_run:
            VOICE_DIR.mkdir(parents=True, exist_ok=True)
            for other in EXTENSIONS:
                if other == extension:
                    continue
                old = VOICE_DIR / f"{key}{other}"
                for stale in (old, old.with_name(old.name + ".import")):
                    if stale.exists():
                        stale.unlink()
                        print(f"     reemplaza {stale.name}")
            shutil.copyfile(source, target)
        imported.append(number)

    missing = sorted(set(numbers) - set(imported))
    print()
    print(f"{'Se importarían' if args.dry_run else 'Importados'}: {len(imported)} de {len(numbers)} frases.")
    if unknown:
        print(f"Sin número válido ({len(unknown)}): " + ", ".join(unknown[:20]) + (" ..." if len(unknown) > 20 else ""))
    if duplicated:
        print(f"Repetidos, ignorados ({len(duplicated)}): " + "; ".join(duplicated[:10]))
    print(f"Faltan {len(missing)} frases" + (f" (primeras: {', '.join(f'{n:04d}' for n in missing[:15])})" if missing else "."))
    return 0


if __name__ == "__main__":
    sys.exit(main())
