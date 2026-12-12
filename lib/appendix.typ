// Appendix: offline committee roster (daftar panitia offline).

#import "style.typ": *

// Cell metrics from the reference: the baseline sits 11.76pt below the row top,
// a one-line row measures 21.12pt, and a wrapped JABATAN row 32.16pt with the
// two lines 15.84pt apart. Word reaches that by centring every cell in the row,
// so the height is carried by the padding below each cell rather than by the
// insets: NO. and NAMA always ask for a 21.12pt row, JABATAN only for its own
// two lines. The tallest cell then sets the row and the rest centre in it.
#let cell-top = 3.815pt
#let cell-bottom = 9.355pt
#let role-bottom = 4.555pt
// The header row is 0.24pt taller than a body row in the reference.
#let header-bottom = 9.595pt

#let appendix-page(event, roster) = {
  set par(leading: body-leading, spacing: 0pt, justify: false, first-line-indent: 0pt)

  // Word puts the first baseline 12.88pt below the margin and spaces the title
  // lines 15.96pt apart. The name line carries the organisation too and can take
  // a second line of its own; the table below then starts one line later, since
  // it follows the title in the flow.
  context {
    let title-width = 210mm - body-margin.left - body-margin.right
    let title = activity-title(event, title-width)
    v(3.26pt)
    align(center, par(leading: 8.01pt, justify: false)[
      #text(weight: "bold")[DAFTAR PANITIA #text(style: "italic")[OFFLINE]] \
      #text(weight: "bold", title)
    ])
    // The organisation line is now part of the title above. The title is in the
    // flow, so a second line already pushes the table down; this leaves the table
    // the same white under the title that `SURAT PERNYATAAN` leaves its body.
    v(11.32pt)
  }

  set par(leading: 7.89pt)
  table(
    columns: (36pt, 225.12pt, 144pt),
    inset: (x: 5.4pt, top: cell-top, bottom: 0pt),
    align: (left + horizon, left + horizon, center + horizon),
    table.header(
      ..("NO.", "NAMA", "JABATAN").map(heading-text => [#align(center)[*#heading-text*]#pad(bottom: header-bottom)[]]),
    ),
    ..roster.enumerate().map(((i, member)) => (
      // The number sits 15.75pt from the cell edge, so two-digit entries stay
      // flush with one-digit ones.
      [#pad(left: 10.35pt)[#(i + 1).#" "]#pad(bottom: cell-bottom)[]],
      [#member.name#pad(bottom: cell-bottom)[]],
      [#member.role#pad(bottom: role-bottom)[]],
    )).flatten(),
  )
}
