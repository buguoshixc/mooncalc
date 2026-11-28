import json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
EXCLUDED={}
def blocked(pid): return pid=="probe-hide"
def main():
 for p in json.loads((ROOT/"corpus/probes/base.results.json").read_text()):
  if blocked(p["id"]): continue
if __name__=="__main__": main()
