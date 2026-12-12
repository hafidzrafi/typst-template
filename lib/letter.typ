// Letterhead and letter scaffolding for WRI outgoing letters.
//
// Geometry is taken from the Hacktoberfest 2026 letters, six letters exported
// from Google Docs. Vertical numbers are baselines in page coordinates, so the
// letterhead and the head block never depend on how much body text follows
// them.

#import "style.typ": *

// The reference centres its letterhead on 308.44pt, 2.62pt left of the text
// frame's own centre (311.06pt). Five of its seven lines land there; the first
// two are 2pt apart from each other, so one axis cannot fit both. The rule is
// narrower than the frame: 81.30 to 537.30.
#let letterhead-width = 461.02pt
#let rule-width = 456.0pt
#let rule-offset = 0.75pt
// The reference draws its rule as a 608x3 raster stretched over a 3pt box, but
// its mask lays down only about 1pt of ink; the vector rule on the WRI letters
// this one was copied from is the same weight (1.75pt of bbox, 0.96pt of ink).
// The rule is set as a 1pt rect whose centre sits on the reference's ink centre
// at 156.07pt.
#let rule-thickness = 1pt
#let rule-top = 155.57pt
#let letterhead-offset = -2.62pt
#let line-pitch = 15.87pt

// Typst puts a line box 0.662em above its baseline for Times New Roman, so
// placing text by baseline needs the box top instead.
#let baseline-top(y, size: 12pt) = y * 1pt - 0.662 * size

// Distance from the top of the text frame to the first baseline at
// letterhead-leading; measured, not derived.
#let first-baseline-drop = 7.945pt

// Height of one 12pt Times New Roman line box, measured. A block grows by
// `line-pitch` for every line after the first, so a block's line count is exact
// from its measured height rather than estimated from its text.
#let line-box-height = 7.945pt
#let block-line-count(body) = calc.max(
  1,
  calc.round((measure(body).height - line-box-height) / line-pitch, digits: 0) + 1,
)

// One centred line of the letterhead, positioned by its baseline. Offsets are
// relative to `origin`, the page coordinate of the container's own top left:
// the text frame in a letter, the page itself in a background that repeats the
// letterhead on every sheet.
#let letterhead-line(
  y,
  size: 12pt,
  bold: false,
  origin: (x: letterhead-margin.left, y: letterhead-margin.top),
  shift-y: 0pt,
  body,
) = place(
  top + left,
  dx: letterhead-offset + letterhead-margin.left - origin.x,
  dy: baseline-top(y, size: size) - origin.y - shift-y,
  block(
    width: letterhead-width,
    align(center, text(size: size, weight: if bold { "bold" } else { "regular" }, body)),
  ),
)

// Institutional letterhead. Fixed text: it identifies the organisation, not the
// event, so it is not driven by the data file.
#let letterhead(origin: (x: letterhead-margin.left, y: letterhead-margin.top), shift-y: 0pt) = {
  // Widths are the ink extents of the reference letterhead; both assets are
  // cropped to their own ink, so height follows the artwork's aspect ratio.
  // The offsets subtract each asset's own ink origin, so the ink, not the image
  // box, lands on the reference's coordinates.
  place(
    top + left,
    dx: 58.86pt - origin.x,
    dy: 67.03pt - origin.y - shift-y,
    image("../assets/logo-polinema.png", width: 80.14pt),
  )
  place(
    top + left,
    dx: 483.55pt - origin.x,
    dy: 73.73pt - origin.y - shift-y,
    image("../assets/logo-wri.png", width: 61.0pt),
  )
  letterhead-line(54.64, size: 16pt, origin: origin, shift-y: shift-y)[KEMENTERIAN PENDIDIKAN TINGGI, SAINS,]
  letterhead-line(73.03, size: 16pt, origin: origin, shift-y: shift-y)[DAN TEKNOLOGI]
  letterhead-line(89.57, size: 14pt, bold: true, origin: origin, shift-y: shift-y)[POLITEKNIK NEGERI MALANG]
  letterhead-line(105.66, size: 14pt, bold: true, origin: origin, shift-y: shift-y)[WORKSHOP DAN RISET INFORMATIKA]
  letterhead-line(119.90, origin: origin, shift-y: shift-y)[Jalan Soekarno Hatta Nomor 9 Jatimulyo, Lowokwaru, Malang 65141]
  letterhead-line(133.69, origin: origin, shift-y: shift-y)[Telepon (0341) 404424, 404425, Faksimile (0341) 404420]
  letterhead-line(147.49, origin: origin, shift-y: shift-y)[Laman www.polinema.ac.id]
  place(
    top + left,
    dx: rule-offset + letterhead-margin.left - origin.x,
    dy: rule-top - origin.y - shift-y,
    rect(width: rule-width, height: rule-thickness, fill: black),
  )
}

// The second addressee line sits 27pt in, which is where the reference puts
// "di tempat": nine spaces typed in the source document, at 3pt each.
#let address-indent = 27pt
// Gap from the last addressee line to "Dengan hormat": one 15.87pt line plus
// the 13.80pt empty paragraph the reference keeps between them.
#let salutation-gap = 29.67pt
// Gap from "Dengan hormat" to the first body line.
#let body-gap = 24.58pt

// Nomor/Lampiran/Hal, the date, the addressee, and the salutation. Placed by
// baseline so that the body always starts at the same height.
//
// An addressee line longer than the frame wraps. Each entry advances the
// cursor by the height it actually occupies, so a wrapped organisation name
// pushes "di tempat" down instead of landing on the same baseline as its
// second line. The wrap carries the 27pt continuation indent, which is where
// the reference puts the line under the addressee.
#let letter-header(number: "", attachment: "-", subject: "", date: "", addressee: ()) = context {
  let top-margin = letterhead-margin.top
  place(
    top + left,
    dy: 168.19pt - top-margin - first-baseline-drop,
    block(
      width: letterhead-width,
      grid(
        columns: (60.75pt, 1fr),
        row-gutter: letterhead-leading,
        [Nomor], [: #number],
        [Lampiran], [: #attachment],
        [Hal], [: #subject],
      ),
    ),
  )
  // The reference ends the date at 537.62pt, 3.95pt inside the frame: its source
  // line carries a trailing space and Word counts it in the right alignment.
  place(
    top + left,
    dy: 168.19pt - top-margin - first-baseline-drop,
    block(width: letterhead-width - 3.95pt, align(right)[#date]),
  )
  let y = 231.67pt
  for (i, line) in addressee.enumerate() {
    let offset = if i == 0 { 0pt } else { address-indent }
    let entry = block(
      width: letterhead-width - offset,
      par(
        leading: letterhead-leading,
        justify: false,
        hanging-indent: if i == 0 { address-indent } else { 0pt },
        line,
      ),
    )
    place(top + left, dx: offset, dy: y - top-margin - first-baseline-drop, entry)
    y += block-line-count(entry) * line-pitch
  }
  let salutation-y = y - line-pitch + salutation-gap
  place(
    top + left,
    dy: salutation-y - top-margin - first-baseline-drop,
    block(width: letterhead-width)[Dengan hormat,],
  )
  v(salutation-y + body-gap - top-margin - first-baseline-drop)
}

// Event detail block: label, colon, value. It reads the event's own `jadwal`,
// so a letter cannot disagree with the proposal it accompanies.
//
// Columns are the reference's tab stops: the label at the frame edge, the colon
// at 76.5pt, the value at 82.5pt. The value column stops at 481.05pt, which is
// where the reference's venue cell ends, so a long venue breaks after the same
// word. Wrapped lines hang 80.55pt in, at 163.05pt, as in the reference.
// Rows are single-spaced at 13.79pt pitch.
#let event-details(schedule) = {
  set par(leading: 5.845pt, justify: false, hanging-indent: 80.55pt)
  block(
    width: 400.5pt,
    grid(
      columns: (76.5pt, 6pt, 1fr),
      row-gutter: 5.845pt,
      [Hari, Tanggal], [:], [#schedule.hari, #schedule.tanggal #schedule.bulan #schedule.tahun],
      [Waktu], [:], [#schedule.waktu],
      [Tempat], [:], [#schedule.tempat],
    ),
  )
}

// Opening sentence. `delegation` switches the letter from a personal invitation
// to an invitation for a given number of delegates, which is how WRI addresses
// an external community. The count is written out in the data ("dua (2)") so
// the letter keeps its spelling rather than a number.
#let invitation-opening(label, pronoun, delegation: none) = if delegation == none {
  [Sehubungan dengan akan diselenggarakannya kegiatan “#label”, maka dengan ini kami mengharap kehadiran #pronoun pada:]
} else {
  [Sehubungan dengan akan diselenggarakannya kegiatan “#label”, dengan ini kami mengundang #delegation orang delegasi dari masing-masing organisasi untuk hadir pada kegiatan tersebut, yang akan dilaksanakan pada:]
}

// Closing sentence. The pronoun has to agree with the addressee, so it is the
// same `sapaan` the opening used: Ibu, Bapak, Saudara, or Saudari. A delegation
// letter passes Saudara, because it addresses the organisation rather than a
// person.
#let invitation-closing(pronoun) = [Demikian surat undangan ini kami buat. Mengingat pentingnya acara tersebut, besar harapan kami agar #pronoun berkenan hadir. Atas perhatiannya kami mengucapkan terima kasih.]

// Two-column signature. Both columns are left-aligned, the left at the frame
// edge and the right at 292.5pt, which is the x the reference gives every line
// of the right-hand block, "Hormat kami," included: it shares the column with
// the title and the name below it. The names follow the titles after 55.19pt of
// clear space.
#let letter-signatures(left-signer, right-signer) = {
  grid(
    columns: (292.5pt, 1fr),
    row-gutter: letterhead-leading,
    [], [Hormat kami,],
    [#left-signer.judul], [#right-signer.judul],
  )
  // 55.19pt between baselines, less the 7.945pt line box the grid already
  // leaves below its last row.
  v(47.245pt)
  grid(
    columns: (292.5pt, 1fr),
    row-gutter: 0pt,
    {
      set par(leading: 5.855pt)
      [#left-signer.nama \ #left-signer.id]
    },
    {
      set par(leading: 5.855pt)
      [#right-signer.nama \ #right-signer.id]
    },
  )
}
