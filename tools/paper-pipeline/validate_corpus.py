"""Strict validator and proofread report generator for AK-CET4 canonical .txt corpus."""

from __future__ import annotations

import argparse
from dataclasses import dataclass, field
import io
import json
import os
from pathlib import Path
import re
import tempfile
import zipfile


DEFAULT_PAPERS_DIR = Path(__file__).resolve().parents[2] / "papers"
MAX_ZIP_BYTES = int(0.7 * 1024 * 1024)
REQUIRED_META_FIELDS = (
    "id",
    "title",
    "session",
    "set",
    "format",
    "source_mode",
    "listening_mode",
    "bili_page",
    "answer_source",
)


@dataclass
class ValidationResult:
    paper_id: str
    session: str
    set_num: int
    listening_mode: str
    shared_reading_from: str | None
    listening_q_count: int = 0
    cloze_blanks_count: int = 0
    cloze_bank_count: int = 0
    match_passages_count: int = 0
    match_statements_count: int = 0
    careful_q_count: int = 0
    l_keys_count: int = 0
    r_keys_count: int = 0
    has_ref_writing: bool = False
    has_ref_translation: bool = False
    errors: list[str] = field(default_factory=list)
    warnings: list[str] = field(default_factory=list)


def atomic_write_text(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)
        os.replace(tmp_name, path)
    except Exception:
        if os.path.exists(tmp_name):
            os.unlink(tmp_name)
        raise


def parse_sections(text: str) -> dict[str, str]:
    """Parse === HEADER === delimited sections from a canonical .txt file."""
    sections: dict[str, str] = {}
    cur_header: str | None = None
    cur_lines: list[str] = []
    for raw in text.splitlines():
        m = re.match(r"^===\s*(.+?)\s*===$", raw.strip())
        if m:
            if cur_header is not None:
                sections[cur_header] = "\n".join(cur_lines).strip()
            cur_header = m.group(1)
            cur_lines = []
        elif cur_header is not None:
            cur_lines.append(raw)
    if cur_header is not None:
        sections[cur_header] = "\n".join(cur_lines).strip()
    return sections


def parse_meta(meta_body: str) -> dict[str, str]:
    meta: dict[str, str] = {}
    for ln in meta_body.splitlines():
        if ":" not in ln:
            continue
        k, v = ln.split(":", 1)
        meta[k.strip()] = v.strip()
    return meta


def parse_questions_section(body: str) -> dict[int, set[str]]:
    """Return {question_num: {option_letters}} from a question section."""
    found: dict[int, set[str]] = {}
    cur_q: int | None = None
    for ln in body.splitlines():
        s = ln.strip()
        if not s:
            continue
        mq = re.match(r"^(\d{1,2})\.(?:\s|$)", s)
        if mq:
            cur_q = int(mq.group(1))
            found.setdefault(cur_q, set())
            continue
        mo = re.match(r"^([A-D])\)\s*\S", s)
        if mo and cur_q is not None:
            found[cur_q].add(mo.group(1))
    return found


def parse_keys_section(body: str) -> dict[int, str]:
    keys: dict[int, str] = {}
    for ln in body.splitlines():
        m = re.match(r"^(\d{1,2})\s*:\s*([A-Z])$", ln.strip())
        if m:
            keys[int(m.group(1))] = m.group(2)
    return keys


def validate_paper_file(
    txt_path: Path, all_index_by_id: dict[str, dict[str, object]]
) -> ValidationResult:
    text = txt_path.read_text(encoding="utf-8")
    sections = parse_sections(text)
    meta = parse_meta(sections.get("META", ""))

    paper_id = meta.get("id", txt_path.stem)
    session = meta.get("session", "")
    set_num = int(meta["set"]) if meta.get("set", "").isdigit() else 0
    l_mode = meta.get("listening_mode", "")
    shared_reading = meta.get("shared_reading_from")

    res = ValidationResult(
        paper_id=paper_id,
        session=session,
        set_num=set_num,
        listening_mode=l_mode,
        shared_reading_from=shared_reading,
        has_ref_writing=bool(sections.get("REFERENCE:Writing", "").strip()),
        has_ref_translation=bool(sections.get("REFERENCE:Translation", "").strip()),
    )

    # 1. META & legacy check
    for req in REQUIRED_META_FIELDS:
        if not meta.get(req):
            res.errors.append(f"META missing field: {req}")
    if meta.get("format") != "modern":
        res.errors.append(f"Invalid format={meta.get('format')!r} (legacy excluded)")
    if session < "2016.06" or session > "2026.06":
        res.errors.append(f"Session out of range (2016.06-2026.06): {session!r}")

    if l_mode not in ("standard", "none"):
        res.errors.append(f"Invalid listening_mode: {l_mode!r}")

    if shared_reading:
        if shared_reading not in all_index_by_id:
            res.errors.append(f"shared_reading_from target missing: {shared_reading}")

    # 2. WRITING
    writing = sections.get("WRITING", "")
    if len(writing) < 60 or not re.search(r"[A-Za-z]{4,}", writing):
        res.errors.append(f"WRITING invalid or too short ({len(writing)} chars)")

    # 3. LISTENING
    l_headers = ("LISTENING:Section A", "LISTENING:Section B", "LISTENING:Section C")
    if l_mode == "standard":
        bili_page = meta.get("bili_page", "").strip()
        if not bili_page.isdigit() or int(bili_page) <= 0:
            res.errors.append(
                f"listening_mode=standard requires positive integer bili_page, got {bili_page!r}"
            )
        all_l_qs: dict[int, set[str]] = {}
        for h in l_headers:
            if h not in sections:
                res.errors.append(f"Missing section: {h}")
            else:
                all_l_qs.update(parse_questions_section(sections[h]))
        res.listening_q_count = len(all_l_qs)
        missing_l = [q for q in range(1, 26) if q not in all_l_qs]
        bad_opts_l = [q for q in range(1, 26) if q in all_l_qs and all_l_qs[q] != {"A", "B", "C", "D"}]
        if missing_l:
            res.errors.append(f"Listening missing Qs: {missing_l}")
        if bad_opts_l:
            res.errors.append(f"Listening incomplete A-D options for Qs: {bad_opts_l}")

        l_keys = parse_keys_section(sections.get("KEYS:Listening", ""))
        res.l_keys_count = len(l_keys)
        missing_lk = [q for q in range(1, 26) if l_keys.get(q) not in {"A", "B", "C", "D"}]
        if missing_lk:
            res.errors.append(f"KEYS:Listening missing/invalid Qs: {missing_lk}")
    else:
        for h in l_headers:
            if h in sections and sections[h].strip():
                res.errors.append(f"Unexpected {h} when listening_mode={l_mode}")

    # 4. READING
    if not shared_reading:
        cloze = sections.get("READING:Cloze", "")
        if "_" in cloze or "＿" in cloze:
            res.errors.append("Cloze passage contains residual underline characters")
        blanks = {int(m) for m in re.findall(r"\[(\d{2})\]", cloze) if 26 <= int(m) <= 35}
        res.cloze_blanks_count = len(blanks)
        if len(blanks) != 10:
            missing_b = [n for n in range(26, 36) if n not in blanks]
            res.errors.append(f"Cloze missing blanks: {missing_b}")

        bank_body = sections.get("READING:ClozeBank", "")
        bank_items: dict[str, str] = {}
        for ln in bank_body.splitlines():
            bm = re.match(r"^([A-O])\)\s*([A-Za-z][A-Za-z'’\-]*)$", ln.strip())
            if bm:
                bank_items[bm.group(1)] = bm.group(2)
        res.cloze_bank_count = len(bank_items)
        expected_bank = [chr(c) for c in range(ord("A"), ord("O") + 1)]
        missing_bank = [c for c in expected_bank if c not in bank_items]
        if missing_bank:
            res.errors.append(f"ClozeBank missing letters: {missing_bank}")

        mp_body = sections.get("READING:Match:Passages", "")
        mp_letters: list[str] = []
        for ln in mp_body.splitlines():
            pm = re.match(r"^([A-P])\)\s*\S", ln.strip())
            if pm:
                mp_letters.append(pm.group(1))
        res.match_passages_count = len(mp_letters)
        if len(mp_letters) < 9:
            res.errors.append(f"Match:Passages too few paragraphs ({len(mp_letters)})")
        elif mp_letters != [chr(ord("A") + i) for i in range(len(mp_letters))]:
            res.errors.append(f"Match:Passages non-contiguous letters: {mp_letters}")

        ms_body = sections.get("READING:Match:Statements", "")
        ms_nums = {
            int(m.group(1))
            for ln in ms_body.splitlines()
            if (m := re.match(r"^(3[6-9]|4[0-5])\.\s*\S", ln.strip()))
        }
        res.match_statements_count = len(ms_nums)
        if len(ms_nums) != 10:
            res.errors.append(f"Match:Statements missing: {[n for n in range(36, 46) if n not in ms_nums]}")

        c_qs: dict[int, set[str]] = {}
        for idx, qrange in ((1, range(46, 51)), (2, range(51, 56))):
            sec_name = f"READING:Careful:Passage {idx}"
            c_body = sections.get(sec_name, "")
            if not c_body:
                res.errors.append(f"Missing {sec_name}")
                continue
            parsed_c = parse_questions_section(c_body)
            c_qs.update(parsed_c)
            first_q_line = next(
                (i for i, l in enumerate(c_body.splitlines()) if re.match(r"^\d{2}\.\s", l.strip())),
                0,
            )
            prose = "\n".join(c_body.splitlines()[:first_q_line]).strip()
            if len(prose) < 150:
                res.errors.append(f"{sec_name} prose too short ({len(prose)} chars)")
            missing_cq = [q for q in qrange if q not in parsed_c]
            bad_opts_cq = [q for q in qrange if q in parsed_c and parsed_c[q] != {"A", "B", "C", "D"}]
            if missing_cq:
                res.errors.append(f"{sec_name} missing Qs: {missing_cq}")
            if bad_opts_cq:
                res.errors.append(f"{sec_name} incomplete A-D options for Qs: {bad_opts_cq}")
        res.careful_q_count = len(c_qs)

        r_keys = parse_keys_section(sections.get("KEYS:Reading", ""))
        res.r_keys_count = len(r_keys)
        bad_rk: list[int] = []
        for q in range(26, 36):
            if r_keys.get(q) not in set(expected_bank):
                bad_rk.append(q)
        for q in range(36, 46):
            if not r_keys.get(q) or not ("A" <= r_keys[q] <= "Z"):
                bad_rk.append(q)
        for q in range(46, 56):
            if r_keys.get(q) not in {"A", "B", "C", "D"}:
                bad_rk.append(q)
        if bad_rk:
            res.errors.append(f"KEYS:Reading missing/invalid Qs: {bad_rk}")

    # 5. TRANSLATION
    trans = sections.get("TRANSLATION", "")
    cjk_count = len(re.findall(r"[\u4e00-\u9fff]", trans))
    if cjk_count < 30:
        res.errors.append(f"TRANSLATION too few CJK chars ({cjk_count})")

    return res


def read_normalized_bytes(path: Path) -> bytes:
    """Read a corpus payload with CRLF collapsed to LF.

    ``core.autocrlf`` rewrites line endings on checkout, so the same corpus
    occupies different byte counts on Windows and Linux. Normalizing here keeps
    the size gate measuring the corpus instead of the local git configuration.
    """
    return path.read_bytes().replace(b"\r\n", b"\n")


def compute_zip_bytes(papers_dir: Path) -> int:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        idx_file = papers_dir / "papers_index.json"
        if idx_file.exists():
            zf.writestr("papers_index.json", read_normalized_bytes(idx_file))
        for p in sorted(papers_dir.rglob("*.txt")):
            zf.writestr(str(p.relative_to(papers_dir)), read_normalized_bytes(p))
    return len(buf.getvalue())


def render_report(results: list[ValidationResult], zip_bytes: int, index_errors: list[str]) -> str:
    total = len(results)
    passed = sum(1 for r in results if not r.errors)
    failed = total - passed
    lines = [
        "# AK-CET4 Phase 1 Corpus Proofread Report",
        "",
        f"- **Total papers validated**: {total}",
        f"- **Passed strict schema**: {passed}",
        f"- **With errors**: {failed}",
        f"- **Zip-compressed bundle size**: {zip_bytes:,} bytes ({zip_bytes / (1024 * 1024):.3f} MB / limit 0.700 MB)",
        "",
    ]
    if index_errors:
        lines.append("## Index Errors")
        for err in index_errors:
            lines.append(f"- {err}")
        lines.append("")

    lines.extend(
        [
            "## Per-Paper Summary",
            "",
            "| ID | Listen Mode | Shared Read | L Qs | Cloze | Bank | Match P/S | Careful | Keys L/R | Ref W/T | Status |",
            "|---|---|---|---:|---:|---:|---|---:|---|---|---|",
        ]
    )
    for r in results:
        status = "PASS" if not r.errors else f"FAIL ({len(r.errors)})"
        shared = r.shared_reading_from or "-"
        ref_str = f"{'Y' if r.has_ref_writing else '-'}/{'Y' if r.has_ref_translation else '-'}"
        lines.append(
            f"| {r.paper_id} | {r.listening_mode} | {shared} | {r.listening_q_count} | "
            f"{r.cloze_blanks_count}/10 | {r.cloze_bank_count}/15 | "
            f"{r.match_passages_count}/{r.match_statements_count} | {r.careful_q_count}/10 | "
            f"{r.l_keys_count}/{r.r_keys_count} | {ref_str} | {status} |"
        )
    lines.append("")

    with_issues = [r for r in results if r.errors or r.warnings]
    if with_issues:
        lines.append("## Detailed Errors & Warnings")
        lines.append("")
        for r in with_issues:
            lines.append(f"### {r.paper_id}")
            for e in r.errors:
                lines.append(f"- **ERROR**: {e}")
            for w in r.warnings:
                lines.append(f"- **WARN**: {w}")
            lines.append("")

    return "\n".join(lines)


def run_validation(args: argparse.Namespace) -> int:
    papers_dir = Path(args.papers_dir)
    index_path = papers_dir / "papers_index.json"
    index_errors: list[str] = []

    if not index_path.exists():
        print(f"ERROR: missing {index_path}")
        return 1

    index_data = json.loads(index_path.read_text(encoding="utf-8"))
    by_id: dict[str, dict[str, object]] = {}
    for entry in index_data:
        pid = str(entry.get("id", ""))
        if entry.get("format") != "modern":
            index_errors.append(f"Index contains non-modern entry: {pid}")
        if str(entry.get("session", "")) < "2016.06":
            index_errors.append(f"Index contains pre-2016.06 session: {pid}")
        by_id[pid] = entry

    results: list[ValidationResult] = []
    for entry in index_data:
        rel_path = str(entry.get("path", ""))
        txt_path = papers_dir / rel_path
        if not txt_path.exists():
            index_errors.append(f"Index points to missing file: {rel_path}")
            continue
        res = validate_paper_file(txt_path, by_id)
        for w in entry.get("warnings", []) or []:
            res.warnings.append(str(w))
        results.append(res)

    zip_bytes = compute_zip_bytes(papers_dir)
    if zip_bytes >= MAX_ZIP_BYTES:
        index_errors.append(f"Compressed size {zip_bytes} >= {MAX_ZIP_BYTES} bytes")

    report = render_report(results, zip_bytes, index_errors)
    atomic_write_text(papers_dir / "proofread_report.md", report)

    total_errors = len(index_errors) + sum(len(r.errors) for r in results)
    passed = sum(1 for r in results if not r.errors)
    print(
        f"Validated {len(results)} papers: {passed} passed, {len(results) - passed} with errors, "
        f"zip={zip_bytes:,} bytes. Report: {papers_dir / 'proofread_report.md'}"
    )
    if args.strict and total_errors > 0:
        return 1
    return 0


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Validate canonical AK-CET4 .txt corpus.")
    p.add_argument("--papers-dir", default=str(DEFAULT_PAPERS_DIR))
    p.add_argument("--strict", action="store_true")
    return p.parse_args(argv)


if __name__ == "__main__":
    raise SystemExit(run_validation(parse_args()))
