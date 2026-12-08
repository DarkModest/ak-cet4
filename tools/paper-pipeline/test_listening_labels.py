"""Regression tests for shared listening notice detection and mid-line listening split."""

from __future__ import annotations

from pathlib import Path
import sys
import unittest

PIPELINE_DIR = Path(__file__).resolve().parent
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

import build_corpus
import question_fixes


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


if __name__ == "__main__":
    unittest.main()
