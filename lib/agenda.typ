// Section VIII: event schedule (susunan acara).

#import "style.typ": *

// When the merged Hari cell wraps, Word grows the centre row and the one below
// it by half the extra height each; the reference shows 5.76pt and 5.52pt.
#let agenda-table(event) = {
  set par(leading: body-leading, spacing: 0pt, justify: false, first-line-indent: 0pt)
  let sessions = event.susunan_acara.sesi
  let day-label = event.susunan_acara.hari
  let day-cell-width = 102.72pt - 2 * 5.4pt
  let mid = calc.quo(sessions.len(), 2)

  // The Waktu column sits 3.36pt lower than the Acara column in the reference.
  let time-cell(body, y: 12.585pt, lift: 0pt) = table.cell(inset: (x: 5.4pt, top: y + 3.36pt + lift, bottom: y - 3.36pt))[
    #align(center + horizon)[#body]
  ]
  let session-cell(body, y: 12.585pt, lift: 0pt) = table.cell(inset: (x: 5.4pt, top: y + lift, bottom: y))[
    #align(center + horizon)[#body]
  ]

  context {
    let extra = (calc.ceil(measure(day-label).width / day-cell-width) - 1) * 11.04pt

    let build-table(y) = {
      table(
        columns: (102.72pt, 93.12pt, 229.2pt),
        inset: (x: 5.4pt, y: y),
        align: (center + horizon, center + horizon, center + horizon),
        // The header row is 1.68pt shorter than a body row in the reference.
        table.header(
          table.cell(inset: (x: 5.4pt, top: 8.845pt, bottom: 14.645pt))[#align(center + horizon)[*Hari, tanggal*]],
          table.cell(inset: (x: 5.4pt, top: 8.845pt, bottom: 14.645pt))[#align(center + horizon)[*Waktu*]],
          table.cell(inset: (x: 5.4pt, top: 8.845pt, bottom: 14.645pt))[#align(center + horizon)[*Acara*]],
        ),
        // The merged cell keeps Word's single line spacing (15.84pt), not the
        // 20.70pt of the body.
        // Word draws the merged cell 5.9pt below the row centre.
        table.cell(rowspan: sessions.len())[
          #set par(leading: 7.89pt)
          #pad(top: 11.8pt)[#parse-markup(day-label)]
        ],
        ..sessions.enumerate().map(((i, session)) => {
          let lift = if i == mid or i == mid + 1 { extra / 2 } else { 0pt }
          (
            time-cell([#parse-markup(session.waktu)], y: y, lift: lift),
            session-cell([#parse-markup(session.acara)], y: y, lift: lift),
          )
        }).flatten(),
      )
    }
    // The table cannot break: the Hari cell is one merged cell across every row, so
    // a split leaves it blank on the next page and the overflow rows are clipped
    // away. A rundown longer than the reference's eleven rows therefore gives back
    // row padding until the rows fit; one that already fits keeps the reference
    // padding untouched. `layout`'s own height over-reports the room left here, so
    // the room comes from the position on the page, and the padding steps down
    // until the measured table clears it.
    let remaining = page.height - body-margin.bottom - here().position().y - 2pt
    let y = 12.585pt
    while y > 2pt and measure(build-table(y)).height > remaining { y -= 0.25pt }
    build-table(y)
  }
}
