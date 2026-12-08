"""Regression tests for shared listening notice detection and mid-line listening split."""

from __future__ import annotations

from pathlib import Path
import sys
import tempfile
import unittest

PIPELINE_DIR = Path(__file__).resolve().parent
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

import build_corpus
import question_fixes
import validate_corpus


class SharedListeningNoticeTests(unittest.TestCase):
    def test_detects_missed_pdf_shared_listening_phrasings(self) -> None:
        cases = [
            (["说明：本套真题听力与第2 套内容完全一样"], "2"),
            (["说明：本套真题听力与第二套真题的一致"], "2"),
            (["说明：本套真题听力与前2套内容完全一样，只是顺序不一样"], "2"),
            (["注：本套听力与2026 年6 月第1 套听力或第2 套听力相同"], "2"),
            (["注：本套听力内容与第一套相同"], "1"),
        ]
        for lines, expected in cases:
            with self.subTest(lines=lines):
                self.assertEqual(question_fixes.is_shared_listening_notice(lines), expected)

    def test_returns_none_for_standard_or_empty_lines(self) -> None:
        self.assertIsNone(question_fixes.is_shared_listening_notice([]))
        self.assertIsNone(
            question_fixes.is_shared_listening_notice(
                ["Part I Writing", "Part II Listening Comprehension"]
            )
        )


class SplitMajorPartsMidlineListeningTests(unittest.TestCase):
    def test_splits_midline_ocr_corrupted_listening_headers(self) -> None:
        headers = [
            "Il Part Listening Comprehension (25 minutes)",
            "Part ]I Listening Comprehension ( 25 minutes)",
            "Part :U: Listening Comprehension (25 minutes)",
        ]
        for marker in headers:
            with self.subTest(marker=marker):
                lines = [
                    "Part I Writing",
                    f"For this part, write an essay. {marker} Section A",
                    "1.",
                    "A) Option A",
                    "Part III Reading Comprehension",
                    "Passage text",
                ]
                buckets = build_corpus.split_major_parts(lines)
                writing_joined = " ".join(buckets["writing"])
                listening_joined = " ".join(buckets["listening"])
                self.assertIn("For this part, write an essay.", writing_joined)
                self.assertNotIn("Listening Comprehension", writing_joined)
                self.assertNotIn("Section A", writing_joined)
                self.assertIn("Section A", listening_joined)
                self.assertIn("A) Option A", listening_joined)


def _make_valid_paper_text(
    listening_mode: str = "standard",
    bili_page: str = "27",
    bili_bvid: str | None = None,
) -> str:
    meta_lines = [
        "=== META ===",
        "id: 2020_07_1",
        "title: Sample Paper",
        "session: 2020.07",
        "set: 1",
        "format: modern",
        "source_mode: pdf",
        f"listening_mode: {listening_mode}",
    ]
    if bili_bvid:
        meta_lines.append(f"bili_bvid: {bili_bvid}")
    meta_lines.extend([f"bili_page: {bili_page}", "answer_source: synthetic"])

    def mcq(start: int, end: int) -> list[str]:
        out: list[str] = []
        for q in range(start, end + 1):
            out.extend([f"{q}. Question {q}?", "A) One", "B) Two", "C) Three", "D) Four"])
        return out

    blocks = [
        "\n".join(meta_lines),
        "=== WRITING ===\nWrite a short essay with at least sixty characters of English prose here.",
        "=== LISTENING:Section A ===\n" + "\n".join(mcq(1, 7)),
        "=== LISTENING:Section B ===\n" + "\n".join(mcq(8, 15)),
        "=== LISTENING:Section C ===\n" + "\n".join(mcq(16, 25)),
        "=== READING:Cloze ===\n" + " ".join(f"[{n}]" for n in range(26, 36)),
        "=== READING:ClozeBank ===\n" + "\n".join(f"{chr(65 + i)}) word{chr(97 + i)}" for i in range(15)),
        "=== READING:Match:Passages ===\n" + "\n".join(f"{chr(65 + i)}) Paragraph {i}." for i in range(9)),
        "=== READING:Match:Statements ===\n" + "\n".join(f"{n}. Statement {n}." for n in range(36, 46)),
        "=== READING:Careful:Passage 1 ===\n" + ("Prose sentence for passage one. " * 6) + "\n" + "\n".join(mcq(46, 50)),
        "=== READING:Careful:Passage 2 ===\n" + ("Prose sentence for passage two. " * 6) + "\n" + "\n".join(mcq(51, 55)),
        "=== TRANSLATION ===\n" + ("这是一段用于测试的中文翻译文本，包含超过三十个汉字以确保验证通过。" * 2),
        "=== KEYS:Listening ===\n" + "\n".join(f"{q}: A" for q in range(1, 26)),
        "=== KEYS:Reading ===\n" + "\n".join(f"{q}: A" for q in range(26, 56)),
    ]
    return "\n\n".join(blocks) + "\n"


class ValidatorListeningRulesTests(unittest.TestCase):
    def _validate_text(self, text: str) -> validate_corpus.ValidationResult:
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "2020_07_1.txt"
            path.write_text(text, encoding="utf-8")
            return validate_corpus.validate_paper_file(
                path,
                {"2020_07_1": {"id": "2020_07_1"}, "2020_07_2": {"id": "2020_07_2"}},
            )

    def test_accepts_standard_with_positive_bili_page(self) -> None:
        res = self._validate_text(
            _make_valid_paper_text(listening_mode="standard", bili_page="27", bili_bvid="BV1kdz3YkEET")
        )
        self.assertEqual(res.errors, [])

    def test_rejects_shared_with_listening_mode(self) -> None:
        res = self._validate_text(_make_valid_paper_text(listening_mode="shared_with:2020_07_2"))
        self.assertTrue(any("Invalid listening_mode" in err for err in res.errors))

    def test_rejects_standard_without_positive_numeric_bili_page(self) -> None:
        for bad_page in ("none", "0", "abc"):
            with self.subTest(bili_page=bad_page):
                res = self._validate_text(_make_valid_paper_text(listening_mode="standard", bili_page=bad_page))
                self.assertTrue(
                    any("positive integer bili_page" in err for err in res.errors),
                    f"Expected bili_page error for {bad_page!r}, got {res.errors}",
                )


class InlineSharedListeningBuilderTests(unittest.TestCase):
    def test_inlines_questions_keys_and_fallback_bili_page(self) -> None:
        src_spec = build_corpus.PaperSpec(
            paper_id="2020_09_1",
            session="2020.09",
            set_num=1,
            title="Set 1",
            pdf_path=Path("dummy1.pdf"),
            bili_page="28",
        )
        src_content = build_corpus.PaperContent(
            listening={
                "Section A": [build_corpus.QuestionItem(num=1, stem="Q1", options={"A": "a", "B": "b", "C": "c", "D": "d"})],
                "Section B": [],
                "Section C": [],
            },
            listening_keys={q: "A" for q in range(1, 26)},
        )
        preserve_spec = build_corpus.PaperSpec(
            paper_id="2020_09_2",
            session="2020.09",
            set_num=2,
            title="Set 2",
            pdf_path=Path("dummy2.pdf"),
            bili_page="27",
        )
        preserve_content = build_corpus.PaperContent(shared_listening_from="2020_09_1")
        fallback_spec = build_corpus.PaperSpec(
            paper_id="2020_09_3",
            session="2020.09",
            set_num=3,
            title="Set 3",
            pdf_path=Path("dummy3.pdf"),
            bili_page="none",
        )
        fallback_content = build_corpus.PaperContent(shared_listening_from="2020_09_1")

        out = build_corpus._inline_shared_listening([
            (src_spec, src_content),
            (preserve_spec, preserve_content),
            (fallback_spec, fallback_content),
        ])
        out_by_id = {s.paper_id: (s, c) for s, c in out}

        self.assertEqual(out_by_id["2020_09_2"][0].bili_page, "27")
        self.assertEqual(out_by_id["2020_09_3"][0].bili_page, "28")
        self.assertEqual(len(out_by_id["2020_09_3"][1].listening["Section A"]), 1)
        self.assertEqual(len(out_by_id["2020_09_3"][1].listening_keys), 25)

    def test_render_canonical_txt_emits_bili_bvid_only_when_set(self) -> None:
        spec_with = build_corpus.PaperSpec(
            paper_id="2020_07_1",
            session="2020.07",
            set_num=1,
            title="Title",
            pdf_path=Path("dummy.pdf"),
            bili_page="27",
            bili_bvid="BV1kdz3YkEET",
        )
        spec_without = build_corpus.PaperSpec(
            paper_id="2020_07_2",
            session="2020.07",
            set_num=2,
            title="Title",
            pdf_path=Path("dummy.pdf"),
            bili_page="28",
        )
        content = build_corpus.PaperContent(listening_mode="none")
        self.assertIn("bili_bvid: BV1kdz3YkEET\nbili_page: 27", build_corpus.render_canonical_txt(spec_with, content))
        self.assertNotIn("bili_bvid:", build_corpus.render_canonical_txt(spec_without, content))


if __name__ == "__main__":
    unittest.main()
