#!/usr/bin/env python3
"""Convert Q3 real-Excel CSE edge probes without computing expectations."""
import importlib.util
from pathlib import Path

SPEC = importlib.util.spec_from_file_location("m16_to_corpus", Path(__file__).with_name("m16_to_corpus.py"))
M16 = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M16)


def main():
    M16.EXCLUDED = {}
    M16.convert("q3_cse_edges", tag="q3")


if __name__ == "__main__":
    main()
