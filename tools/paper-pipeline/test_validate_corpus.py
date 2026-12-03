"""Tests for the proofread report's platform-independent size measurement."""

from __future__ import annotations

import sys
from pathlib import Path
import tempfile
import unittest

PIPELINE_DIR = Path(__file__).resolve().parent
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

import validate_corpus


def _write_paper(papers_dir: Path, name: str, body: str, newline: str) -> None:
    target = papers_dir / name
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(body.replace("\n", newline).encode("utf-8"))


class ComputeZipBytesTests(unittest.TestCase):
    def test_crlf_and_lf_checkouts_report_identical_sizes(self) -> None:
        """A CRLF checkout must not inflate the measured bundle size.

        ``core.autocrlf`` rewrites the corpus on Windows, which previously made
        the committed report disagree with the Linux CI run for the same commit.
        """
        body = "=== META ===\nid: 2021_06_1\ntitle: sample\n" + "line\n" * 200

        with tempfile.TemporaryDirectory() as tmp:
            lf_root = Path(tmp) / "lf"
            crlf_root = Path(tmp) / "crlf"
            _write_paper(lf_root, "2021_06/2021_06_1.txt", body, "\n")
            _write_paper(crlf_root, "2021_06/2021_06_1.txt", body, "\r\n")

            lf_size = validate_corpus.compute_zip_bytes(lf_root)
            crlf_size = validate_corpus.compute_zip_bytes(crlf_root)

        self.assertEqual(lf_size, crlf_size)

    def test_index_file_is_normalized_too(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "papers_index.json").write_bytes(b'[{"id": "a"}]\r\n')
            _write_paper(root, "2021_06/2021_06_1.txt", "=== META ===\nid: a\n", "\r\n")

            with_index = validate_corpus.compute_zip_bytes(root)

        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "papers_index.json").write_bytes(b'[{"id": "a"}]\n')
            _write_paper(root, "2021_06/2021_06_1.txt", "=== META ===\nid: a\n", "\n")

            lf_only = validate_corpus.compute_zip_bytes(root)

        self.assertEqual(with_index, lf_only)


if __name__ == "__main__":
    unittest.main()
