// Section IX: budget allocation (alokasi dana).

#import "style.typ": *

// Column widths of the reference tables: 35.28pt, the rest, 99.6pt.
#let budget-columns = (35.28pt, 276.24pt, 99.6pt)
// Cell inset tuned so a single-line row measures 21.12pt, the reference row
// pitch, and the TOTAL row 27.36pt.
// Cell padding is asymmetric: the reference sits the text 11.76pt below the
// row top, higher than a centred 21.12pt row would place it.
#let budget-cell-inset = (x: 5.4pt, top: 3.815pt, bottom: 9.355pt)
#let total-cell-inset = (x: 5.4pt, top: 9.45pt, bottom: 9.9pt)
// Header row measures 23.04pt in the reference, one line plus a taller inset.
#let header-cell-inset = (x: 5.4pt, top: 7.455pt, bottom: 7.455pt)

#let item-amount(item) = {
  if "sub" in item { item.sub.map(item-amount).sum(default: 0) }
  else if "jumlah" in item { item.jumlah }
  else { item.qty * item.harga }
}

// A section the secretary has not filled in yet arrives as null, not as an
// empty list, and a null has no `.map`. Both mean "nothing budgeted", so the
// draft still builds.
#let as-list(value) = if value == none { () } else { value }
#let expenditures(event) = as-list(event.anggaran.at("pengeluaran", default: none))
#let division-items(division) = as-list(division.at("butir", default: none))

#let item-label(item) = {
  if "qty" in item {
    [#parse-markup(item.uraian) (#item.qty #item.satuan x \@#format-currency-short(item.harga))]
  } else {
    parse-markup(item.uraian)
  }
}

#let division-total(division) = division-items(division).map(item-amount).sum(default: 0)
#let total-expenditure(event) = expenditures(event).map(division-total).sum(default: 0)

// Header cells are centred; the body sets the number flush left at the inset the
// reference uses, the description flush left, and the amount flush right.
#let budget-table(rows, total) = {
  // Cell text is ragged right: Word does not justify table paragraphs.
  set par(justify: false)
  table(
    columns: budget-columns,
    inset: budget-cell-inset,
    // The number sits on the row's first line, not halfway down a wrapped row.
    align: (left + top, left + horizon, right + horizon),
    table.header(
      table.cell(inset: header-cell-inset)[#align(center + horizon)[*No.*]],
      table.cell(inset: header-cell-inset)[#align(center + horizon)[*Uraian*]],
      table.cell(inset: header-cell-inset)[#align(center + horizon)[*Jumlah (Rp)*]],
    ),
    ..rows,
    [],
    table.cell(inset: total-cell-inset)[#align(center + horizon)[*TOTAL*]],
    table.cell(inset: total-cell-inset)[*#format-amount(total)*],
  )
}

// A source either stands on its own or heads a `rincian` list. The two forms mix
// in one document: a bare entry is a row in its own right, one with `rincian` is a
// heading over its rows.
#let source-amount(source) = {
  if "rincian" in source { source.rincian.map(detail => detail.jumlah).sum(default: 0) }
  else { source.jumlah }
}

// The one figure both the table and the endorsement sheet's Biaya line rest on.
#let total-funding(sources) = sources.map(source-amount).sum(default: 0)

#let funding-table(sources) = budget-table(
  sources.enumerate().map(((i, source)) => {
    let index-cell = pad(left: 6.4pt)[#(i + 1).]
    if "rincian" not in source {
      (index-cell, [#parse-markup(source.uraian)], format-amount(source.jumlah))
    } else {
      (index-cell, [#parse-markup(source.uraian)], []) + source.rincian.map(detail => (
        [],
        pad(left: 12.1pt)[#box(width: 18pt)[-]#parse-markup(detail.uraian)],
        format-amount(detail.jumlah),
      )).flatten()
    }
  }).flatten(),
  total-funding(sources),
)

#let division-budget-table(items) = budget-table(
  {
    let rows = ()
    for (i, item) in items.enumerate() {
      if "sub" in item {
        rows.push((pad(left: 6.4pt)[#(i + 1).], [#parse-markup(item.uraian)], []))
        for sub-item in item.sub {
          rows.push((
            [],
            pad(left: 12.1pt)[#box(width: 18pt)[-]#item-label(sub-item)],
            format-amount(item-amount(sub-item)),
          ))
        }
      } else {
        rows.push((pad(left: 6.4pt)[#(i + 1).], item-label(item), format-amount(item-amount(item))))
      }
    }
    rows.flatten()
  },
  items.map(item-amount).sum(default: 0),
)

#let total-budget-table(event) = budget-table(
  expenditures(event).enumerate().map(((i, division)) => (
    pad(left: 6.4pt)[#(i + 1).],
    [#parse-markup(division.sie)],
    format-amount(division-total(division)),
  )).flatten(),
  total-expenditure(event),
)
