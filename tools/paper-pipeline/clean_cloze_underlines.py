"""Clean residual cloze underlines in canonical paper files."""

from __future__ import annotations

import argparse
from pathlib import Path
import re
import sys

PIPELINE_DIR = Path(__file__).resolve().parent
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

from build_corpus import normalize_cloze_blanks_text
from validate_corpus import DEFAULT_PAPERS_DIR, atomic_write_text

CLOZE_SECTION_RE = re.compile(
    r"(^===\s*READING:Cloze\s*===\r?\n)(.*?)(?=\r?\n===\s*.+?\s*===|\Z)",
    re.MULTILINE | re.DOTALL,
)
BLANK_NUM_RE = re.compile(r"\[(2[6-9]|3[0-5])\]")


def clean_paper_text(text: str) -> tuple[str, bool, str, str]:
    match = CLOZE_SECTION_RE.search(text)
    if not match:
        return text, False, "", ""

    body = match.group(2)
    stripped = body.strip()
    if not stripped:
        return text, False, "", ""

    cleaned = normalize_cloze_blanks_text(stripped)
    if cleaned == stripped:
        return text, False, stripped, cleaned

    before_blanks = set(BLANK_NUM_RE.findall(stripped))
    after_blanks = set(BLANK_NUM_RE.findall(cleaned))
    missing = sorted(before_blanks - after_blanks)
    if missing:
        raise ValueError(f"Cloze cleanup dropped blank(s): {missing}")

    leading = body[: len(body) - len(body.lstrip())]
    trailing = body[len(body.rstrip()) :]
    updated = (
        text[: match.start(2)]
        + leading
        + cleaned
        + trailing
        + text[match.end(2) :]
    )
    return updated, True, stripped, cleaned


def _sample_snippet(before: str, after: str, radius: int = 24) -> tuple[str, str]:
    idx = 0
    limit = min(len(before), len(after))
    while idx < limit and before[idx] == after[idx]:
        idx += 1
    start = max(0, idx - radius)
    return (
        before[start : idx + radius].replace("\n", " "),
        after[start : idx + radius].replace("\n", " "),
    )


def run(args: argparse.Namespace) -> int:
    papers_dir = Path(args.papers_dir)
    if not papers_dir.is_dir():
        print(f"ERROR: papers directory not found: {papers_dir}", file=sys.stderr)
        return 1

    txt_files = sorted(papers_dir.rglob("*.txt"))
    changed_files: list[Path] = []
    samples: list[tuple[Path, str, str]] = []

    for path in txt_files:
        raw = path.read_text(encoding="utf-8")
        try:
            updated, changed, before, after = clean_paper_text(raw)
        except ValueError as exc:
            print(f"ERROR: {path.relative_to(papers_dir)}: {exc}", file=sys.stderr)
            return 1
        if not changed:
            continue

        changed_files.append(path)
        if len(samples) < 5:
            b_snip, a_snip = _sample_snippet(before, after)
            samples.append((path.relative_to(papers_dir), b_snip, a_snip))
        if not args.dry_run and not args.check:
            atomic_write_text(path, updated.replace("\r\n", "\n"))

    mode = "CHECK" if args.check else ("DRY-RUN" if args.dry_run else "CLEANED")
    print(
        f"[{mode}] scanned={len(txt_files)} changed={len(changed_files)} "
        f"(all [26]-[35] blanks verified)"
    )
    for rel, b_snip, a_snip in samples:
        print(f"  sample {rel}: {b_snip!r} -> {a_snip!r}")

    if args.check and changed_files:
        return 1
    return 0


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Normalize residual cloze underlines in canonical papers."
    )
    parser.add_argument("--papers-dir", default=str(DEFAULT_PAPERS_DIR))
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--check", action="store_true")
    return parser.parse_args(argv)


if __name__ == "__main__":
    raise SystemExit(run(parse_args()))
