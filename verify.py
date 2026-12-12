#!/usr/bin/env python3
# /// script
# requires-python = ">=3.11"
# dependencies = [
#   "pdfminer.six>=20260107",
#   "pyyaml>=6.0.4",
# ]
#
# [tool.ty.project-manager]
# script = "uv"
# ///
"""Check a rendered proposal, letter set, or attendance set against expected.json
and its YAML.

    uv run verify.py proposal.pdf
    uv run verify.py proposal.pdf --data events/other/proposal.yaml
    uv run verify.py proposal.pdf --genericity
    uv run verify.py undangan.pdf --data events/other/undangan.yaml
    uv run verify.py absensi.pdf --data events/other/absensi.yaml

The document kind is read from the PDF: a proposal is checked against the layout
contract, a letter set against its recipient list, an attendance set against the
sheet geometry. Each check prints PASS or FAIL with the measured value; the exit
status is 1 when any check fails, or 2 on usage or input errors.
"""

import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
from collections.abc import Iterator, Sequence
from itertools import pairwise
from pathlib import Path
from typing import Any

import yaml
from pdfminer.high_level import extract_pages
from pdfminer.layout import LTChar, LTLine, LTRect, LTTextLine

HERE = Path(__file__).resolve().parent
TEMPLATE = "events/_template/proposal.yaml"
POINTER = "events/aktif.yaml"
NUMBER = re.compile(r"^\s*(\d+)\.\s*")
LETTER_NUMBER = re.compile(r"^\d{3}/\S+$")
ABSENSI_TITLE = "DAFTAR HADIR DATANG"
LEFT_DOUBLE_QUOTE = "\u201c"
DOUBLE_QUOTES = "\u201c\u201d"
# Times New Roman vertical metrics, as a fraction of the font size. `y` in the
# line records is the top of the line box, so the baseline sits `ASCENT` below
# it and the top of a capital `ASCENT - CAP_HEIGHT` below it.
ASCENT = 0.891
CAP_HEIGHT = 0.662

PageData = dict[str, Any]
Spec = dict[str, Any]
LayoutItem = LTTextLine | LTLine | LTRect | LTChar


def walk(obj: Any) -> Iterator[LayoutItem]:
    if isinstance(obj, (LTTextLine, LTLine, LTRect, LTChar)):
        yield obj
    elif hasattr(obj, "_objs"):
        for child in obj._objs:
            yield from walk(child)


def load_yaml(path: Path) -> dict[str, Any]:
    loaded = yaml.safe_load(path.read_text(encoding="utf-8"))
    if not isinstance(loaded, dict):
        raise yaml.YAMLError(f"{path}: expected a YAML mapping")
    return loaded


def read_pdf(path: Path) -> list[PageData]:
    """Return one dict per page: size, text lines, characters, rules, rects."""
    pages: list[PageData] = []
    for page in extract_pages(str(path)):
        height = page.height
        lines: list[dict[str, Any]] = []
        chars: list[dict[str, Any]] = []
        rules: list[dict[str, float]] = []
        rects: list[dict[str, float]] = []
        for obj in walk(page):
            if isinstance(obj, LTTextLine):
                raw = obj.get_text()
                text = " ".join(raw.split())
                if text:
                    # `x0` is the line box, which includes leading spaces the
                    # source document typed. `ink` is where the first glyph
                    # starts, which is what a column alignment is measured on.
                    ink = [
                        c.x0
                        for c in obj
                        if isinstance(c, LTChar) and c.get_text().strip()
                    ]
                    lines.append(
                        {
                            "y": height - obj.y1,
                            "x0": obj.x0,
                            "ink": min(ink) if ink else obj.x0,
                            "x1": obj.x1,
                            "text": text,
                            "raw": raw,
                        }
                    )
                for char in obj:
                    if isinstance(char, LTChar):
                        chars.append(
                            {
                                "x0": char.x0,
                                "x1": char.x1,
                                "y": height - char.y1,
                                "size": char.size,
                                "font": char.fontname.split("+")[-1],
                                "text": char.get_text(),
                                "ink": char.get_text().strip() != "",
                            }
                        )
            elif isinstance(obj, LTChar):
                chars.append(
                    {
                        "x0": obj.x0,
                        "x1": obj.x1,
                        "y": height - obj.y1,
                        "size": obj.size,
                        "font": obj.fontname.split("+")[-1],
                        "text": obj.get_text(),
                        "ink": obj.get_text().strip() != "",
                    }
                )
            elif isinstance(obj, (LTLine, LTRect)):
                y0, y1 = height - obj.y1, height - obj.y0
                if y1 - y0 < 1.5:
                    rules.append({"y": (y0 + y1) / 2, "x0": obj.x0, "x1": obj.x1})
                elif y1 - y0 >= 1.5:
                    rects.append({"x0": obj.x0, "x1": obj.x1, "y0": y0, "y1": y1})
        pages.append(
            {
                "width": page.width,
                "height": height,
                "lines": lines,
                "chars": chars,
                "rules": rules,
                "rects": rects,
            }
        )
    return pages


class Report:
    failed: int

    def __init__(self) -> None:
        self.failed = 0

    def check(self, name: str, ok: bool, detail: str) -> None:
        print(f"{'PASS' if ok else 'FAIL'}  {name:<20} {detail}")
        if not ok:
            self.failed += 1

    def note(self, name: str, detail: str) -> None:
        print(f"NOTE  {name:<20} {detail}")


def joined(problems: Sequence[str], limit: int = 3) -> str:
    """Failure detail: the first few problems and how many more there were."""
    if len(problems) <= limit:
        return "; ".join(problems)
    return "; ".join(problems[:limit]) + f"; and {len(problems) - limit} more"


def near(value: float, target: float, tolerance: float) -> bool:
    return abs(value - target) <= tolerance


def page_text(page: PageData) -> str:
    return " ".join(line["text"] for line in page["lines"])


def find_page(pages: Sequence[PageData], anchor: str) -> int | None:
    """First page whose text carries the anchor, 1-based; None when absent."""
    return next(
        (i + 1 for i, page in enumerate(pages) if anchor in page_text(page)),
        None,
    )


def check_paper(report: Report, pages: Sequence[PageData], spec: Spec) -> None:
    width, height = spec["paper"]
    ok = all(
        near(page["width"], width, 0.5) and near(page["height"], height, 0.5)
        for page in pages
    )
    report.check(
        "paper",
        ok,
        f"A4 {pages[0]['width']:.2f} x {pages[0]['height']:.2f}pt",
    )


def check_pages(
    report: Report,
    pages: Sequence[PageData],
    spec: Spec,
    reference: bool,
) -> None:
    """Pagination follows the data, so the count is pinned for the reference
    event only; any other event is free to run longer or shorter.
    """
    expected = spec["page_count"]
    if not reference:
        report.note(
            "pages",
            f"{len(pages)} pages (count pinned for the reference event only)",
        )
        return
    report.check(
        "pages",
        len(pages) == expected,
        f"{len(pages)} pages (expected {expected})",
    )


def check_order(report: Report, pages: Sequence[PageData], spec: Spec) -> None:
    """Each section opens its page and its required blocks appear on it or later,
    so an event whose prose runs longer still passes.
    """
    problems: list[str] = []
    seen: list[tuple[int, str]] = []
    for section in spec["sections"]:
        anchor = section["anchor"]
        number = find_page(pages, anchor)
        if number is None:
            problems.append(f"missing section {anchor!r}")
            continue
        seen.append((number, anchor))
        for needle in section["contains"]:
            if find_page(pages[number - 1 :], needle) is None:
                problems.append(f"{anchor!r}: missing {needle!r}")
    numbers = [number for number, _ in seen]
    if numbers != sorted(numbers):
        problems.append(f"sections out of order: {seen}")
    report.check("order", not problems, "; ".join(problems) or "every section in place")


def check_fonts(report: Report, pages: Sequence[PageData], spec: Spec) -> None:
    allowed = set(spec["fonts"])
    used = {char["font"] for page in pages for char in page["chars"]}
    extra = sorted(used - allowed)
    report.check("fonts", not extra, ", ".join(extra) or ", ".join(sorted(used)))


def check_margins(report: Report, pages: Sequence[PageData], spec: Spec) -> None:
    frame, tol = spec["frame"], spec["tolerance"]
    lefts: list[float] = []
    rights: list[float] = []
    for page in pages:
        ink = [c for c in page["chars"] if c["ink"]]
        if not ink:
            continue
        lefts.append(min(c["x0"] for c in ink))
        rights.append(max(c["x1"] for c in ink))
    left, right = min(lefts), max(rights)
    report.check(
        "margins",
        near(left, frame["left"], tol)
        and near(right, frame["right"], spec["overflow_tolerance"]),
        f"left {left:.2f} (expected {frame['left']}), "
        f"right {right:.2f} (expected {frame['right']})",
    )


def check_overflow(report: Report, pages: Sequence[PageData], spec: Spec) -> None:
    """No inked glyph may pass the right margin; glyph advance may overshoot by
    under a point on a justified line.
    """
    frame = spec["frame"]
    limit = frame["right"] + spec["overflow_tolerance"]
    worst = max(
        (c["x1"], page_number + 1)
        for page_number, page in enumerate(pages)
        for c in page["chars"]
        if c["ink"]
    )
    report.check(
        "no-overflow",
        worst[0] <= limit,
        f"rightmost glyph {worst[0]:.2f} on p{worst[1]} (limit {limit:.2f})",
    )


def check_pitch(report: Report, pages: Sequence[PageData], spec: Spec) -> None:
    rule = spec["body_pitch"]
    number = find_page(pages, rule["anchor"])
    if number is None:
        report.check("pitch", False, f"no page carries {rule['anchor']!r}")
        return
    page = pages[number - 1]
    ys = sorted(
        {round(line["y"], 2) for line in page["lines"] if 130 <= line["x0"] <= 160}
    )
    gaps = [round(b - a, 2) for a, b in pairwise(ys) if 5 < b - a < 40]
    if not gaps:
        report.check("pitch", False, "no body lines found")
        return
    counts = {gap: gaps.count(gap) for gap in set(gaps)}
    common = max(counts, key=lambda gap: counts[gap])
    report.check(
        "pitch",
        near(common, rule["value"], rule["tolerance"]),
        f"modal gap {common:.2f}pt over {counts[common]} of {len(gaps)} lines "
        f"(expected {rule['value']})",
    )


def check_heading_gap(report: Report, pages: Sequence[PageData], spec: Spec) -> None:
    """The white under a title is what the eye compares, not the baseline
    distance: a shaded banner ends at the strip edge, a plain title at its
    baseline. So the gap is measured from that edge to the cap top of the first
    line under the title. A title block that ends one line early still leaves the
    same white, because the gap is set after the block, not per line.
    """
    rule = spec["heading_gap"]
    problems: list[str] = []
    for anchor, target in rule["expected"].items():
        number = find_page(pages, anchor)
        if number is None:
            problems.append(f"{anchor!r} missing")
            continue
        page = pages[number - 1]
        lines = sorted(page["lines"], key=lambda line: line["y"])
        last = 0
        while (
            last + 1 < len(lines)
            and lines[last + 1]["y"] - lines[last]["y"] <= rule["leading"]
        ):
            last += 1
        if last + 1 >= len(lines):
            problems.append(f"{anchor!r} has no line under its title")
            continue
        size = next(
            (
                c["size"]
                for c in page["chars"]
                if c["ink"] and abs(c["y"] - lines[last]["y"]) < 0.6
            ),
            12,
        )
        baseline = lines[last]["y"] + ASCENT * size
        strip = [
            r
            for r in page["rects"]
            if r["x1"] - r["x0"] > 300 and r["y0"] - 1.0 <= baseline <= r["y1"] + 1.0
        ]
        edge = strip[0]["y1"] if strip else baseline
        under = next(
            (
                c["size"]
                for c in page["chars"]
                if c["ink"] and abs(c["y"] - lines[last + 1]["y"]) < 0.6
            ),
            12,
        )
        cap_top = lines[last + 1]["y"] + (ASCENT - CAP_HEIGHT) * under
        gap = cap_top - edge
        if not near(gap, target, rule["tolerance"]):
            problems.append(f"{anchor!r} {gap:.2f} (expected {target:.2f})")
    report.check(
        "heading-gap",
        not problems,
        joined(problems) if problems else f"{len(rule['expected'])} titles",
    )


def banners(page: PageData) -> list[dict[str, float]]:
    """Section banners are the wide bands; the cover strips are shorter."""
    return [
        r
        for r in page["rects"]
        if r["x1"] - r["x0"] > 300 and 19 <= r["y1"] - r["y0"] <= 30
    ]


def check_banner_height(report: Report, pages: Sequence[PageData], spec: Spec) -> None:
    rule = spec["banner"]
    heights = [r["y1"] - r["y0"] for page in pages for r in banners(page)]
    ok = len(heights) == rule["count"] and all(
        near(h, rule["height"], rule["tolerance"]) for h in heights
    )
    report.check(
        "banner-height",
        ok,
        f"{len(heights)} banners, heights "
        f"{min(heights, default=0):.2f}-{max(heights, default=0):.2f}pt "
        f"(expected {rule['count']} x {rule['height']}pt)",
    )


def check_banner_width(report: Report, pages: Sequence[PageData], spec: Spec) -> None:
    """Defect 6: the reference banner bleeds 1.4pt past the text frame."""
    frame, tol = spec["frame"], spec["tolerance"]
    worst: tuple[float, float, float] | None = None
    for page in pages:
        for rect in banners(page):
            for measured, expected in (
                (rect["x0"], frame["left"]),
                (rect["x1"], frame["right"]),
            ):
                error = abs(measured - expected)
                if worst is None or error > worst[0]:
                    worst = (error, measured, expected)
    ok = worst is not None and worst[0] <= tol
    detail = (
        f"worst edge {worst[1]:.2f} (expected {worst[2]:.2f}, off by {worst[0]:.2f}pt)"
        if worst is not None
        else "no banner found"
    )
    report.check("banner-width", ok, detail)


def markup_text(s: str) -> str:
    """A YAML string with its _italic_ markers removed."""
    return "".join(text for text, _ in italic_runs(s))


def italic_runs(s: str) -> list[tuple[str, bool]]:
    """Split a YAML string on its _markers_, returning (text, italic) runs."""
    runs: list[tuple[str, bool]] = []
    buf: list[str] = []
    italic = False
    for ch in str(s):
        if ch == "_":
            if buf:
                runs.append(("".join(buf), italic))
                buf = []
            italic = not italic
        else:
            buf.append(ch)
    if buf:
        runs.append(("".join(buf), italic))
    return runs


def check_banner_data(
    report: Report,
    pages: Sequence[PageData],
    spec: Spec,
    data: dict[str, Any],
) -> None:
    """Banners take their slant from proposal.yaml like every other block: a
    line is italic exactly where the data marks it, never because a banner
    decided to. Guards the defect where whole banner lines were forced italic.
    """
    rule = spec["banner_data"]
    problems: list[str] = []
    seen = 0
    # The banner prints the activity name and the organisation as one title
    # block, which the template breaks after the name when it does not fit.
    raw = " ".join(str(data[field]) for field in rule["fields"])
    expected = [(ch.upper(), it) for text, it in italic_runs(raw) for ch in text]
    want_text = " ".join("".join(c for c, _ in expected).split())
    want = [(c, it) for c, it in expected if c.strip()]
    for anchor in rule["anchors"]:
        number = find_page(pages, anchor)
        if number is None:
            problems.append(f"no page carries {anchor!r}")
            continue
        rows: dict[float, list[dict[str, Any]]] = {}
        for char in pages[number - 1]["chars"]:
            rows.setdefault(round(char["y"], 1), []).append(char)
        # Walk the page top to bottom, taking only the lines that continue the
        # expected title, so the organisation strip at the foot of the cover is
        # not counted twice.
        read = ""
        glyphs: list[dict[str, Any]] = []
        for y in sorted(rows):
            line = sorted(rows[y], key=lambda c: c["x0"])
            text = " ".join("".join(c["text"] for c in line).split())
            candidate = (read + " " + text).strip()
            if text and candidate != read and want_text.startswith(candidate):
                read = candidate
                glyphs.extend(c for c in line if c["text"].strip())
        if read != want_text:
            problems.append(f"p{number}: banner reads {read!r}, expected {want_text!r}")
            continue
        seen += 1
        if len(glyphs) != len(want):
            problems.append(f"p{number}: {len(glyphs)} glyphs, expected {len(want)}")
            continue
        got = [(c["text"], "Italic" in c["font"]) for c in glyphs]
        wrong = sum(
            1
            for (g, gi), (w, wi) in zip(got, want, strict=True)
            if g.upper() != w or gi != wi
        )
        if wrong:
            problems.append(
                f"p{number}: {wrong} of {len(want)} glyphs do not follow the data"
            )
    report.check(
        "banner-data",
        not problems,
        "; ".join(problems) if problems else f"{seen} banners follow the data",
    )


def line_chars(page: PageData, line: dict[str, Any]) -> list[dict[str, Any]]:
    """The inked characters of one line, left to right. Filtered by x because a
    raised glyph sits above the line box, not inside its y band.
    """
    return sorted(
        (
            c
            for c in page["chars"]
            if c["ink"]
            and line["x0"] - 1 <= c["x0"] <= line["x1"] + 1
            and line["y"] - 20 <= c["y"] <= line["y"] + 20
        ),
        key=lambda c: c["x0"],
    )


def suffix_problems(
    chars: Sequence[dict[str, Any]],
    want: int,
    caps: bool,
) -> list[str]:
    """An English ordinal suffix is a small raised lowercase run right after its
    digit: the reference prints `12th`, never `12TH`. In the caps form it is also
    the only lowercase run on the line.
    """
    problems: list[str] = []
    suffixes: list[Sequence[dict[str, Any]]] = []
    i = 0
    while i < len(chars):
        if chars[i]["text"].isalpha() and chars[i]["text"].islower():
            j = i
            while (
                j < len(chars)
                and chars[j]["text"].isalpha()
                and chars[j]["text"].islower()
            ):
                j += 1
            run = chars[i:j]
            after_digit = i > 0 and chars[i - 1]["text"].isdigit()
            if after_digit:
                suffixes.append(run)
            elif caps:
                word = "".join(c["text"] for c in run)
                problems.append(f"lowercase {word!r} is not an ordinal suffix")
            i = j
        else:
            i += 1
    if len(suffixes) != want:
        problems.append(f"{len(suffixes)} ordinal suffix(es), expected {want}")
    if suffixes:
        full = max(c["size"] for c in chars)
        big = [
            "".join(c["text"] for c in run)
            for run in suffixes
            if any(c["size"] >= full - 0.2 for c in run)
        ]
        if big:
            problems.append(f"suffix {big} is not smaller than {full:.1f}pt")
    return problems


def check_theme_case(
    report: Report,
    pages: Sequence[PageData],
    spec: Spec,
    data: dict[str, Any],
) -> None:
    """Caps are a display style, not data. The cover sets the theme in caps and
    the theme section prints the YAML's own casing; the ordinal suffix is the
    one lowercase run in both. Guards the defect where one of the two decided
    the casing for the other.
    """
    rule = spec["theme_case"]
    theme = markup_text(str(data[rule["field"]]))
    want = len(re.findall(r"(?i)[0-9](?:st|nd|rd|th)", theme))
    problems: list[str] = []

    cover = pages[0]
    line = next(
        (
            item
            for item in cover["lines"]
            if item["text"].strip(DOUBLE_QUOTES).lower() == theme.lower()
        ),
        None,
    )
    if line is None:
        problems.append("cover carries no theme line")
    else:
        problems.extend(
            f"cover: {p}"
            for p in suffix_problems(line_chars(cover, line), want, caps=True)
        )

    number = find_page(pages, rule["section_anchor"])
    if number is None:
        problems.append(f"no page carries {rule['section_anchor']!r}")
    else:
        page = pages[number - 1]
        line = next(
            (
                item
                for item in page["lines"]
                if item["text"].strip(DOUBLE_QUOTES) == theme
            ),
            None,
        )
        if line is None:
            shown = [
                item["text"]
                for item in page["lines"]
                if item["text"].startswith(LEFT_DOUBLE_QUOTE)
            ]
            problems.append(
                f"theme section reads {shown[:2] or 'nothing quoted'} not {theme!r}"
            )
        else:
            if not line["text"].startswith(LEFT_DOUBLE_QUOTE):
                problems.append("theme section is not quoted")
            problems.extend(
                f"section: {p}"
                for p in suffix_problems(line_chars(page, line), want, caps=False)
            )

    report.check(
        "theme-case",
        not problems,
        "; ".join(problems)
        if problems
        else f"caps on the cover, data casing in {rule['section_anchor']}",
    )


def check_roster_columns(
    report: Report,
    pages: Sequence[PageData],
    spec: Spec,
) -> None:
    """Every colon on the roster sits on one x, every value starts on the x that
    colon opens, and continuation lines that carry no label start there too.
    """
    rule = spec["roster_columns"]
    number = find_page(pages, rule["anchor"])
    if number is None:
        report.check("roster-columns", False, f"no page carries {rule['anchor']!r}")
        return
    page = pages[number - 1]
    colons = sorted({round(c["x0"], 2) for c in page["chars"] if c["text"] == ":"})
    tolerance = spec["tolerance"]
    problems: list[str] = []
    if len(colons) != 1:
        problems.append(f"colons at {colons}")
    elif abs(colons[0] - rule["colon"]) > tolerance:
        problems.append(f"colon at {colons[0]:.2f}pt, expected {rule['colon']}")
    # A value line is one whose first ink sits past the colon column: either it
    # starts with the colon itself, or it is a continuation with no label.
    starts = sorted(
        {
            round(line["x0"], 2)
            for line in page["lines"]
            if rule["colon"] + tolerance < line["x0"] < rule["nim"] - tolerance
        }
    )
    if starts:
        first = starts[0]
        if abs(first - rule["value"]) > tolerance:
            problems.append(f"values start at {first:.2f}pt, expected {rule['value']}")
        spread = [x for x in starts if x > rule["value"] + tolerance]
        if spread:
            problems.append(f"values also start at {spread}")
    else:
        problems.append("no value lines found")
    report.check(
        "roster-columns",
        not problems,
        "; ".join(problems)
        if problems
        else f"colons at {colons[0]:.2f}pt, values at {starts[0]:.2f}pt",
    )


def table_spans(page: PageData) -> list[float]:
    """Word draws a table row as one rect per cell; Typst draws one per rule.
    Union the horizontal segments that share a baseline so both measure the
    same thing: the span of the table at that line.
    """
    rows: dict[float, tuple[float, float]] = {}
    for rule in page["rules"]:
        key = round(rule["y"] * 2) / 2
        x0, x1 = rows.get(key, (rule["x0"], rule["x1"]))
        rows[key] = (min(x0, rule["x0"]), max(x1, rule["x1"]))
    return [x1 - x0 for x0, x1 in rows.values() if x1 - x0 > 350]


def check_tables(report: Report, pages: Sequence[PageData], spec: Spec) -> None:
    allowed, tol = spec["table_widths"], spec["table_tolerance"]
    widths = [w for page in pages for w in table_spans(page)]
    bad = [w for w in widths if not any(near(w, target, tol) for target in allowed)]
    missing = [
        target for target in allowed if not any(near(w, target, tol) for w in widths)
    ]
    detail = f"widths {sorted({round(w, 2) for w in widths})} (expected {allowed})"
    if bad:
        detail = f"off-contract widths {sorted({round(w, 2) for w in bad})}"
    elif missing:
        detail = f"missing table width(s) {missing}"
    report.check("table-width", not bad and not missing, detail)


def check_approval_numbers(
    report: Report,
    pages: Sequence[PageData],
    spec: Spec,
) -> None:
    """Defect 5: the reference drops the number of the eighth item."""
    frame, tol = spec["frame"], spec["tolerance"]
    number = find_page(pages, spec["approval_anchor"])
    if number is None:
        report.check(
            "approval-numbers",
            False,
            f"no page carries {spec['approval_anchor']!r}",
        )
        return
    page = pages[number - 1]
    found: set[int] = set()
    for line in page["lines"]:
        match = NUMBER.match(line["text"])
        if match and line["x0"] <= frame["left"] + tol:
            found.add(int(match.group(1)))
    expected = set(range(1, spec["approval_items"] + 1))
    report.check(
        "approval-numbers",
        found == expected,
        f"numbers {sorted(found)} (expected {sorted(expected)})",
    )


def check_signature_columns(
    report: Report,
    pages: Sequence[PageData],
    spec: Spec,
) -> None:
    """Both right-hand signature blocks share one x, so a long name in either
    moves the whole column instead of leaving the block below it behind. The
    left column is fixed at the frame edge; the reference sets its two
    right-hand blocks 3pt apart, which is the defect this check catches.
    """
    rule = spec["signature_columns"]
    frame, tol = spec["frame"], spec["tolerance"]
    number = find_page(pages, rule["anchor"])
    if number is None:
        report.check("signature-columns", False, f"no page carries {rule['anchor']!r}")
        return
    page = pages[number - 1]
    top = next(
        (item["y"] for item in page["lines"] if item["text"].startswith(rule["top"])),
        None,
    )
    if top is None:
        report.check("signature-columns", False, f"no line starts with {rule['top']!r}")
        return
    lines = [
        line
        for line in page["lines"]
        if line["y"] >= top - tol and not line["text"].startswith(rule["centre"])
    ]
    left = sorted(
        {
            round(item["ink"], 2)
            for item in lines
            if near(item["ink"], frame["left"], tol)
        }
    )
    right = sorted(
        {round(item["ink"], 2) for item in lines if item["ink"] > frame["left"] + tol}
    )
    problems: list[str] = []
    if len(left) != 1:
        problems.append(f"left column starts at {left}")
    if len(right) != 1:
        problems.append(f"right column starts at {right}")
    report.check(
        "signature-columns",
        not problems,
        "; ".join(problems)
        if problems
        else f"left at {left[0]:.2f}pt, right at {right[0]:.2f}pt",
    )


def check_rab_numbers(report: Report, pages: Sequence[PageData], spec: Spec) -> None:
    """Defect 2: one row number in the reference sits 10pt off its description.
    Scoped to the budget section: a roster page has rules and numbers too.
    """
    orphans: list[str] = []
    begin = find_page(pages, spec["rab_anchor"])
    end = find_page(pages, spec["rab_end"]) or len(pages) + 1
    if begin is None:
        report.check("rab-numbers", False, f"no page carries {spec['rab_anchor']!r}")
        return
    for page_number in range(begin, min(end, len(pages) + 1)):
        page = pages[page_number - 1]
        numbers = [
            item
            for item in page["lines"]
            if NUMBER.match(item["text"]) and item["x0"] < 150
        ]
        for line in numbers:
            if len(NUMBER.sub("", line["text"]).strip()) > 0:
                continue  # number and description share one run
            sibling = [
                item
                for item in page["lines"]
                if 150 <= item["x0"] <= 175 and abs(item["y"] - line["y"]) <= 0.6
            ]
            if not sibling:
                orphans.append(
                    f"p{page_number} {line['text'].strip()} at y={line['y']:.2f}"
                )
    report.check(
        "rab-numbers",
        not orphans,
        "; ".join(orphans) or "every number shares its row baseline",
    )


def check_tabs(report: Report, pages: Sequence[PageData]) -> None:
    """Defect 3: the reference stores tab characters in the roster headings."""
    hits = [
        f"p{page_number} {line['raw'].strip()!r}"
        for page_number, page in enumerate(pages, start=1)
        for line in page["lines"]
        if "\t" in line["raw"]
    ]
    report.check("no-tabs", not hits, "; ".join(hits[:3]) or "no tab characters")


def check_genericity(report: Report, root: Path, data_rel: Path) -> None:
    """Both a 3-division and a 6-division data file must compile and render."""
    source = (root / data_rel).read_text(encoding="utf-8")
    lines = source.splitlines(keepends=True)
    start = next(i for i, line in enumerate(lines) if line.startswith("  divisi:"))
    end = next(
        i
        for i in range(start + 1, len(lines))
        if lines[i].strip() and not lines[i].startswith("    ")
    )
    block = "".join(lines[start + 1 : end])
    items = [
        chunk for chunk in re.split(r"(?m)^(?=    - nama:)", block) if chunk.strip()
    ]
    failures: list[str] = []
    for count in (3, 6):
        with tempfile.TemporaryDirectory() as tmp_dir:
            tmp = Path(tmp_dir)
            target = tmp / "template"
            shutil.copytree(
                root,
                target,
                ignore=shutil.ignore_patterns(".git", ".venv", "*.pdf"),
            )
            names = [f"Sie Uji {i + 1}" for i in range(count)]
            rebuilt = [
                re.sub(
                    r'(?m)^    - nama: ".*"$',
                    f'    - nama: "{name}"',
                    items[index],
                )
                for index, name in enumerate(names)
            ]
            lines_copy = lines[: start + 1] + rebuilt + lines[end:]
            (target / data_rel).write_text("".join(lines_copy), encoding="utf-8")
            out = tmp / "out.pdf"
            result = subprocess.run(
                [
                    "typst",
                    "compile",
                    "proposal.typ",
                    str(out),
                    "--input",
                    f"data={data_rel.as_posix()}",
                ],
                capture_output=True,
                text=True,
                cwd=target,
                check=False,
            )
            if result.returncode != 0:
                failures.append(
                    f"{count} divisions: compile failed: {result.stderr.strip()[:200]}"
                )
                continue
            text = " ".join(
                line["text"] for page in read_pdf(out) for line in page["lines"]
            )
            missing = [name for name in names if name not in text]
            if missing:
                failures.append(f"{count} divisions: missing {missing}")
    report.check(
        "genericity",
        not failures,
        "; ".join(failures) or "3 and 6 divisions compile and render",
    )


def check_letter_count(
    report: Report,
    pages: Sequence[PageData],
    entries: Sequence[dict[str, Any]],
) -> None:
    ok = len(pages) == len(entries)
    report.check(
        "letter-count",
        ok,
        f"{len(pages)} page(s) for {len(entries)} recipient(s)",
    )


def letter_number(page: PageData) -> str | list[str] | None:
    """The head block's number, the value that carries a three-digit prefix."""
    found = [
        line["text"].split(":", 1)[1].strip()
        for line in page["lines"]
        if line["text"].startswith(":")
        and LETTER_NUMBER.match(line["text"].split(":", 1)[1].strip())
    ]
    return found[0] if len(found) == 1 else (found or None)


def check_letter_numbers(
    report: Report,
    pages: Sequence[PageData],
    data: dict[str, Any],
) -> None:
    """Read from the PDF: every page carries one well-formed number, the code is
    the same throughout, and the sequence rises by one with no gap or repeat.
    The first page is `surat.nomor_awal`, so a template that ignored that field
    or skipped a position fails here.
    """
    s = data["surat"]
    want_first = f"{s['nomor_awal']:03d}/{s['kode']}"
    problems: list[str] = []
    seen: list[str] = []
    for i, page in enumerate(pages):
        number = letter_number(page)
        if number is None or isinstance(number, list):
            problems.append(f"p{i + 1}: {number or 'no number'}")
            continue
        seen.append(number)
    codes = {number.split("/", 1)[1] for number in seen}
    if len(codes) > 1:
        problems.append(f"codes {sorted(codes)}")
    for previous, number in pairwise(seen):
        if int(number.split("/")[0]) != int(previous.split("/")[0]) + 1:
            problems.append(f"{previous} then {number}")
    if seen and seen[0] != want_first:
        problems.append(f"first is {seen[0]}, expected {want_first}")
    report.check(
        "letter-numbers",
        not problems,
        joined(problems)
        or (f"{seen[0]} to {seen[-1]}, one per page, no gap" if seen else "no numbers"),
    )


def addressee_block(page: PageData) -> str | None:
    """The addressee and its continuation lines, up to the salutation. A long
    organisation wraps, so the block is what the letter prints, not one line.
    """
    texts = [line["text"] for line in page["lines"]]
    start = next((i for i, text in enumerate(texts) if text.startswith("Yth.")), None)
    if start is None:
        return None
    end = next(
        (
            i
            for i in range(start + 1, len(texts))
            if texts[i].startswith("Dengan hormat")
        ),
        start + 1,
    )
    return " ".join(" ".join(texts[start:end]).split())


def check_letter_addressee(
    report: Report,
    pages: Sequence[PageData],
    data: dict[str, Any],
) -> None:
    """The addressee block follows the entry's pattern: a personal letter names
    the pronoun, a delegation letter names the organisation without one.
    """
    problems: list[str] = []
    for i, (page, entry) in enumerate(zip(pages, data["penerima"], strict=False)):
        if entry.get("delegasi"):
            head = f"Yth. {entry['nama']}"
        else:
            head = f"Yth. {entry['sapaan']} {entry['nama']}"
        # Typst collapses a run of spaces to one, so the comparison does too.
        want = " ".join(" ".join([head, *entry.get("alamat", ["di tempat"])]).split())
        found = addressee_block(page)
        if found != want:
            problems.append(f"p{i + 1}: {found or 'no addressee'}, expected {want!r}")
    report.check(
        "letter-addressee",
        not problems,
        joined(problems) or "every page addresses its recipient",
    )


def check_letter_pronoun(
    report: Report,
    pages: Sequence[PageData],
    data: dict[str, Any],
) -> None:
    """Read from the PDF: the pronoun on the addressee line is the one the
    opening and the closing use. A delegation letter has none on that line and
    closes with Saudara. This is what keeps a letter from addressing a person
    one way and closing another.
    """
    problems: list[str] = []
    for i, (page, entry) in enumerate(zip(pages, data["penerima"], strict=False)):
        block = addressee_block(page) or ""
        text = " ".join(line["text"] for line in page["lines"])
        if entry.get("delegasi"):
            sapaan: str | None = "Saudara"
            if f"mengundang {entry['delegasi']} orang delegasi" not in text:
                problems.append(f"p{i + 1}: no delegation sentence")
        else:
            sapaan = next(
                (
                    p
                    for p in ("Ibu", "Bapak", "Saudari", "Saudara")
                    if block.startswith(f"Yth. {p} ")
                ),
                None,
            )
            if sapaan is None:
                problems.append(f"p{i + 1}: addressee names no pronoun")
                continue
            if f"kehadiran {sapaan} pada" not in text:
                problems.append(f"p{i + 1}: opening does not address {sapaan}")
        if f"agar {sapaan} berkenan hadir" not in text:
            problems.append(f"p{i + 1}: closing does not address {sapaan}")
    report.check(
        "letter-pronoun",
        not problems,
        joined(problems) or "opening and closing agree with the addressee",
    )


def check_letter_margins(
    report: Report,
    pages: Sequence[PageData],
    spec: Spec,
) -> None:
    """The letter body sits on the letterhead's margins: 80.55pt from the left
    edge, and no ink past the right one.
    """
    margin = spec["letter_frame"]
    problems: list[str] = []
    for i, page in enumerate(pages, start=1):
        inked = [c for c in page["chars"] if c["ink"]]
        left = min(c["x0"] for c in inked)
        right = max(c["x1"] for c in inked)
        limit = page["width"] - margin["right"]
        if abs(left - margin["left"]) > 0.6:
            problems.append(
                f"p{i}: left ink at {left:.2f}pt, expected {margin['left']}pt"
            )
        if right > limit + 0.6:
            problems.append(f"p{i}: right ink at {right:.2f}pt, past {limit:.2f}pt")
    report.check(
        "letter-margins",
        not problems,
        joined(problems) or f"ink from {margin['left']}pt to the right margin",
    )


def check_letter_signature(
    report: Report,
    pages: Sequence[PageData],
    spec: Spec,
) -> None:
    """The right-hand signature block sits on one x: "Hormat kami,", the title,
    the name and the NIM share the column, so the greeting lines up with the
    block it introduces instead of hanging to its left.
    """
    rule = spec["letter_signature"]
    problems: list[str] = []
    for i, page in enumerate(pages, start=1):
        start = next(
            (line["y"] for line in page["lines"] if line["text"] == rule["anchor"]),
            None,
        )
        if start is None:
            problems.append(f"p{i}: no {rule['anchor']!r}")
            continue
        block = [
            line
            for line in page["lines"]
            if line["y"] >= start - 0.5 and line["ink"] > page["width"] / 2
        ]
        xs = sorted({round(line["ink"], 2) for line in block})
        if len(xs) != 1:
            problems.append(f"p{i}: right-hand lines start at {xs}")
    report.check(
        "letter-signature",
        not problems,
        joined(problems) or "the right-hand block shares one x",
    )


def sheet_starts(pages: Sequence[PageData]) -> list[int]:
    """Index of the first page of every sheet, in page order."""
    return [i for i, page in enumerate(pages) if ABSENSI_TITLE in page_text(page)]


def check_absensi(
    report: Report,
    pages: Sequence[PageData],
    spec: Spec,
    data: dict[str, Any],
) -> None:
    """Attendance sheets: the table geometry of the reference, one sheet per
    section in data order, and row numbers that restart at one on each sheet.
    """
    a, tol = spec["absensi"], spec["tolerance"]
    titles = [f"{ABSENSI_TITLE} {b['judul'].upper()}" for b in data["bagian"]]
    starts = sheet_starts(pages)
    found = [find_page(pages, t) for t in titles]
    found_pages = [page_num for page_num in found if page_num is not None]
    ok = (
        len(starts) == len(titles)
        and len(found_pages) == len(found)
        and found_pages == sorted(found_pages)
    )
    report.check(
        "sheet-order",
        ok,
        f"{len(starts)} sheet(s) for {len(titles)} section(s)",
    )

    # Column edges: every sheet draws six vertical rules, so a table cannot
    # drift off the frame it was measured against. A sheet whose third column is
    # a NIM keeps the reference's width; a text column is wider, and the five
    # columns still total the reference's 462.92pt.
    problems: list[str] = []
    sheet_ranges = list(zip(starts, [*starts[1:], len(pages)], strict=True))
    for (start, end), bagian in zip(sheet_ranges, data["bagian"], strict=False):
        want = a["columns_nim"] if bagian["kolom"] == "NIM" else a["columns_teks"]
        for page in pages[start:end]:
            xs = sorted(
                {round(r["x0"], 2) for r in page["rects"] if r["x1"] - r["x0"] < 1.5}
            )
            if len(xs) != len(want) or any(
                not near(x, w, tol) for x, w in zip(xs, want, strict=True)
            ):
                problems.append(f"p{start + 1}: {xs}")
                break
    report.check(
        "sheet-columns",
        not problems,
        joined(problems) or "six columns at their widths on every page",
    )

    # The header rule of a sheet's first page and the line tops inside the
    # table: the header row, then one pitch per row. pdfminer reports a line top
    # rather than a baseline, and reports it the same way for the reference.
    tops: list[float] = []
    headers: list[float] = []
    firsts: list[float] = []
    pitches: list[float] = []
    for start in starts:
        page = pages[start]
        rules = sorted(
            r["y"] for r in page["rules"] if r["x1"] - r["x0"] > 400 and r["y"] > 200
        )
        if rules:
            tops.append(rules[0])
        rows = [line for line in page["lines"] if NUMBER.match(line["text"])]
        head = [line for line in page["lines"] if line["text"].startswith("NO")]
        if head:
            headers.append(head[0]["y"])
        if rows:
            firsts.append(rows[0]["y"])
        for before, after in pairwise(rows):
            pitches.append(after["y"] - before["y"])
    report.check(
        "sheet-top",
        all(near(y, a["table_top"], tol) for y in tops) and bool(tops),
        ", ".join(f"{y:.2f}" for y in tops) or "no table rule found",
    )
    report.check(
        "sheet-header",
        all(near(y, a["header_top"], tol) for y in headers) and bool(headers),
        ", ".join(f"{y:.2f}" for y in headers) or "no header row found",
    )
    report.check(
        "sheet-first-row",
        all(near(y, a["first_row_top"], tol) for y in firsts) and bool(firsts),
        ", ".join(f"{y:.2f}" for y in firsts) or "no numbered row found",
    )

    # A row grows when a value wraps, so only single-line rows are measured.
    single = [p for p in pitches if near(p, a["row_pitch"], tol)]
    report.check(
        "sheet-row-pitch",
        bool(single),
        f"{len(single)} single-line row(s) at {single[0]:.2f}pt"
        if single
        else "no single-line row",
    )

    # One gap, three times: under the letterhead rule, under the title, and
    # above the table. The reference spaces its head by hand, so this is the
    # check that keeps the rhythm even.
    gaps: list[tuple[float, float, float] | None] = []
    for start in starts:
        page = pages[start]
        kop = sorted(
            r["y"] for r in page["rules"] if r["x1"] - r["x0"] > 400 and r["y"] < 200
        )
        title = next(
            (
                i
                for i, line in enumerate(page["lines"])
                if line["text"].startswith(ABSENSI_TITLE)
            ),
            None,
        )
        detail = next(
            (
                i
                for i, line in enumerate(page["lines"])
                if line["text"].startswith("Hari")
            ),
            None,
        )
        if not (kop and title is not None and detail is not None):
            gaps.append(None)
            continue
        # Two title lines, then the two detail rows: the block's own bottom is
        # the last line's top plus one 12pt line box.
        gaps.append(
            (
                round(page["lines"][title]["y"] - (kop[0] + 0.5), 2),
                round(
                    page["lines"][detail]["y"] - (page["lines"][title + 1]["y"] + 12),
                    2,
                ),
                round(a["table_top"] - (page["lines"][detail + 1]["y"] + 12), 2),
            )
        )
    # 0.7pt of slack: pdfminer's line box is a little taller on a bold line
    # than on a regular one, so the same 8.5pt gap reads 8.19 above and 8.81
    # below it.
    valid_gaps = [g for g in gaps if g is not None]
    even = bool(valid_gaps) and all(
        max(g) - min(g) < 0.7 and near(g[0], a["head_gap"], 0.7) for g in valid_gaps
    )
    report.check(
        "sheet-head-gap",
        even,
        f"{gaps[0]}" if gaps and gaps[0] else "no head found",
    )

    # Numbering: each sheet counts 1..n with no gap, so a blank row that was
    # appended after the named ones keeps its number.
    problems = []
    bounds = [*starts, len(pages)]
    for (start, end), bagian in zip(
        pairwise(bounds),
        data["bagian"],
        strict=False,
    ):
        seen = [
            int(match.group(1))
            for page in pages[start:end]
            for line in page["lines"]
            if (match := NUMBER.match(line["text"])) is not None
        ]
        want_n = len(bagian["baris"]) + bagian.get("kosong", 0)
        if seen != list(range(1, want_n + 1)):
            problems.append(f"{bagian['judul']}: {seen[:3]}..{seen[-1:]} of {want_n}")
    report.check(
        "sheet-numbers",
        not problems,
        joined(problems) or "every sheet numbers 1..n",
    )


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description=(
            "Check a rendered proposal, letter set, or attendance set "
            "against expected.json and its YAML."
        ),
    )
    parser.add_argument(
        "pdf",
        type=Path,
        help="Path to the rendered PDF file to verify.",
    )
    parser.add_argument(
        "--data",
        type=Path,
        default=None,
        help=(
            "Path to the event YAML file "
            "(defaults to the active event in events/aktif.yaml)."
        ),
    )
    parser.add_argument(
        "--genericity",
        action="store_true",
        help="Compile and verify 3-division and 6-division proposal variants.",
    )
    return parser


def main(argv: Sequence[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    try:
        spec: Spec = json.loads((HERE / "expected.json").read_text(encoding="utf-8"))
        pages = read_pdf(args.pdf)
        lines = [line for page in pages for line in page["lines"]]
        proposal = any("PROPOSAL KEGIATAN" in line["text"] for line in lines)
        letters = any(line["text"] == "Nomor" for line in lines)
        absensi = any(line["text"].startswith(ABSENSI_TITLE) for line in lines)
        if not proposal and not letters and not absensi:
            print(
                "This PDF is none of the three: no page carries a 'PROPOSAL KEGIATAN'\n"
                "banner, a 'Nomor' head block, or a 'DAFTAR HADIR DATANG' title.",
                file=sys.stderr,
            )
            return 2

        if args.data is not None:
            data_path: Path = args.data
        else:
            slug = str(load_yaml(HERE / POINTER)["event"])
            name = (
                "proposal.yaml"
                if proposal
                else ("absensi.yaml" if absensi else "undangan.yaml")
            )
            data_path = HERE / "events" / slug / name
        data_rel = (
            data_path.relative_to(HERE)
            if data_path.is_absolute() and data_path.is_relative_to(HERE)
            else data_path
        )
        data_yaml = load_yaml(data_path)
        report = Report()

        if absensi:
            check_paper(report, pages, spec)
            check_fonts(report, pages, spec)
            check_absensi(report, pages, spec, data_yaml)
            print(
                f"\n{report.failed} check(s) failed"
                if report.failed
                else "\nall checks passed"
            )
            return 1 if report.failed else 0

        if letters:
            check_letter_count(report, pages, data_yaml["penerima"])
            check_letter_numbers(report, pages, data_yaml)
            check_letter_addressee(report, pages, data_yaml)
            check_letter_pronoun(report, pages, data_yaml)
            check_letter_margins(report, pages, spec)
            check_letter_signature(report, pages, spec)
            print(
                f"\n{report.failed} check(s) failed"
                if report.failed
                else "\nall checks passed"
            )
            return 1 if report.failed else 0

        reference = data_rel.as_posix() == TEMPLATE

        check_paper(report, pages, spec)
        check_pages(report, pages, spec, reference)
        check_order(report, pages, spec)
        check_fonts(report, pages, spec)
        check_margins(report, pages, spec)
        check_overflow(report, pages, spec)
        check_pitch(report, pages, spec)
        check_heading_gap(report, pages, spec)
        check_banner_height(report, pages, spec)
        check_banner_width(report, pages, spec)
        check_banner_data(report, pages, spec, data_yaml)
        check_theme_case(report, pages, spec, data_yaml)
        check_roster_columns(report, pages, spec)
        check_tables(report, pages, spec)
        check_approval_numbers(report, pages, spec)
        check_signature_columns(report, pages, spec)
        check_rab_numbers(report, pages, spec)
        check_tabs(report, pages)
        if args.genericity:
            check_genericity(report, HERE, data_rel)

        print(
            f"\n{report.failed} check(s) failed"
            if report.failed
            else "\nall checks passed"
        )
        return 1 if report.failed else 0
    except FileNotFoundError as exc:
        print(f"error: file not found: {exc.filename or exc}", file=sys.stderr)
        return 2
    except (yaml.YAMLError, json.JSONDecodeError, KeyError) as exc:
        print(f"error: invalid input data: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
