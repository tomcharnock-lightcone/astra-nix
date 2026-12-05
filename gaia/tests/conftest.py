"""Make the analysis's modules importable from the tests: the top's src/ and the search's."""

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
for folder in (ROOT / "src", ROOT / "search" / "src"):
    sys.path.insert(0, str(folder))
