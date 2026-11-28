"""Convert modern CET-4 Word .doc papers (>= 2016.06) to .docx via LibreOffice."""

from __future__ import annotations

import argparse
from dataclasses import asdict, dataclass
import json
from pathlib import Path
import subprocess
import time
import zipfile


DEFAULT_SPARSE_ROOT = Path(
    r"C:\Users\Dark_Modest\.gemini\antigravity\brain\a81b120d-0488-43b5-a0c9-784aee34deef\scratch\cet46-sparse\四级真题"
)
DEFAULT_CACHE_ROOT = Path(
    r"C:\Users\Dark_Modest\.gemini\antigravity\brain\a81b120d-0488-43b5-a0c9-784aee34deef\scratch\phase1_cache"
)
DEFAULT_SOFFICE = Path(r"C:\Program Files\LibreOffice\program\soffice.COM")
MIN_SESSION = "2016.06"


@dataclass(frozen=True)
class DocConversionRecord:
    """Outcome record for a single .doc conversion."""

    session: str
    source: str
    output: str
    status: str
    valid: bool
    size_bytes: int
    elapsed_s: float
    error: str | None = None


def is_valid_docx(path: Path) -> bool:
    """Return True when path is a readable ZIP archive containing word/document.xml."""
    if not path.is_file() or path.stat().st_size == 0:
        return False
    try:
        with zipfile.ZipFile(path, "r") as zf:
            return "word/document.xml" in zf.namelist()
    except (zipfile.BadZipFile, OSError):
        return False


def discover_doc_files(sparse_root: Path, min_session: str = MIN_SESSION) -> list[tuple[str, Path]]:
    """Collect (session, .doc path) pairs for sessions >= min_session."""
    if not sparse_root.is_dir():
        raise FileNotFoundError(f"Sparse root not found: {sparse_root}")

    items: list[tuple[str, Path]] = []
    for session_dir in sorted(sparse_root.iterdir()):
        if not session_dir.is_dir() or session_dir.name < min_session:
            continue
        word_dir = session_dir / "真题Word"
        if not word_dir.is_dir():
            continue
        for doc_path in sorted(word_dir.iterdir()):
            if (
                doc_path.is_file()
                and doc_path.suffix.lower() == ".doc"
                and not doc_path.name.startswith("~$")
            ):
                items.append((session_dir.name, doc_path))
    return items


def convert_one(
    session: str,
    doc_path: Path,
    out_dir: Path,
    soffice: Path,
    force: bool = False,
) -> DocConversionRecord:
    """Convert one .doc file to .docx and validate its ZIP structure."""
    out_dir.mkdir(parents=True, exist_ok=True)
    expected_out = out_dir / f"{doc_path.stem}.docx"
    stripped_out = out_dir / f"{doc_path.stem.strip()}.docx"

    existing = expected_out if expected_out.exists() else (stripped_out if stripped_out.exists() else None)
    if (
        not force
        and existing is not None
        and existing.stat().st_mtime >= doc_path.stat().st_mtime
        and is_valid_docx(existing)
    ):
        return DocConversionRecord(
            session=session,
            source=str(doc_path),
            output=str(existing),
            status="skipped",
            valid=True,
            size_bytes=existing.stat().st_size,
            elapsed_s=0.0,
        )

    t0 = time.perf_counter()
    cmd = [
        str(soffice),
        "--headless",
        "--convert-to",
        "docx",
        "--outdir",
        str(out_dir),
        str(doc_path),
    ]
    proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
    elapsed = round(time.perf_counter() - t0, 3)

    actual_out = expected_out if expected_out.exists() else (stripped_out if stripped_out.exists() else expected_out)
    valid = proc.returncode == 0 and is_valid_docx(actual_out)
    error = None
    if not valid:
        stderr = (proc.stderr or "").strip()
        stdout = (proc.stdout or "").strip()
        error = stderr or stdout or f"soffice exit={proc.returncode}, valid={is_valid_docx(actual_out)}"

    return DocConversionRecord(
        session=session,
        source=str(doc_path),
        output=str(actual_out),
        status="converted" if valid else "failed",
        valid=valid,
        size_bytes=actual_out.stat().st_size if actual_out.exists() else 0,
        elapsed_s=elapsed,
        error=error,
    )


def run_conversion(
    sparse_root: Path,
    cache_root: Path,
    soffice: Path,
    force: bool = False,
) -> dict:
    """Convert all eligible .doc files and write docx_manifest.json."""
    if not soffice.is_file():
        raise FileNotFoundError(f"LibreOffice executable not found: {soffice}")

    t_start = time.perf_counter()
    docx_root = cache_root / "docx"
    items = discover_doc_files(sparse_root)
    records = [
        convert_one(session, doc_path, docx_root / session, soffice, force=force)
        for session, doc_path in items
    ]
    total_elapsed = round(time.perf_counter() - t_start, 3)

    converted = sum(1 for r in records if r.status == "converted")
    skipped = sum(1 for r in records if r.status == "skipped")
    failed = sum(1 for r in records if r.status == "failed")

    manifest = {
        "sparse_root": str(sparse_root),
        "cache_root": str(cache_root),
        "min_session": MIN_SESSION,
        "total_files": len(records),
        "converted": converted,
        "skipped": skipped,
        "failed": failed,
        "elapsed_s": total_elapsed,
        "records": [asdict(r) for r in records],
    }

    manifest_path = cache_root / "docx_manifest.json"
    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = manifest_path.with_suffix(".json.tmp")
    tmp_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    tmp_path.replace(manifest_path)
    return manifest


def parse_args() -> argparse.Namespace:
    """Parse CLI arguments."""
    parser = argparse.ArgumentParser(description="Convert CET-4 .doc papers to .docx via LibreOffice.")
    parser.add_argument("--sparse-root", type=Path, default=DEFAULT_SPARSE_ROOT)
    parser.add_argument("--cache-root", type=Path, default=DEFAULT_CACHE_ROOT)
    parser.add_argument("--soffice", type=Path, default=DEFAULT_SOFFICE)
    parser.add_argument("--force", action="store_true", help="Reconvert even if up-to-date .docx exists.")
    return parser.parse_args()


def main() -> int:
    """CLI entry point."""
    args = parse_args()
    manifest = run_conversion(args.sparse_root, args.cache_root, args.soffice, force=args.force)
    print(
        f"DOCX conversion complete: total={manifest['total_files']} "
        f"converted={manifest['converted']} skipped={manifest['skipped']} "
        f"failed={manifest['failed']} elapsed={manifest['elapsed_s']}s"
    )
    return 1 if manifest["failed"] > 0 else 0


if __name__ == "__main__":
    raise SystemExit(main())
