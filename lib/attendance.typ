// Attendance sheets: a ruled table under the letterhead, one sheet per group.
//
// Geometry is measured from the OPREC attendance sheets, three documents
// exported from Word. The table's top rule sits at 273.65pt and a continuation
// page starts its header row at 159.38pt, so the page margin carries that top
// and the letterhead repeats from the page background.

#import "style.typ": *
#import "letter.typ": *

// Column edges of the reference: 77.78, 110.90, 281.93, 364.75, 456.58,
// 540.70. A NIM is eleven digits and needs 82.82pt of the third column, which
// is the reference's own width. A job title, a miniclass, or an institution is
// text, and 82.82pt would break it over four lines, so those sheets take 28pt
// from the name column and leave the five columns the same total width.
#let nim-columns = (33.12pt, 171.03pt, 82.82pt, 91.83pt, 84.12pt)
#let text-columns = (33.12pt, 135.68pt, 118pt, 91.88pt, 84.24pt)

#let header-height = 24.24pt
#let row-height = 28.14pt
// A 12pt Times line box starts 7.945pt above its baseline, so these insets put
// the text 3.70pt below the cell's top rule, as the reference does. The header
// of the two signature columns is set at 10pt, whose box is shorter, so it
// starts 3.26pt below the same rule.
#let cell-top = 3.70pt
#let cell-bottom = 16.495pt
#let small-header-top = 3.26pt
#let header-bottom = 12.595pt

// The attendance reference sets its letterhead 20.42pt above the letter
// reference, which is the position copied here.
#let letterhead-lift = 20.42pt

// The number is set 14.16pt inside its column; every other cell uses Word's
// 5.4pt cell margin. The reference sets the name 1.42pt from the rule, which
// leaves a wrapped name touching it, so that one inset is not copied.
#let number-inset = 14.16pt
#let cell-left-inset = 5.4pt

// The head is one rhythm. The reference spaces it by hand: 29pt under the
// letterhead rule, 8.7 under the title and 8.4 above the table, which reads as
// a gap and then two tight lines. One gap is used three times here, so the rule,
// the title, the detail block, and the table sit evenly apart.
#let letterhead-bottom = 136.15pt
// Top margin of a sheet page, the frame the placed head is measured from.
#let page-top-margin = 159.38pt
#let head-gap = 8.5pt
#let title-pitch = 17.64pt
#let details-pitch = 15.87pt
#let text-line-height = 12pt
// A placed block's first line box starts 1.155pt above the block's own top.
#let box-shift = 1.155pt
#let title-top = letterhead-bottom + head-gap
#let details-top = title-top + title-pitch + text-line-height + head-gap
#let title-y = title-top - page-top-margin + box-shift
#let details-y = details-top - page-top-margin + box-shift
// Frame-relative, because the table flows after the placed head.
#let table-top = details-top + details-pitch + text-line-height + head-gap - page-top-margin
#let title-leading = 9.695pt

// Each row carries `nama` and one value whose key matches the third column
// (e.g. `nim`, `jabatan`, `bidang`, `instansi`). Fail clearly if missing.
#let third-column-value(row, column-label) = {
  let key = lower(str(column-label))
  if key in row {
    return row.at(key)
  }
  let extra = row.pairs().filter(p => p.first() != "nama")
  if extra.len() != 1 {
    panic(
      "attendance row '" + str(row.at("nama", default: "<unknown>"))
      + "' must provide key '" + key + "' (or exactly one non-`nama` field)"
    )
  }
  extra.at(0).at(1)
}

#let attendance-table(section) = {
  // Blank rows continue the numbering: a late arrival writes their name against
  // the number already printed on the sheet.
  let rows = section.baris
  let total-rows = rows.len() + section.at("kosong", default: 0)
  // The reference sets the two-line signature header at 11.52pt pitch, which
  // is 4.90pt of leading on a 10pt line.
  let header-cell(content, small: false) = table.cell(
    inset: (top: if small { small-header-top } else { cell-top }, bottom: header-bottom),
    align: center + top,
    if small {
      par(leading: 4.90pt, justify: false, text(size: 10pt, weight: "bold", content))
    } else {
      text(size: 12pt, weight: "bold", content)
    },
  )
  let value-cell(content) = table.cell(
    inset: (left: cell-left-inset, top: cell-top, bottom: cell-bottom),
    content,
  )
  let empty-cell = table.cell(inset: (top: cell-top, bottom: cell-bottom), [])
  table(
    columns: if section.kolom == "NIM" { nim-columns } else { text-columns },
    rows: (header-height,) + (auto,) * rows.len()
      + (row-height,) * section.at("kosong", default: 0),
    stroke: 0.5pt,
    inset: 0pt,
    align: left + top,
    table.header(
      header-cell[NO],
      header-cell[NAMA],
      header-cell(parse-markup(section.kolom)),
      header-cell([TTD \ DATANG], small: true),
      header-cell([TTD \ PULANG], small: true),
    ),
    ..for i in range(total-rows) {
      let row = if i < rows.len() { rows.at(i) }
      (
        table.cell(inset: (left: number-inset, top: cell-top, bottom: cell-bottom), str(i + 1) + "."),
        if row == none { empty-cell } else { value-cell(parse-markup(row.nama)) },
        if row == none { empty-cell } else { value-cell(parse-markup(third-column-value(row, section.kolom))) },
        empty-cell,
        empty-cell,
      )
    },
  )
}

// One sheet. `event` supplies the event name, the organisation, and the
// schedule, so a sheet cannot disagree with the proposal it belongs to.
#let attendance-sheet(section, event) = {
  place(top + left, dy: title-y, block(width: 100%, align(center, par(
    leading: title-leading,
    justify: false,
    [
      #text(weight: "bold")[DAFTAR HADIR DATANG #upper(section.judul) ]
      #text(weight: "bold", style: "italic", display-caps(event.nama)) \
      #text(weight: "bold", display-caps(str(event.organisasi) + " " + str(event.periode)))
    ],
  ))))
  let schedule = event.jadwal
  place(top + left, dx: 12.48pt, dy: details-y, block(
    grid(
      columns: (71.64pt, 7pt, 1fr),
      row-gutter: letterhead-leading,
      [*Hari / Tgl*], [*:*], [#schedule.hari, #schedule.tanggal #schedule.bulan #schedule.tahun],
      [*Tempat*], [*:*], [#schedule.tempat],
    ),
  ))
  v(table-top)
  attendance-table(section)
}

// Page setup for the sheets: the letterhead in the background so it repeats,
// and a top margin that puts the table header where the reference puts it on a
// continuation page.
#let attendance-rules = it => {
  set page(
    paper: "a4",
    margin: (top: page-top-margin, bottom: 62pt, left: 77.78pt, right: 54.58pt),
    background: letterhead(origin: (x: 0pt, y: 0pt), shift-y: letterhead-lift),
  )
  set text(font: "Times New Roman", size: 12pt, lang: "id", kerning: false)
  set par(
    leading: letterhead-leading,
    spacing: 0pt,
    justify: false,
    first-line-indent: 0pt,
    linebreaks: "simple",
  )
  it
}
