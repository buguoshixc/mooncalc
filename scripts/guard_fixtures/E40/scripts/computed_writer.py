from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def emit(path):
    path.write_text("{}")
emit(ROOT/"corpus"/"cases"/"base.json")
