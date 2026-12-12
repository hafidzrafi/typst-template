// Geometry, typography, and shared primitives.

#let gray = rgb("BFBFBF")
#let black = rgb("000000")

// Line pitch = 7.95pt box + leading. 12.75pt gives the 20.70pt pitch of the
// reference body (Word: 1.5 lines). 7.89pt gives the 15.84pt pitch of the
// reference statement page (Word: 1.15 lines).
#let body-leading = 12.75pt
#let letter-leading = 7.89pt
// The outgoing-letter reference runs at 15.87pt pitch: Word 1.15 spacing on
// Times New Roman 12pt, whose line box is 13.80pt. 15.87 - 7.945 leaves
// 7.925pt of leading.
#let letterhead-leading = 7.925pt

// Table cell inset: 108 twips horizontally, half a line vertically so that a
// single-line row measures one line pitch.
#let cell-inset = (x: 5.4pt, y: 6.375pt)

#let cover-margin = (top: 3cm, bottom: 3cm, left: 4cm, right: 2.5cm)
#let endorsement-margin = (top: 2.25cm, bottom: 1.75cm, left: 4cm, right: 2.5cm)
// Right margin measured from the reference ink: body lines end at 538.55pt
// (1133 twips) and the statement page at 524.28pt. The line boxes report
// 541.53/527.28 because Word counts the trailing space of a justified line.
#let body-margin = (top: 3cm, bottom: 3cm, left: 4cm, right: 56.65pt)
#let statement-margin = (top: 3cm, bottom: 3cm, left: 4cm, right: 71pt)
// Outgoing letter: the letterhead is drawn in the top margin. Left and right
// edges are measured from the reference letters, whose body ink runs 80.55pt to
// 541.57pt. The reference PDF is 596pt wide against A4's 595.28, so these are
// its own coordinates; the 0.72pt difference moves nothing past the tolerance.
#let letterhead-margin = (top: 3cm, bottom: 3cm, left: 80.55pt, right: 53.71pt)

// Numbering counters. Kept explicit so that the banner and the sub-heading can
// render the number in separate boxes.
#let section-counter = counter("section")
// True while the previous block was a section banner, so the first sub-heading
// of a section keeps the tighter Word spacing.
#let after-banner = state("after-banner", false)
#let subsection-counter = counter("subsection")

#let format-number(n) = {
  let s = str(int(calc.abs(n)))
  let len = s.len()
  let out = ()
  for (i, ch) in s.clusters().enumerate() {
    if i > 0 and calc.rem(len - i, 3) == 0 { out.push(".") }
    out.push(ch)
  }
  out.join()
}

#let format-currency(n) = "Rp" + format-number(n) + ",00"
#let format-amount(n) = format-number(n) + ",00"
#let format-currency-short(n) = "Rp" + format-number(n)

#let number-to-words(n) = {
  let n = int(n)
  if n < 0 {
    panic("number-to-words expects a non-negative integer, got " + str(n))
  }
  let ones = (
    "Nol", "Satu", "Dua", "Tiga", "Empat", "Lima", "Enam", "Tujuh",
    "Delapan", "Sembilan", "Sepuluh", "Sebelas",
  )
  let remainder(d) = if calc.rem(n, d) > 0 { " " + number-to-words(calc.rem(n, d)) } else { "" }
  if n < 12 { ones.at(n) }
  else if n < 20 { number-to-words(n - 10) + " Belas" }
  else if n < 100 { ones.at(calc.floor(n / 10)) + " Puluh" + remainder(10) }
  else if n < 200 { "Seratus" + remainder(100) }
  else if n < 1000 { ones.at(calc.floor(n / 100)) + " Ratus" + remainder(100) }
  else if n < 2000 { "Seribu" + remainder(1000) }
  else if n < 1000000 { number-to-words(calc.floor(n / 1000)) + " Ribu" + remainder(1000) }
  else if n < 1000000000 { number-to-words(calc.floor(n / 1000000)) + " Juta" + remainder(1000000) }
  else { number-to-words(calc.floor(n / 1000000000)) + " Miliar" + remainder(1000000000) }
}

// Parse `_italic_` runs purely without `eval()` so special Typst characters
// (`#`, `$`, `@`, `*`, `<`) in YAML values render literally and cannot break
// compilation. An unmatched trailing underscore stays literal text.
#let parse-markup(s) = {
  let raw = str(s)
  let parts = raw.split("_")
  let count = parts.len()
  if count < 3 {
    return [#raw]
  }
  let paired = if calc.rem(count, 2) == 0 { count - 2 } else { count }
  let out = []
  for i in range(paired) {
    let part = parts.at(i)
    if part != "" {
      out += if calc.rem(i, 2) == 1 { emph(part) } else { [#part] }
    }
  }
  if paired < count {
    out += [#(parts.at(paired) + "_" + parts.at(paired + 1))]
  }
  out
}

// Raise English ordinal suffixes (e.g. `12th`) without `eval()` using a regex
// show rule: 65% of the size, lifted a third of an em. The zero-height box
// with its baseline pinned prevents the raised glyph from growing the line box,
// so placed lines keep their measured baselines.
#let format-ordinals(body) = {
  show regex("(?i)[0-9](st|nd|rd|th)"): it => {
    let chars = it.text
    [#chars.slice(0, 1)#box(height: 0pt, baseline: 0pt, text(size: 0.65em, baseline: -4pt)[#lower(chars.slice(1))])]
  }
  body
}

// Display caps, used exactly where the reference sets text in caps: the cover
// title and theme, the shaded banners, and the committee list heading. Everywhere
// else the activity name and the theme follow the YAML as written.
#let display-caps(s) = format-ordinals(parse-markup(upper(str(s))))

// The theme as the reference prints it outside those caps: the YAML's own casing
// and slant, with the ordinal suffix raised.
#let format-theme(s) = format-ordinals(parse-markup(s))

// The activity name as every page prints it. The data carries the bare name; the
// organisation it belongs to is appended here, so a mention cannot leave it out.
#let activity-name(event) = [#parse-markup(event.nama) #parse-markup(event.organisasi)]

// Banner form. The name and the organisation share one title block, so when the
// two do not fit on a line the organisation takes the next one whole: a wrapped
// banner reads name / organisation rather than ending on a stranded word.
// `width` is the strip's inner width.
#let activity-title(event, width) = context {
  let full = display-caps(str(event.nama) + " " + str(event.organisasi))
  if measure(text(weight: "bold", full)).width <= width { full }
  else { display-caps(event.nama) + linebreak() + display-caps(event.organisasi) }
}

// Lines a banner title takes in a strip `width` wide. A 12pt line box with
// leading 0 measures 7.95pt, so the count is the measured height over that.
// Call it inside a `context`: it measures, so it needs the styles at hand.
#let strip-line-count(content, width) = {
  let single = measure(block(width: width, par(leading: 0pt, justify: false, text(weight: "bold")[X]))).height
  calc.max(1, calc.round(measure(block(width: width, par(leading: 0pt, justify: false, text(weight: "bold", content)))).height / single))
}

// Shaded strip. `height` is the shading height for one line, `top-pad` the space
// between the shading edge and the baseline box: with leading 0 a 12pt line box
// puts its baseline 7.945pt below its top, so the text baseline lands at
// frame top + dy + top-pad + 7.945. A title too long for one line adds one
// `height` per extra line, and the inner leading is set to that same height so
// the text fills the shading instead of hugging its top edge.
#let shaded-strip(content, width: 100%, height: 16.08pt, top-pad: 3.30pt) = context {
  let lines = strip-line-count(content, width)
  rect(
    width: width,
    height: height * lines,
    fill: gray,
    inset: (x: 0pt, top: top-pad, bottom: height - top-pad - 7.95pt),
    align(center + top, par(leading: height - 7.95pt, justify: false, text(weight: "bold", content))),
  )
}

// Word compresses interword spaces (down to 75%) when a line overflows by a
// few points instead of wrapping. Typst has no such pass, so paragraphs that
// need it set the space width explicitly.
// A real space glyph followed by a negative advance keeps the text extractable
// while narrowing the gap to `space-width`.
#let tighten-spaces(body, space-width: 2.5pt) = {
  show " ": [#h(-(3pt - space-width))#" "]
  body
}

#let proposal-rules = it => {
  set page(paper: "a4", margin: cover-margin)
  // Word leaves kerning off for body text; matching that keeps the same
  // line breaks, since kerning narrows a line by up to 2.1pt.
  set text(font: "Times New Roman", size: 12pt, lang: "id", kerning: false)
  // Word breaks lines greedily; Typst's default optimal breaker squeezes a
  // line by shrinking interword glue, which changes where paragraphs wrap.
  set par(
    leading: body-leading,
    spacing: body-leading,
    justify: true,
    first-line-indent: 0pt,
    linebreaks: "simple",
  )
  set enum(spacing: body-leading, indent: 0pt, body-indent: 21.3pt)
  set list(spacing: body-leading, indent: 0pt, body-indent: 21.3pt)
  set table(stroke: 0.5pt, inset: cell-inset)
  set figure(gap: 0pt)

  show heading: set par(leading: 0pt, first-line-indent: 0pt, justify: false, spacing: 0pt)
  show heading: set text(weight: "bold", size: 12pt)

  // Section banner: one shaded band exactly as wide as the text frame. The
  // reference draws a 20.88pt fill inside 0.56pt rules, a 22pt band; the band
  // is kept on the same axis so the baseline does not move.
  show heading.where(level: 1): it => {
    section-counter.step()
    subsection-counter.update(0)
    after-banner.update(true)
    block(above: 19.55pt, below: 13.86pt, context rect(
      width: 100%,
      height: 22pt,
      fill: gray,
      inset: (x: 0pt, top: 3.15pt),
      par(leading: 0pt)[#box(width: 36pt)[#numbering("I.", section-counter.get().first())#" "]#upper(it.body)],
    ))
  }

  // Sub-heading: number at the margin, title after one space. The reference
  // writes "1.1. Latar Belakang" but "9.1 SUMBER DANA", dropping the dot
  // before an all-caps title; those titles carry their own indent, typed in
  // proposal.typ.
  show heading.where(level: 2): it => {
    subsection-counter.step()
    let tight = after-banner.get()
    after-banner.update(false)
    // A hand-typed indent inside the title makes the body a sequence, so the
    // test reads the last element, which is the title text either way.
    let label = if it.body.func() == text { it.body } else { it.body.children.last() }
    let dot = if label.text == upper(label.text) { "" } else { "." }
    block(
      above: if tight { 4.4pt } else { 22.75pt },
      below: 12.74pt,
      context par(leading: 0pt)[
        #numbering("1.1", section-counter.get().first(), subsection-counter.get().first())#dot #it.body
      ],
    )
  }

  it
}

// Outgoing letter: no headings, no lists, uniform paragraph gaps.
#let letter-rules = it => {
  set page(paper: "a4", margin: letterhead-margin)
  set text(font: "Times New Roman", size: 12pt, lang: "id", kerning: false)
  set par(
    leading: letterhead-leading,
    spacing: 0pt,
    justify: true,
    first-line-indent: 0pt,
    linebreaks: "simple",
  )
  it
}

// Body paragraph: block indent 21.3pt plus a 21.25pt first-line indent, which
// is what the reference uses for every section body.
#let body-paragraph(body) = pad(left: 21.3pt)[#h(21.25pt)#body]

// Paragraph with a first-line indent and no block indent, used by the closing
// section of the reference.
#let indented-paragraph(body) = block(width: 100%)[#h(21.25pt)#body]

// Numbered list used inside a section body: number at 18pt, text at 36pt. The
// marker carries a real space so the number stays separated in extracted text;
// body-indent is reduced by its 3pt advance.
#let body-enum(..items) = enum(
  indent: 18pt,
  body-indent: 5.5pt,
  numbering: (..n) => numbering("1.", ..n) + " ",
  spacing: body-leading,
  ..items,
)
