// Section VII: committee structure (susunan kepanitiaan).
//
// Four columns hold the label, the colon, the value, and the NIM, so every
// colon sits on one x and every name starts on one x, whatever the label's
// width. Continuation lines leave the colon cell empty instead of padding the
// value, which is what put them 6.34pt left of the names above them.

#import "style.typ": *

#let committee-columns = (92.15pt, 6.34pt, 1fr, 101.35pt)

#let committee-grid(..cells) = grid(
  columns: committee-columns,
  row-gutter: body-leading,
  align: (left + top, left + top, left + top, left + top),
  ..cells,
)

#let committee-section(event, committee) = {
  set par(leading: body-leading, spacing: 0pt, justify: false, first-line-indent: 0pt)

  committee-grid(
    [Pelindung], [:], [#event.kepanitiaan.pelindung], [],
    [Penasehat], [:], [#for (i, advisor) in event.kepanitiaan.penasehat.enumerate() {
        if i > 0 { linebreak() }
        advisor
      }], [],
    [Penanggung jawab], [:], [#event.kepanitiaan.penanggung_jawab.jabatan], [],
    [], [], [#event.kepanitiaan.penanggung_jawab.nama], [NIM. #event.kepanitiaan.penanggung_jawab.nim],
    [Ketua Pelaksana], [:], [#event.ketua_pelaksana.nama], [NIM. #event.ketua_pelaksana.nim],
    [Sekretaris], [:], [#event.kepanitiaan.sekretaris.nama], [NIM. #event.kepanitiaan.sekretaris.nim],
    [Bendahara], [:], [#event.kepanitiaan.bendahara.nama], [NIM. #event.kepanitiaan.bendahara.nim],
  )

  // Each division stays on one page: the roster is long enough that a split
  // between the title and its members would read as a mistake.
  for (i, division) in committee.divisions.enumerate() {
    v(24.9pt)
    block(breakable: false, committee-grid(
      grid.cell(colspan: 4)[#box(width: 21.3pt)[#(i + 1).#" "]#division.nama],
      pad(left: 21.3pt)[Koordinator], [:], [#division.koordinator.nama], [NIM. #division.koordinator.nim],
      ..division.anggota.enumerate().map(((j, member)) => (
        pad(left: 21.3pt)[#if j == 0 [Anggota]],
        if j == 0 { [:] } else { [] },
        [#member.nama],
        [NIM. #member.nim],
      )).flatten(),
    ))
  }
}
