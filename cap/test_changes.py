#!/usr/bin/env python3
# python3 cap/test_changes.py: cap/changes.py - which staged files are book pages, the line each gets,
# today's section made or added to, a line not repeated.
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import changes  # noqa: E402

BASE = """# Solving CAP - changes

Intro.

## On the site

| edition | parts |
|---|---|
| en | 1 |

## 2026-11-30

- en: Part 1 on dbinvent.com/book/
"""


class LineFor(unittest.TestCase):
    def setUp(self):
        self.title = changes.title_of
        changes.title_of = lambda path: "The write path, statement by statement"

    def tearDown(self):
        changes.title_of = self.title

    def test_pages(self):
        self.assertEqual(changes.line_for("cap/p1/14-the-write-path.md"), "- en 1.14 The write path, statement by statement")
        self.assertEqual(changes.line_for("cap/ru/p1/14-the-write-path.md"), "- ru 1.14 The write path, statement by statement")
        self.assertEqual(changes.line_for("cap/p2/00-part.md"), "- en: Part 2, the part page")
        self.assertEqual(changes.line_for("cap/README.md"), "- en: the front page")
        self.assertEqual(changes.line_for("cap/ru/README.md"), "- ru: the front page")

    def test_a_part_past_nine(self):
        self.assertEqual(changes.line_for("cap/p10/01-x.md"), "- en 10.01 The write path, statement by statement")

    def test_not_book_content(self):
        for p in ("cap/p1/14_status.md", "cap/PLAN.md", "cap/VERIFY.md", "cap/part1.md", "cap/book.md",
                  "cap/changes.md", "cap/img/x.svg", "index.md", "cap/ex/README.md"):
            self.assertIsNone(changes.line_for(p), p)


class LinesFor(unittest.TestCase):
    def setUp(self):
        self.title = changes.title_of
        changes.title_of = lambda path: "T"

    def tearDown(self):
        changes.title_of = self.title

    def test_a_few_pages_each_a_line(self):
        self.assertEqual(changes.lines_for(["cap/p1/02-x.md", "cap/p1/03-y.md", "cap/p1/03_status.md"]),
                         ["- en 1.02 T", "- en 1.03 T"])

    def test_many_pages_of_a_part_one_line(self):
        ps = ["cap/p2/00-part.md"] + [f"cap/p2/{n:02d}-c.md" for n in range(1, 8)] + ["cap/README.md", "cap/ru/p1/01-a.md"]
        self.assertEqual(changes.lines_for(ps),
                         ["- en: Part 2, 7 chapters and the part page", "- en: the front page", "- ru 1.01 T"])


class TitleOf(unittest.TestCase):
    def test_quotes(self):
        import subprocess
        real = subprocess.run
        for front, want in (('title: "Double"', "Double"), ("title: 'Single'", "Single"), ("title: Bare words", "Bare words")):
            subprocess.run = lambda *a, **k: type("R", (), {"stdout": f"---\n{front}\n---\n# x\n"})()
            try:
                self.assertEqual(changes.title_of("cap/p1/01-x.md"), want)
            finally:
                subprocess.run = real


class Add(unittest.TestCase):
    def test_a_heading_last_without_newline(self):
        text, new = changes.add(BASE + "\n## 2026-12-03", ["- en 1.04 Four"], "2026-12-03")
        self.assertEqual(new, ["- en 1.04 Four"])
        self.assertIn("## 2026-12-03\n- en 1.04 Four\n", text)

    def test_new_day_goes_first_after_on_the_site(self):
        text, new = changes.add(BASE, ["- en 1.02 Two"], "2026-12-01")
        self.assertEqual(new, ["- en 1.02 Two"])
        self.assertLess(text.index("## On the site"), text.index("## 2026-12-01"))
        self.assertLess(text.index("## 2026-12-01"), text.index("## 2026-11-30"))
        self.assertIn("## 2026-12-01\n\n- en 1.02 Two\n", text)

    def test_same_day_adds_once(self):
        text, new = changes.add(BASE, ["- en 1.02 Two"], "2026-11-30")
        self.assertEqual(new, ["- en 1.02 Two"])
        self.assertIn("- en: Part 1 on dbinvent.com/book/\n- en 1.02 Two\n", text)
        again, more = changes.add(text, ["- en 1.02 Two"], "2026-11-30")
        self.assertEqual(more, [])
        self.assertEqual(again, text)

    def test_the_table_is_kept(self):
        text, _ = changes.add(BASE, ["- en 1.03 Three"], "2026-12-02")
        self.assertIn("| en | 1 |", text)


if __name__ == "__main__":
    unittest.main()
