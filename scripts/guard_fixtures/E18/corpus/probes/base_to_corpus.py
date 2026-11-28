import json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
CASES=ROOT/"_build/converted"
EXCLUDED={}
EXCLUDED.update({"probe-hide":"clarification: stable research; base.results.json"})
def main():
 data=json.loads((ROOT/"corpus/probes/base.results.json").read_text())
 for p in data:
  if p["id"] in EXCLUDED: continue
if __name__=="__main__": main()
