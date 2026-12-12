// Page 1: cover. Fixed composition, so every element is placed absolutely
// from the top of the text frame. Offsets are measured from the frame top
// (85.04pt = 3cm) and reproduced from the reference PDF.

#import "style.typ": display-caps, activity-title, cover-margin, shaded-strip, strip-line-count

// Strip width in points: the text frame plus the 1.55pt Word shades past it on
// each side. Concrete, because the line count has to be measured against the
// same width the strip is drawn at.
#let strip-width = 210mm - cover-margin.left - cover-margin.right + 3.1pt

#let cover-page(event) = context {
  set page(margin: cover-margin)
  set par(justify: false, leading: 5.95pt)
  let at(dy, body) = place(top + left, dy: dy, block(width: 100%, align(center, body)))
  // Word shades a paragraph 1.55pt past the text frame on each side.
  let full(dy, body) = place(top + left, dx: -1.55pt, dy: dy, block(width: strip-width, body))

  // The title strip holds the name and the organisation together and takes one
  // strip height per line. Everything below is placed absolutely at the
  // reference's y, so a title that wraps only moves that block down by the extra
  // lines; the reference's separate organisation strip is gone, which leaves its
  // height as whitespace under the title rather than moving anything.
  let title = activity-title(event, strip-width)
  let title-lines = strip-line-count(title, strip-width)
  let shift = 15.84pt * (title-lines - 1)

  // Baseline targets: 96.24 and 112.08.
  full(0pt, shaded-strip(height: 15.84pt, width: strip-width)[PROPOSAL KEGIATAN])
  full(15.76pt, shaded-strip(width: strip-width, title))

  // Baseline 226.80. The cover is the one place that sets the theme in caps; the
  // slant still comes from the data, and the ordinal suffix stays a raised
  // lowercase "th" instead of turning into "TH".
  at(133.82pt + shift, text(weight: "bold")[“#display-caps(event.tema)”])

  // Image box: 139.6 x 131.97, top at 318.94, centred on the page. Word squashed
  // the raster 3.6% vertically; the box is reproduced as drawn.
  place(
    top + center,
    dy: 233.90pt + shift,
    image("../assets/logo-polinema.png", width: 139.6pt, height: 131.97pt, fit: "stretch"),
  )

  // Baselines: 530.88, 544.80, 558.48. The foot of the cover is anchored to the
  // page, so a wrapped title grows into the space above it instead of pushing it
  // past the bottom margin.
  at(437.90pt + shift, text(weight: "bold")[Oleh :])
  at(451.82pt + shift, text(weight: "bold")[#event.ketua_pelaksana.nama])
  at(465.50pt + shift, text(weight: "bold")[NIM. #event.ketua_pelaksana.nim])

  // Baselines: 703.44, 717.36, 731.04.
  full(607.36pt, shaded-strip(height: 13.92pt, top-pad: 3.10pt, width: strip-width, display-caps(event.organisasi)))
  full(621.28pt, shaded-strip(height: 13.68pt, top-pad: 3.10pt, width: strip-width, display-caps(event.institusi)))
  full(634.96pt, shaded-strip(height: 13.92pt, top-pad: 3.10pt, width: strip-width)[#str(event.jadwal.tahun)])
}
