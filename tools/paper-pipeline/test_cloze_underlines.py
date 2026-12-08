"""Regression tests for stripping duplicate cloze underlines and validating cloze blanks."""

from __future__ import annotations

from pathlib import Path
import sys
import tempfile
import unittest

PIPELINE_DIR = Path(__file__).resolve().parent
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

import build_corpus
import reading_fixes
import validate_corpus


def _build_synthetic_modern_paper(cloze_passage: str) -> str:
    bank_lines = [
        f"{chr(ord('A') + i)}) word{chr(ord('a') + i)}" for i in range(15)
    ]
    match_passages = [
        f"{chr(ord('A') + i)}) Paragraph {chr(ord('A') + i)} sample content for validation."
        for i in range(9)
    ]
    match_statements = [f"{n}. Statement {n} sample." for n in range(36, 46)]

    def _careful_section(index: int, start_q: int) -> list[str]:
        prose = (
            f"Passage {index} prose content repeated to exceed the minimum length "
            "requirement for careful reading validation across modern CET-4 papers. "
            "Additional sentences ensure at least one hundred and fifty characters."
        )
        lines = [f"=== READING:Careful:Passage {index} ===", prose]
        for q in range(start_q, start_q + 5):
            lines.extend(
                [
                    f"{q}. Question {q} stem?",
                    "A) Option A",
                    "B) Option B",
                    "C) Option C",
                    "D) Option D",
                ]
            )
        return lines

    reading_keys = [f"{n}: A" for n in range(26, 56)]
    parts = [
        "=== META ===",
        "id: 2026_06_9",
        "title: Synthetic Modern Paper",
        "session: 2026.06",
        "set: 9",
        "format: modern",
        "source_mode: pdf",
        "listening_mode: none",
        "bili_page: 1",
        "answer_source: synthetic",
        "",
        "=== WRITING ===",
        "Write an essay discussing the role of technology in modern higher education for at least sixty chars.",
        "",
        "=== READING:Cloze ===",
        cloze_passage,
        "",
        "=== READING:ClozeBank ===",
        *bank_lines,
        "",
        "=== READING:Match:Passages ===",
        *match_passages,
        "",
        "=== READING:Match:Statements ===",
        *match_statements,
        "",
        *_careful_section(1, 46),
        "",
        *_careful_section(2, 51),
        "",
        "=== TRANSLATION ===",
        "中国近年来在科技创新和高等教育领域取得了显著成就，越来越多年轻人积极参与社会建设与发展。",
        "",
        "=== KEYS:Reading ===",
        *reading_keys,
    ]
    return "\n".join(parts) + "\n"


class NormalizeClozeBlanksTests(unittest.TestCase):
    def test_strips_underscores_preserving_word_spacing_and_punctuation(self) -> None:
        cases = [
            ("is__[35] important", "is [35] important"),
            ("[27]_______ingredient", "[27] ingredient"),
            ("[28]_______. It", "[28]. It"),
            ("[29] _______ in", "[29] in"),
            ("(碳水化合物的）[30]_______ either", "(碳水化合物的）[30] either"),
            ("sadly__[27] in", "sadly [27] in"),
            ("has ·_· [34] stuck", "has [34] stuck"),
            ("a __·[27] effect", "a [27] effect"),
            ("[26] _.", "[26]."),
            ("beena_ _[31] of", "beena [31] of"),
            ("I [34]._ that", "I [34]. that"),
            ("[35] _· cause", "[35] cause"),
            ("moreefficient. _ Robots", "moreefficient. Robots"),
            ("their _ adapted", "their adapted"),
        ]
        for raw, expected in cases:
            with self.subTest(raw=raw):
                self.assertEqual(build_corpus.normalize_cloze_blanks_text(raw), expected)

    def test_normalize_cloze_blanks_v2_compatibility(self) -> None:
        cases = [
            (
                "a (29_______ recent and ··30___ next [31]_______.",
                "a [29] recent and [30] next [31].",
            ),
            (
                "was e29 found ä27，in has ·_· [34] stuck",
                "was [29] found [27] in has [34] stuck",
            ),
        ]
        for raw, expected in cases:
            with self.subTest(raw=raw):
                normalized = build_corpus.normalize_cloze_blanks_text(
                    reading_fixes.normalize_cloze_blanks_v2(raw)
                )
                self.assertEqual(normalized, expected)
                self.assertNotIn("_", normalized)
                self.assertNotIn("＿", normalized)


class ValidateClozeUnderlinesTests(unittest.TestCase):
    def test_rejects_underscore_markers_in_reading_cloze(self) -> None:
        clean_passage = "Sample [26] [27] [28] [29] [30] [31] [32] [33] [34] [35] end."
        ascii_underscore = "Sample [26]_______ [27] [28] [29] [30] [31] [32] [33] [34] [35] end."
        fullwidth_underscore = "Sample [26]＿＿＿ [27] [28] [29] [30] [31] [32] [33] [34] [35] end."

        with tempfile.TemporaryDirectory() as tmp:
            tmp_dir = Path(tmp)
            index_by_id: dict[str, dict[str, object]] = {"2026_06_9": {"id": "2026_06_9"}}

            clean_path = tmp_dir / "clean.txt"
            clean_path.write_text(_build_synthetic_modern_paper(clean_passage), encoding="utf-8")
            clean_res = validate_corpus.validate_paper_file(clean_path, index_by_id)
            self.assertEqual(clean_res.errors, [])

            for label, passage in (
                ("ascii_underscore", ascii_underscore),
                ("fullwidth_underscore", fullwidth_underscore),
            ):
                with self.subTest(label=label):
                    bad_path = tmp_dir / f"{label}.txt"
                    bad_path.write_text(_build_synthetic_modern_paper(passage), encoding="utf-8")
                    res = validate_corpus.validate_paper_file(bad_path, index_by_id)
                    self.assertTrue(
                        any("cloze" in err.lower() for err in res.errors),
                        f"Expected cloze error for {label}, got: {res.errors}",
                    )


if __name__ == "__main__":
    unittest.main()
