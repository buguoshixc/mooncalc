from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
out=ROOT/"corpus"/"cases"/("base"+".json")
out.write_text("{}")
