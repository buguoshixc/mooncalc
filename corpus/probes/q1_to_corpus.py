#!/usr/bin/env python3
"""Convert Q1 real-Excel MAP probes without computing expected values."""
import importlib.util
from pathlib import Path

SPEC = importlib.util.spec_from_file_location("m34_to_corpus", Path(__file__).with_name("m34_to_corpus.py"))
M34 = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M34)


def main():
    M34.EXCLUDED = {}
    M34.convert("q1_map_shapes", tag="q1")
    M34.convert("q1_map_diff", tag="q1")


if __name__ == "__main__":
    main()
