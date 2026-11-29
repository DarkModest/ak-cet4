"""Sync canonical CET-4 papers into apps/ak_cet4/assets/papers/."""
from __future__ import annotations

import argparse
import hashlib
from pathlib import Path
import shutil
import sys

REPO_ROOT = Path(__file__).resolve().parent.parent
SRC_DIR = REPO_ROOT / "papers"
DST_DIR = REPO_ROOT / "apps" / "ak_cet4" / "assets" / "papers"


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def collect_sources() -> list[Path]:
    files = [SRC_DIR / "papers_index.json"]
    files.extend(sorted(SRC_DIR.glob("*/*.txt")))
    return [p for p in files if p.is_file()]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()
    sources = collect_sources()
    expected = {p.relative_to(SRC_DIR): p for p in sources}
    if args.check:
        stale = [str(r) for r, s in expected.items() if not (DST_DIR / r).is_file() or sha256(DST_DIR / r) != sha256(s)]
        extra = [str(p.relative_to(DST_DIR)) for p in DST_DIR.rglob("*") if p.is_file() and p.relative_to(DST_DIR) not in expected]
        if stale or extra:
            print(f"OUT OF SYNC: stale={len(stale)}, extra={len(extra)}")
            return 1
        print(f"SYNC OK: {len(expected)} files")
        return 0
    staging = DST_DIR.parent / f".{DST_DIR.name}_staging"
    if staging.exists():
        shutil.rmtree(staging)
    try:
        for rel, src in expected.items():
            dst = staging / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, dst)
        if DST_DIR.exists():
            shutil.rmtree(DST_DIR)
        staging.rename(DST_DIR)
    finally:
        if staging.exists():
            shutil.rmtree(staging)
    print(f"Synced {len(expected)} files to {DST_DIR}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
