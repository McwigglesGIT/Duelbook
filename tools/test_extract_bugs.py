#!/usr/bin/env python3
"""Check that the SavedVariables extractor prints a usable bug report."""

from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
SAMPLE = ROOT / "tools" / "sample_DuelBook.lua"
SCRIPT = ROOT / "tools" / "extract_bugs.py"


def main() -> int:
    result = subprocess.run(
        [sys.executable, str(SCRIPT), str(SAMPLE)],
        check=False,
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        sys.stderr.write(result.stderr)
        return result.returncode
    out = result.stdout
    needed = [
        "# DuelBook bug report",
        "Rated Sign up stayed on Waiting after the round started.",
        "### Issue 1 (2x)",
        "DuelBook debug throw: deliberate test error",
        "Paste this at github.com/McwigglesGIT/Duelbook/issues/new",
    ]
    missing = [item for item in needed if item not in out]
    if missing:
        sys.stderr.write("Extractor output missing:\n- " + "\n- ".join(missing) + "\n")
        sys.stderr.write(out)
        return 1
    print("extract_bugs sample test passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
