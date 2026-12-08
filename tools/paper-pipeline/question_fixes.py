"""Targeted repairs for collapsed Listening / Careful Reading option lines.

The PDF/DOCX extractors occasionally glue several options onto one line, use
``B).`` instead of ``B)``, or use a comma as the option delimiter.  The helpers
in this module normalise those shapes *before* the question parsers run, so a
single raw line becomes one line per option.
"""

from __future__ import annotations

import re
from collections.abc import Mapping

_CN_DIGITS = {"一": "1", "二": "2", "三": "3"}
_SHARED_NOTICE_RE = re.compile(r"听力内容与第([一二三123])套\s*相同")
_SHARED_BEFORE_RE = re.compile(r"与前\s*[2两]\s*套.*(?:相同|一样)|与.*第1\s*套.*或.*第2\s*套")
_SHARED_EXACT_RE = re.compile(r"与第([一二三123])\s*套\s*(?:相同|内容完全一样|真题的一致)")
_SHARED_BROAD_RE = re.compile(r"与.*第([一二三123])\s*套.*(?:一致|相同|一样)")

# Full-width closing bracket used as an option delimiter (``A）foo``).
_FULLWIDTH_BRACKET_RE = re.compile(r"([A-D])\s*）\s*")

# Stray single quote in front of an option marker (``'D) bar``).
_LEADING_QUOTE_RE = re.compile(r"'(?=[A-D]\))")

# ``O)`` is an OCR substitute for ``C)`` in Careful Reading option lines.
_OCR_O_MARKER_RE = re.compile(r"\bO\)\s+")

# ``B). text`` -> ``B) text`` (stray dot after the closing bracket).
_BRACKET_DOT_RE = re.compile(r"(?<![A-Za-z])([A-D])\)\.\s*")

# A later option marker glued to the previous option.  The marker must follow
# sentence punctuation, a quote or whitespace, which keeps ordinary prose such
# as ``B. Smith`` from being shredded.  The replacement also normalises a
# ``.``/``,`` delimiter to the canonical ``) `` form.
_SPLIT_MARKER_RE = re.compile(r'([.?"\s])\s*([B-D])[\)\.,]\s*')

# Marker at the very start of the line (``D, To exemplify`` / ``A. foo``).
_LEADING_MARKER_RE = re.compile(r"^([A-D])[\.,]\s*")

# Leading bracket marker that still has the stray dot (``B). foo``).
_LEADING_BRACKET_DOT_RE = re.compile(r"^([A-D])\)\.\s*")

# OCR-corrupted Careful Reading question numbers.
_OCR_Q531_RE = re.compile(r"531\.")
_OCR_Q51_RE = re.compile(r"\bo1\.")
_OCR_Q52_RE = re.compile(r"\boZ\.")
_OCR_Q92_RE = re.compile(r"\b92\.")
# A ``59.`` that was meant to be ``55.`` (glued after the previous question).
_GLUED_59_RE = re.compile(r"(?<=[\.\?!])\s*59\.")
# Merged two-column question number (``... 54. What``) -> new line.
_MERGED_Q_RE = re.compile(r"(?<=[\.\?!\s])\s*(5[1-5])\.\s+(?=[A-Z])")


def _to_ascii_digit(token: str) -> str:
    return _CN_DIGITS.get(token, token)


def is_shared_listening_notice(lines: list[str]) -> str | None:
    """Return ``"1"``/``"2"``/``"3"`` if the paper shares another listening set.

    The notice can wrap across lines (``...与第二套`` / ``相同，...``), so the
    first 40 lines are joined with a space before matching.
    """
    if not lines:
        return None
    head = " ".join(line.strip() for line in lines[:40] if line)
    if _SHARED_BEFORE_RE.search(head):
        return "2"
    for pattern in (_SHARED_NOTICE_RE, _SHARED_EXACT_RE, _SHARED_BROAD_RE):
        match = pattern.search(head)
        if match:
            return _to_ascii_digit(match.group(1))
    return None


def preprocess_option_line(line: str) -> list[str]:
    """Split/normalise inline options in one raw line.

    Returns one or more cleaned lines.  Lines without option glue are returned
    unchanged (as a single-element list).
    """
    if line is None:
        return []
    if not line.strip():
        return [line]

    text = _FULLWIDTH_BRACKET_RE.sub(r"\1) ", line)
    text = _LEADING_QUOTE_RE.sub("", text)
    text = _OCR_O_MARKER_RE.sub("C) ", text)
    text = _BRACKET_DOT_RE.sub(r"\1) ", text)
    text = _LEADING_BRACKET_DOT_RE.sub(r"\1) ", text)
    text = _LEADING_MARKER_RE.sub(r"\1) ", text)
    text = _SPLIT_MARKER_RE.sub(r"\1\n\2) ", text)
    text = re.sub(r"\.\s+Depression is a mental condition", ".\nD) Depression is a mental condition", text)

    pieces = [piece.strip() for piece in text.splitlines()]
    pieces = [piece for piece in pieces if piece]
    return pieces or [line.strip()]


def fix_careful_lines(lines: list[str]) -> list[str]:
    """Apply :func:`preprocess_option_line` to every Careful Reading line."""
    out: list[str] = []
    for line in lines:
        line = re.sub(r"^C\)\s+(Depression is a mental condition)", r"D) \1", line)
        line = re.sub(r"^\s*59\.", "55.", line)
        if line.strip().startswith("Depression is a mental condition"):
            line = "D) " + line.strip()
        line = _OCR_Q531_RE.sub("51.", line)
        line = _OCR_Q51_RE.sub("51.", line)
        line = _OCR_Q52_RE.sub("52.", line)
        line = _OCR_Q92_RE.sub("52.", line)
        line = _GLUED_59_RE.sub("\n55.", line)
        line = re.sub(r"(?<=[\.\?!])\s*59\.", "\n55.", line)
        line = _MERGED_Q_RE.sub(r"\n\1. ", line)
        out.extend(preprocess_option_line(line))
    return out


def fix_listening_questions(sections):
    """Apply option preprocessing to Listening section blocks.

    ``sections`` may be a mapping of section name -> lines (the shape returned
    by ``_split_section_chunks``) or a plain list of lines.
    """
    if isinstance(sections, Mapping):
        return {name: fix_careful_lines(lines) for name, lines in sections.items()}
    return fix_careful_lines(list(sections))