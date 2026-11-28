"""Robust CET-4 Listening section extraction (Section A/B/C, Q1-25).

This module is a standalone, dependency-light replacement for the Listening
part of ``tools/paper-pipeline/build_corpus.py``.  It was written against the
2016.06 - 2026.06 CET-4 corpus and fixes the remaining extraction failures:

* inline two-column options (``A) ...   C) ...`` as well as ``A) ...B) ...``)
* full-width / OCR-mangled option delimiters (``A）``, ``A.``, ``A,``, ``D>)``,
  ``AD`` read for ``A)``, ``|B.`` ...)
* OCR question-number confusions (``I5.``, ``l5.``, ``15 A)``, ``o.`` for
  ``5.``, ``29.`` for ``25.``) and duplicated/mis-numbered questions
* wrapped multi-line option text
* duplicated paragraphs (DOCX files that collapse a whole section into one
  paragraph, PDFs that carry a second invisible OCR text layer)

Public API
----------
``parse_listening_sections_v2(lines)``
    Parse raw paper lines (PDF or DOCX, full document or just the Listening
    block) into ``{'Section A': [...], 'Section B': [...], 'Section C': [...]}``
    where each item exposes ``.num``, ``.stem`` and ``.options`` (``A``-``D``).

``extract_pdf_lines(path)`` / ``extract_docx_lines(path)``
    Convenience line readers used by the test-suite (and handy for callers
    that only have a file path).
"""

from __future__ import annotations

from dataclasses import dataclass, field
import re
import unicodedata
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

__all__ = [
    "ListeningItem",
    "parse_listening_sections_v2",
    "parse_questions_block_v2",
    "extract_pdf_lines",
    "extract_docx_lines",
    "SECTION_RANGES",
]


# --------------------------------------------------------------------------
# Data model
# --------------------------------------------------------------------------
@dataclass
class ListeningItem:
    """One listening question with its A-D options."""

    num: int
    stem: str = ""
    options: dict[str, str] = field(default_factory=dict)
    last_letter: str = field(default="", repr=False, compare=False)

    def is_complete(self) -> bool:
        return all(self.options.get(letter, "").strip() for letter in "ABCD")


# Ordered section map for CET-4 Listening (stable across 2016-2026 papers).
SECTION_RANGES: dict[str, tuple[int, int]] = {
    "Section A": (1, 7),
    "Section B": (8, 15),
    "Section C": (16, 25),
}

_SECTION_RE = re.compile(r"^\s*Section\s*([ABC])\b", re.I)
_PAGE_RE = re.compile(r"^===\s*PAGE\s*\d+\s*===$", re.I)
_CN_CHAR_RE = re.compile(r"[\u4e00-\u9fff]")

# --------------------------------------------------------------------------
# Text normalisation helpers
# --------------------------------------------------------------------------
_FULLWIDTH_MAP = {
    "\u3000": " ",
    "\uff08": "(",
    "\uff09": ")",
    "\uff3b": "[",
    "\uff3d": "]",
    "\uff0c": ",",
    "\uff0e": ".",
    "\u3001": ",",
    "\uff1a": ":",
    "\uff1b": ";",
    "\uff5c": "|",
    "\u2018": "'",
    "\u2019": "'",
    "\u201c": '"',
    "\u201d": '"',
    "\u2013": "-",
    "\u2014": "-",
}


def _normalize_text(text: str) -> str:
    """Normalise apostrophes, quotes and full-width punctuation."""
    if not text:
        return ""
    text = unicodedata.normalize("NFKC", text.replace("\xa0", " "))
    for src, dst in _FULLWIDTH_MAP.items():
        text = text.replace(src, dst)
    text = re.sub(r"[\x00-\x08\x0b\x0c\x0e-\x1f]", "", text)
    # OCR often renders "Part II" as "Part I\u2161" / duplicated variants.
    text = text.replace("I\u2161", "II")
    text = re.sub(r"([A-Za-z])'\s+(s|t|re|ve|ll|d|m)\b", r"\1'\2", text, flags=re.I)
    return re.sub(r"[ \t]{2,}", "  ", text).strip()


def _dedupe_repeated_line(line: str) -> str:
    """Collapse a line that contains the same sentence twice.

    Some PDFs carry a duplicated text layer in addition to the invisible OCR
    one; when that happens the same sentence shows up twice on one line
    (sometimes with slight OCR differences).  Only very long, very similar
    halves are collapsed, so ordinary lines are never touched.
    """
    text = line.strip()
    n = len(text)
    if n < 40:
        return text
    # Same marker text repeated: "Section BSection B"
    m = re.match(r"^(Section\s*[ABC])\s*\1\s*$", text, re.I)
    if m:
        return m.group(1)

    import difflib

    best_ratio = 0.0
    best_split = 0
    for k in range(int(n * 0.4), int(n * 0.6) + 1):
        left, right = text[:k], text[k:]
        if len(left) < 15 or len(right) < 15:
            continue
        ratio = difflib.SequenceMatcher(None, left.strip(), right.strip()).ratio()
        if ratio > best_ratio:
            best_ratio, best_split = ratio, k
    if best_ratio >= 0.90 and best_split:
        left = _clean_segment(text[:best_split])
        right = _clean_segment(text[best_split:])
        return left if len(left) >= len(right) else right
    return text


def _clean_segment(seg: str) -> str:
    return seg.strip(" \t|/")


def _join_wrapped(parts: list[str]) -> str:
    out = ""
    for raw in parts:
        part = raw.strip()
        if not part:
            continue
        if not out:
            out = part
        elif out.endswith("-") and len(out) > 1 and out[-2].isalpha() and part[0].isalpha():
            out = out[:-1] + part
        else:
            out = f"{out} {part}"
    return re.sub(r"\s{2,}", " ", out).strip()


# --------------------------------------------------------------------------
# Option marker detection
# --------------------------------------------------------------------------
_OPT_MARKER_RE = re.compile(
    r"([A-D])\s*"
    r"([\)\]\u3009\uff09\uff3d]|[\.\,]|[\u300b\u3009>]{1,2}[\)\.]?)"
    r"(?=\s*(?:[A-Za-z0-9\"'(\[]|$))"
)
# OCR reads "A)" as "AD"; repair only when a capitalised word follows, so
# ordinary "AD 2020" / "BAD" text is never touched.
_AD_MARKER_RE = re.compile(r"(?<![A-Za-z])AD(?=\s+[A-Z\"'])")
_BRACKET_DELIM_RE = re.compile(r"[\)\]\u3009\uff09\uff3d]")


def _find_option_markers(text: str) -> list[re.Match[str]]:
    """Return option markers in *text*.

    ``A) ...B) ...`` (no whitespace between sentences) is accepted when the
    delimiter is a bracket, which is what two-column DOCX/PDF text collapses
    to.  Dot/comma delimiters require a word boundary on their left so that
    ordinary prose is not shredded.
    """
    markers: list[re.Match[str]] = []
    for m in _OPT_MARKER_RE.finditer(text):
        start = m.start()
        is_bracket = bool(_BRACKET_DELIM_RE.match(m.group(2) or ""))
        if start > 0:
            prev = text[start - 1]
            if prev.isalnum() and not is_bracket:
                continue
            # A marker glued to a digit is almost always a year/measure such
            # as "1990. A) ..." -> the digit check above already skips it.
        nxt = text[m.end() :].lstrip()[:1]
        if nxt.islower() and not is_bracket:
            # Dot/comma-delimited markers followed by lowercase prose are
            # almost always sentence punctuation, not options ("... marked
            # A). B). C) and D)...").
            continue
        if nxt.islower():
            # "A) watch the weather forecast.": bracket options may begin
            # lowercase, but only when the marker sits at a real boundary.
            left = text[:start]
            if not (
                start == 0
                or left.endswith(("  ", ". ", ")", "]", "\u3009", "\uff09", "\uff3d"))
            ):
                continue
        markers.append(m)
    return markers


def _strip_marker_prefix(text: str) -> str:
    """Drop a leading option marker/bullet leftover from a continuation line."""
    return re.sub(r"^\(?\s*[A-D]\s*[\)\.\,\u3001]\s*", "", text.strip())


# --------------------------------------------------------------------------
# Question-number recognition / repair
# --------------------------------------------------------------------------
# Only characters that can plausibly stand in for a digit inside a question
# number; option letters (A-D) must never be interpreted this way.
_NUM_TOKEN_MAP = {"I": "1", "l": "1", "|": "1", "!": "1", "i": "1"}


def _token_to_number(tok: str) -> int | None:
    digits = ""
    for ch in tok:
        if ch.isdigit():
            digits += ch
        elif ch in _NUM_TOKEN_MAP:
            digits += _NUM_TOKEN_MAP[ch]
        else:
            return None
    if not digits or len(digits) > 2:
        return None
    return int(digits)


def _match_question_head(line: str) -> tuple[int | None, str] | None:
    """Return ``(number_or_None, rest)`` if *line* looks like a question head.

    ``None`` as the number means "unreadable OCR label" (``o.`` for ``5.``);
    the parser then uses the sequential position instead.
    """
    if not line:
        return None

    m = re.match(r"^([0-9]{1,2})\s*([\.\)\,\u3001:])\s*", line)
    if m:
        return int(m.group(1)), line[m.end() :]

    # OCR letter/digit confusions: I5. / l5. / i5. / 1l. / |5.
    m = re.match(r"^([0-9Il|!i]{1,2})\s*([\.\)\,\u3001:])\s*", line)
    if m:
        num = _token_to_number(m.group(1))
        rest = line[m.end() :]
        if num is not None and (num <= 60 or _find_option_markers(rest)):
            return num, rest

    # Number whose dot was lost: "15 A) ..." / "I5 A) ..."
    m = re.match(r"^([0-9Il|!i]{1,2})\s+(?=[A-D]\s*[\)\.\,\u3001])", line)
    if m:
        num = _token_to_number(m.group(1))
        if num is not None:
            return num, line[m.end() :]

    # Unreadable label, e.g. "o. A) The road was flooded." - only accept when
    # a real option marker follows, and never for a genuine option letter.
    m = re.match(r"^(\S{1,2})\s*([\.\)\,\u3001:])\s*", line)
    if m:
        tok = m.group(1)
        rest = line[m.end() :]
        if tok in "ABCD" or tok.upper() in ("AD",):
            return None
        if _find_option_markers(rest):
            return None, rest
    return None


def _choose_number(candidate: int | None, last: int | None, lo: int, hi: int) -> int | None:
    expected = (last + 1) if last is not None else lo
    if expected > hi:
        return None
    if candidate is None:
        return expected
    if candidate < expected:
        # Duplicate / backwards OCR label: the block is really the next one.
        return expected
    if candidate > hi:
        # "29." for "25." and friends.
        return expected
    return candidate


# --------------------------------------------------------------------------
# Inline splitting of collapsed lines
# --------------------------------------------------------------------------
_INLINE_QUESTION_RE = re.compile(
    r"(?<![0-9A-Za-z])([0-9]{1,2})\s*[\.\u3001]\s*(?=[A-D]\s*[\)\.\,\u3001])"
)
_NOISE_PREFIX_RE = re.compile(
    r"(?i)\b(?:Questions?\s+\d{1,2}\s+(?:and|to)\s+\d{1,2}\s+are\s+based"
    r"|Section\s*[ABC]\b"
    r"|Part\s*(?:I{1,3}|IV|1|2|3|4)\b[^\n]{0,40}\b(?:Listening|Reading|Writing|Translation)\b)"
)
_DIRECTIONS_RE = re.compile(r"^\s*Directions?\s*[:;]", re.I)
_NOISE_LINE_RE = re.compile(
    r"(?i)^\s*(?:Questions?\s+\d{1,2}\s+(?:and|to)\s+\d{1,2}\s+are\s+based"
    r"|Note\s*:|\(?\s*\d+\s*minutes\s*\)?\s*$"
    r"|Part\s*(?:I|II|III|IV|1|2|3|4)\b"
    r"|Listening\s+Comprehension\b"
    r"|Section\s*[ABC]\s*$"
    r"|===\s*PAGE\s*\d+\s*===)"
)


def _split_inline(lines: list[str]) -> list[str]:
    """Break collapsed paragraphs into one question/header per line."""
    out: list[str] = []
    for raw in lines:
        text = _normalize_text(raw)
        if not text:
            continue
        # Insert a break before every inline question number / section header.
        pieces: list[str] = []
        start = 0
        for m in _INLINE_QUESTION_RE.finditer(text):
            if m.start() <= start:
                continue
            pieces.append(text[start : m.start()])
            start = m.start()
        pieces.append(text[start:])

        for piece in pieces:
            piece = piece.strip()
            if not piece:
                continue
            sub_start = 0
            for m in _NOISE_PREFIX_RE.finditer(piece):
                if m.start() > sub_start:
                    out.append(piece[sub_start : m.start()].strip())
                sub_start = m.start()
            if sub_start < len(piece):
                out.append(piece[sub_start:].strip())
    cleaned: list[str] = []
    for line in out:
        line = _dedupe_repeated_line(line)
        # Drop OCR/PDF control noise such as a lone "•" or stray bars.
        if not line or not re.search(r"[A-Za-z0-9]", line):
            continue
        if _CN_CHAR_RE.search(line) and len(_CN_CHAR_RE.findall(line)) >= 4:
            continue
        cleaned.append(line)
    return cleaned


# --------------------------------------------------------------------------
# Core question parser
# --------------------------------------------------------------------------
def parse_questions_block_v2(lines: list[str], num_range: tuple[int, int]) -> list[ListeningItem]:
    """Parse numbered questions with A)-D) options from *lines*."""
    lo, hi = num_range
    questions: dict[int, ListeningItem] = {}
    cur: ListeningItem | None = None
    last_num: int | None = None

    def feed(item: ListeningItem, text: str) -> None:
        text = text.strip()
        if not text:
            return
        text = _AD_MARKER_RE.sub("A)", text, count=1) if text.startswith("AD") else text
        markers = _find_option_markers(text)
        if not markers:
            prefix = text
            if item.last_letter and item.last_letter in item.options:
                item.options[item.last_letter] = _join_wrapped(
                    [item.options.get(item.last_letter, ""), prefix]
                )
            elif item.options:
                # Continuation that lost its letter: append to the last one.
                letter = item.last_letter or max(item.options)
                item.options[letter] = _join_wrapped([item.options.get(letter, ""), prefix])
            else:
                item.stem = _join_wrapped([item.stem, prefix])
            return

        head = _clean_segment(text[: markers[0].start()])
        if head:
            if item.last_letter and item.last_letter in item.options:
                item.options[item.last_letter] = _join_wrapped(
                    [item.options.get(item.last_letter, ""), head]
                )
            else:
                item.stem = _join_wrapped([item.stem, head])

        for idx, marker in enumerate(markers):
            letter = marker.group(1)
            end = markers[idx + 1].start() if idx + 1 < len(markers) else len(text)
            value = _clean_segment(text[marker.end() : end])
            value = re.sub(r"\s{2,}", " ", value)
            if value:
                item.options[letter] = _join_wrapped([item.options.get(letter, ""), value])
            else:
                item.options.setdefault(letter, "")
            item.last_letter = letter

    for raw in lines:
        line = raw.strip()
        if not line or _PAGE_RE.match(line):
            continue
        if _NOISE_LINE_RE.match(line):
            continue

        head = _match_question_head(line)
        if head is not None:
            cand, rest = head
            new_num = _choose_number(cand, last_num, lo, hi)
            if new_num is None:
                continue
            if (
                cand is not None
                and last_num is not None
                and cand == last_num
                and cur is not None
                and not cur.is_complete()
            ):
                # Same label while the current question is still missing
                # options: this is a continuation, not a new question.
                feed(cur, rest)
                continue
            cur = ListeningItem(num=new_num)
            questions[new_num] = cur
            last_num = new_num
            feed(cur, rest)
            continue

        # A bare "A) ..." line starts a new question when the previous one is
        # already complete (DOCX files sometimes lose the number).
        markers = _find_option_markers(line)
        if markers and markers[0].start() == 0 and markers[0].group(1) == "A":
            if cur is not None and cur.is_complete():
                new_num = _choose_number(None, last_num, lo, hi)
                if new_num is None:
                    continue
                cur = ListeningItem(num=new_num)
                questions[new_num] = cur
                last_num = new_num
                feed(cur, line)
                continue
            if cur is None:
                new_num = _choose_number(None, last_num, lo, hi)
                if new_num is None:
                    continue
                cur = ListeningItem(num=new_num)
                questions[new_num] = cur
                last_num = new_num
                feed(cur, line)
                continue

        if cur is not None:
            feed(cur, line)

    return [questions[k] for k in sorted(questions)]


# --------------------------------------------------------------------------
# Listening region / section splitting
# --------------------------------------------------------------------------
_LISTENING_START_RE = re.compile(
    r"(?i)(?:Listening\s+Comprehension|Part\s*(?:II|2|\u2161|I\u2161)\b[^\n]{0,40}\bListening)"
)
_LISTENING_END_RE = re.compile(
    r"(?i)^\s*(?:Part\s*(?:III|3|\u2162)\b|Reading\s+Comprehension\b|"
    r"Part\s*(?:IV|4|\u2163)\b[^\n]{0,40}\bTranslation\b|"
    r"KEYS\b|\u3010?\u53c2\u8003\u7b54\u6848\u3011?|"
    r"Section\s*A\b[^\n]{0,20}\bReading\b)"
)
_HEARS_RE = re.compile(r"(?i)\byou\s+will\s+hear\b")


def _find_listening_start(lines: list[str]) -> int | None:
    for idx, line in enumerate(lines):
        if _LISTENING_START_RE.search(line):
            return idx + 1
    for idx, line in enumerate(lines):
        if _SECTION_RE.match(line) and _SECTION_RE.match(line).group(1).upper() == "A":
            window = lines[idx + 1 : idx + 14]
            if any(_HEARS_RE.search(w) or _DIRECTIONS_RE.search(w) for w in window):
                return idx
    for idx, line in enumerate(lines):
        if _HEARS_RE.search(line) and "hear" in line.lower():
            return idx
    for idx, line in enumerate(lines):
        if _SECTION_RE.match(line):
            return idx
    return None


def _slice_listening(lines: list[str]) -> list[str] | None:
    start = _find_listening_start(lines)
    if start is None:
        return None
    chunk: list[str] = []
    seen: list[str] = []
    for line in lines[start:]:
        text = line.strip()
        if not text or _PAGE_RE.match(text):
            continue
        if _LISTENING_END_RE.match(text):
            break
        sm = _SECTION_RE.match(text)
        if sm:
            name = f"Section {sm.group(1).upper()}"
            if name in seen:
                continue
            if len(seen) >= 3:
                break
            seen.append(name)
        chunk.append(text)
    return chunk


def _split_section_chunks(chunk: list[str]) -> dict[str, list[str]]:
    chunks: dict[str, list[str]] = {name: [] for name in SECTION_RANGES}
    cur: str | None = None
    for line in chunk:
        sm = _SECTION_RE.match(line)
        if sm:
            cur = f"Section {sm.group(1).upper()}"
            continue
        if cur:
            chunks[cur].append(line)
    return chunks


def parse_listening_sections_v2(lines: list[str]) -> dict[str, list[ListeningItem]]:
    """Parse a paper's Listening block into Sections A/B/C.

    ``lines`` may be the full paper text (PDF or DOCX) or just the listening
    block; page markers are ignored.
    """
    prepared = _split_inline(list(lines))
    chunk = _slice_listening(prepared)

    result: dict[str, list[ListeningItem]] = {name: [] for name in SECTION_RANGES}
    if chunk is None or not any(_SECTION_RE.match(l) for l in chunk):
        # No usable section headers: parse the whole listening-capable range.
        items = parse_questions_block_v2(prepared, (1, 25))
        for item in items:
            if 1 <= item.num <= 7:
                result["Section A"].append(item)
            elif 8 <= item.num <= 15:
                result["Section B"].append(item)
            elif 16 <= item.num <= 25:
                result["Section C"].append(item)
        return result

    chunks = _split_section_chunks(chunk)
    for name, (lo, hi) in SECTION_RANGES.items():
        result[name] = parse_questions_block_v2(chunks[name], (lo, hi))

    # When a section header was lost, recover its questions from the union.
    found = {q.num for items in result.values() for q in items}
    missing = [n for n in range(1, 26) if n not in found]
    if missing:
        loose = parse_questions_block_v2(chunk, (1, 25))
        loose_by_num = {q.num: q for q in loose}
        for num in missing:
            item = loose_by_num.get(num)
            if item is None:
                continue
            for name, (lo, hi) in SECTION_RANGES.items():
                if lo <= num <= hi and num not in {q.num for q in result[name]}:
                    result[name].append(item)
                    break
        for name in result:
            result[name].sort(key=lambda q: q.num)
    return result


# --------------------------------------------------------------------------
# PDF line extraction
# --------------------------------------------------------------------------
_RUNNING_LINE_RES = (
    re.compile(r"^20\d{2}\u5e74?\d{1,2}\u6708?(?:\u5927\u5b66\u82f1\u8bed|\u82f1\u8bed)?[\u56db\u516d]\u7ea7(?:\u8003\u8bd5)?\u771f\u9898"),
    re.compile(r"^20\d{2}[-./]?\d{2}(?:[-./]?CET4)?[(（]?#?\d*#?[)）]?-?\d*$", re.I),
    re.compile(r"^(?:\u5fae\u4fe1\u516c\u4f17\u53f7|\u6dd8\u5b9d\u5e97\u94fa|QQ|\u5fae\u4fe1|\u626b\u7801)"),
    re.compile(r"^Im20\d{2}"),
)


def _is_running_line(text: str, y: float | None = None, page_h: float | None = None) -> bool:
    compact = re.sub(r"\s+", "", text)
    if not compact:
        return True
    if re.match(r"^===PAGE\d+===$", compact, re.I):
        return True
    for pat in _RUNNING_LINE_RES:
        if pat.match(text.strip()):
            return True
    if y is not None and page_h:
        in_margin = y < page_h * 0.12 or y > page_h * 0.88
        if in_margin and (
            re.match(r"^\u7b2c?\d{1,3}\u9875?$", compact)
            or re.match(r"^[-\u2013\u2014]?\d{1,3}[-\u2013\u2014]?$", compact)
        ):
            return True
    return False


def extract_pdf_lines(pdf_path: str | Path, page_range: tuple[int, int] | None = None) -> list[str]:
    """Extract reading-order lines from a PDF, de-duplicating OCR layers."""
    import pymupdf

    doc = pymupdf.open(str(pdf_path))
    start_p, end_p = page_range if page_range else (0, len(doc))
    all_lines: list[str] = []

    for pi in range(start_p, min(end_p, len(doc))):
        page = doc[pi]
        page_h = float(page.rect.height or 792.0)
        data = page.get_text("dict")
        spans: list[tuple[float, float, float, str, int]] = []
        for block in data.get("blocks", []):
            if block.get("type") != 0:
                continue
            for ln in block.get("lines", []):
                for sp in ln.get("spans", []):
                    txt = sp.get("text", "")
                    if not txt.strip():
                        continue
                    x0, y0, x1, _ = sp.get("bbox", (0, 0, 0, 0))
                    spans.append((y0, x0, x1, txt, int(sp.get("alpha", 255))))
        # Scanned papers sometimes embed two OCR layers on top of each other.
        # When one is invisible, keep the visible one only.
        alphas = {a for *_, a in spans}
        if 0 in alphas and any(a > 0 for a in alphas):
            spans = [s for s in spans if s[4] > 0]

        spans.sort(key=lambda s: (round(s[0] / 3.0), s[1]))
        grouped: list[tuple[float, list[tuple[float, float, str]]]] = []
        for y0, x0, x1, txt, _alpha in spans:
            if not grouped or abs(grouped[-1][0] - y0) > 3.5:
                grouped.append((y0, [(x0, x1, txt)]))
            else:
                grouped[-1][1].append((x0, x1, txt))

        all_lines.append(f"===PAGE {pi + 1}===")
        for y0, seg_spans in grouped:
            seg_spans.sort(key=lambda s: s[0])
            segments: list[str] = []
            cur = ""
            last_x1: float | None = None
            for x0, x1, txt in seg_spans:
                gap = 0.0 if last_x1 is None else x0 - last_x1
                if last_x1 is not None and gap > 28.0:
                    if cur.strip():
                        segments.append(cur.strip())
                    cur = txt
                else:
                    if cur and gap > 2.5 and not cur.endswith(" ") and not txt.startswith(" "):
                        cur += " " + txt
                    else:
                        cur += txt
                last_x1 = max(last_x1 or x1, x1)
            if cur.strip():
                segments.append(cur.strip())
            joined = "   ".join(segments)
            if _is_running_line(joined, y0, page_h):
                continue
            cleaned = _normalize_text(joined)
            if cleaned:
                all_lines.append(cleaned)
    return all_lines


# --------------------------------------------------------------------------
# DOCX line extraction
# --------------------------------------------------------------------------
_W_NS = "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}"


def _format_list_label(num_fmt: str, lvl_text: str, value: int) -> str:
    if num_fmt == "upperLetter":
        tok = chr(ord("A") + ((value - 1) % 26))
    elif num_fmt == "lowerLetter":
        tok = chr(ord("a") + ((value - 1) % 26))
    else:
        tok = str(value)
    return lvl_text.replace("%1", tok) if "%1" in lvl_text else f"{tok})"


def extract_docx_lines(docx_path: str | Path) -> list[str]:
    """Extract ordered paragraphs / table cells from a .docx file.

    Unlike the older extractor this keeps Word list numbering even when the
    paragraph itself starts with an option label (``5.`` + ``A) ...``), which
    is how some papers store the question numbers.
    """
    lines: list[str] = []
    with zipfile.ZipFile(str(docx_path)) as zf:
        numbering_abstracts: dict[str, dict[str, tuple[str, str, int]]] = {}
        num_to_abstract: dict[str, str] = {}
        names = set(zf.namelist())
        if "word/numbering.xml" in names:
            nroot = ET.fromstring(zf.read("word/numbering.xml"))
            for abstract in nroot.findall(f"{_W_NS}abstractNum"):
                aid = abstract.attrib.get(f"{_W_NS}abstractNumId", "")
                levels: dict[str, tuple[str, str, int]] = {}
                for lvl in abstract.findall(f"{_W_NS}lvl"):
                    ilvl = lvl.attrib.get(f"{_W_NS}ilvl", "0")
                    fmt_el = lvl.find(f"{_W_NS}numFmt")
                    txt_el = lvl.find(f"{_W_NS}lvlText")
                    start_el = lvl.find(f"{_W_NS}start")
                    fmt = fmt_el.attrib.get(f"{_W_NS}val", "decimal") if fmt_el is not None else "decimal"
                    ltxt = txt_el.attrib.get(f"{_W_NS}val", "%1.") if txt_el is not None else "%1."
                    start = int(start_el.attrib.get(f"{_W_NS}val", "1")) if start_el is not None else 1
                    levels[ilvl] = (fmt, ltxt, start)
                numbering_abstracts[aid] = levels
            for num in nroot.findall(f"{_W_NS}num"):
                nid = num.attrib.get(f"{_W_NS}numId", "")
                ab = num.find(f"{_W_NS}abstractNumId")
                if ab is not None:
                    num_to_abstract[nid] = ab.attrib.get(f"{_W_NS}val", "")

        counters: dict[tuple[str, str], int] = {}

        def read_paragraph(p_el: ET.Element) -> str:
            raw = "".join(t.text or "" for t in p_el.findall(f".//{_W_NS}t"))
            txt = _normalize_text(raw)
            if not txt:
                return ""
            num_pr = p_el.find(f".//{_W_NS}numPr")
            if num_pr is not None:
                nid_el = num_pr.find(f"{_W_NS}numId")
                if nid_el is not None:
                    nid = nid_el.attrib.get(f"{_W_NS}val", "")
                    ilvl_el = num_pr.find(f"{_W_NS}ilvl")
                    ilvl = ilvl_el.attrib.get(f"{_W_NS}ilvl", "0") if ilvl_el is not None else "0"
                    info = numbering_abstracts.get(num_to_abstract.get(nid, ""), {}).get(ilvl)
                    if info and info[0] != "none":
                        nfmt, ltxt, start = info
                        key = (nid, ilvl)
                        value = counters.get(key, start)
                        counters[key] = value + 1
                        prefix = _format_list_label(nfmt, ltxt, value)
                        if nfmt in ("upperLetter", "lowerLetter"):
                            if not re.match(r"^[A-Za-z]\s*[\)\.\u3001]", txt):
                                txt = f"{prefix} {txt}"
                        elif not re.match(r"^\d{1,2}\s*[\.\)\u3001]", txt):
                            txt = f"{prefix} {txt}"
            return txt

        root = ET.fromstring(zf.read("word/document.xml"))
        body = root.find(f"{_W_NS}body")
        if body is None:
            return lines
        for child in body:
            if child.tag == f"{_W_NS}p":
                text = read_paragraph(child)
                if text and not _is_running_line(text) and not re.match(r"^_+$", text):
                    lines.append(text)
            elif child.tag == f"{_W_NS}tbl":
                for tr in child.findall(f"{_W_NS}tr"):
                    row: list[str] = []
                    for tc in tr.findall(f"{_W_NS}tc"):
                        cells = [read_paragraph(p) for p in tc.findall(f"{_W_NS}p")]
                        row.extend([c for c in cells if c])
                    if row:
                        lines.extend(row)
    return lines


def extract_listening(
    pdf_path: str | Path | None = None,
    docx_path: str | Path | None = None,
    page_range: tuple[int, int] | None = None,
) -> dict[str, list[ListeningItem]]:
    """Convenience wrapper: extract Listening questions from a paper file."""
    if pdf_path is not None:
        return parse_listening_sections_v2(extract_pdf_lines(pdf_path, page_range))
    if docx_path is not None:
        return parse_listening_sections_v2(extract_docx_lines(docx_path))
    raise ValueError("one of pdf_path / docx_path is required")