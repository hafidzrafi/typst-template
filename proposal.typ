// Entry point. Renders the whole proposal from one event's proposal.yaml.
// `--input data=<file>` renders another event with the same layout.

#import "lib/data.typ": load-event-data
#import "lib/style.typ": *
#import "lib/cover.typ": cover-page
#import "lib/statement.typ": statement-page
#import "lib/endorsement.typ": endorsement-page
#import "lib/committee.typ": committee-section
#import "lib/agenda.typ": agenda-table
#import "lib/budget.typ": funding-table, division-budget-table, total-budget-table, expenditures, division-items
#import "lib/appendix.typ": appendix-page

#let event = load-event-data("proposal.yaml").event

#set document(
  title: "Proposal Kegiatan " + str(event.nama).replace("_", "") + " " + str(event.organisasi),
  author: str(event.organisasi),
)

#let full-date = [#event.jadwal.tanggal #event.jadwal.bulan #event.jadwal.tahun]

// Committee roster: office holders first, then every division.
#let committee-roster = (
  (name: event.ketua_pelaksana.nama, role: "Ketua Pelaksana"),
  (name: event.kepanitiaan.sekretaris.nama, role: "Sekretaris Pelaksana"),
  (name: event.kepanitiaan.bendahara.nama, role: "Bendahara Pelaksana"),
) + event.kepanitiaan.divisi.map(division => (
  (name: division.koordinator.nama, role: "Koordinator " + division.nama),
) + division.anggota.map(member => (name: member.nama, role: "Anggota " + division.nama))).flatten()

#let committee = (
  divisions: event.kepanitiaan.divisi,
  roster: committee-roster,
  count: committee-roster.len(),
)

#show: proposal-rules

#cover-page(event)
#pagebreak()

#statement-page(event)
#pagebreak()

#set page(margin: endorsement-margin)
#endorsement-page(event, committee)
#pagebreak()

#set page(margin: body-margin)

= Pendahuluan

== Latar Belakang

#for paragraph in event.narasi.latar_belakang {
  body-paragraph(parse-markup(paragraph))
}

== Landasan Kegiatan

#body-paragraph(parse-markup(event.narasi.landasan))

= Nama Kegiatan

// The official template prints the activity name here, without caps and
// without bold. It is the same string the cover and the letters use, so the
// three can never disagree.
#align(center)[#activity-name(event)]
// Word gives this centred line 12pt of space after; the next banner absorbs
// all but 2.16pt of it.
#v(2.16pt)

= Tema Kegiatan

#align(center)[“#format-theme(event.tema)”]
#v(2.16pt)

= Tujuan Kegiatan

Tujuan diadakan Program Kerja ini adalah:

// Word squeezes only the second objective, and only enough to keep it on one
// line: 1.45pt of interword space against the natural 3pt.
#body-enum(..event.narasi.tujuan.enumerate().map(((i, objective)) =>
  tighten-spaces(space-width: if i == 1 { 1.45pt } else { 3pt }, parse-markup(objective))))

#pagebreak()
= Waktu dan Tempat Kegiatan

Waktu dan tempat pelaksanaan kegiatan ini adalah:

// Word leaves table-like blocks ragged right; only body prose is justified.
#block[
  #set par(justify: false)
  #grid(
    columns: (99.25pt, 1fr),
    row-gutter: body-leading,
    pad(left: 21.3pt)[hari, tanggal], [: #event.jadwal.hari, #full-date],
    pad(left: 21.3pt)[waktu], [: #event.jadwal.waktu],
    pad(left: 21.3pt)[tempat], par(hanging-indent: 7.1pt)[: #event.jadwal.tempat],
  )
]
// The reference keeps an empty paragraph here; only 10.64pt of its line
// survives the space before the next banner.
#v(10.64pt)

= Sasaran Kegiatan

Sasaran kegiatan ini adalah :

// This list sits deeper than the body lists (number at 24.55pt, text at
// 42.55pt), as the reference does, and keeps its 1.15 line spacing.
#block[
  #set par(leading: letter-leading, justify: false)
  #enum(
    indent: 24.55pt,
    body-indent: 6pt,
    numbering: (..n) => numbering("1.", ..n) + " ",
    spacing: letter-leading,
    ..event.narasi.sasaran.map(target => [#parse-markup(target)]),
  )
]

#pagebreak()
= Susunan Kepanitiaan

#committee-section(event, committee)

#pagebreak()
= Susunan Acara

// The reference indents this line 28.35pt and leaves 26.16pt to the table.
#block(above: 0pt, below: 0pt)[#pad(left: 28.35pt)[Susunan Acara dari kegiatan ini adalah :]]
#v(9.64pt)
#agenda-table(event)

#pagebreak()
= Alokasi Dana

// The reference spaces this sub-heading 1.96pt lower than the one in section I,
// and indents its title 8.89pt past the space after the number.
#v(1.96pt)
== #h(8.89pt)SUMBER DANA

// Word draws a table 9.54pt below its heading, not the 12.74pt of a paragraph.
#block(above: 0pt, below: 0pt)[#v(-3.14pt)#funding-table(event.anggaran.sumber_dana)]

// Same manual gap before 9.2.
#v(1.71pt)
== #h(8.89pt)PENGELUARAN TIAP SIE

// Each division keeps its heading and table on one page, with the same 9.54pt
// gap Word puts under the sub-heading.
#for (i, division) in expenditures(event).enumerate() {
  block(breakable: false, above: 0pt, below: 0pt)[
    #v(if i == 0 { 0pt } else { 24.7pt })
    #text(weight: "bold")[#box(width: 14.2pt)[#(i + 1).#" "]#parse-markup(division.sie)]
    #v(-2.82pt)
    #division-budget-table(division-items(division))
  ]
}

== #h(4.5pt)TOTAL PENGELUARAN

#block(above: 0pt, below: 0pt)[#v(-3.07pt)#total-budget-table(event)]

#pagebreak()
= Penutup

// The closing section keeps the first-line indent but no block indent. The
// reference compresses the interword spaces of the first two paragraphs to keep
// its line breaks; the widths are measured from it.
#let closing-spaces = (2.56pt, 2.70pt)
#for (i, paragraph) in event.narasi.penutup.enumerate() {
  indented-paragraph(tighten-spaces(space-width: closing-spaces.at(i, default: 3pt), parse-markup(paragraph)))
}

#pagebreak()
#appendix-page(event, committee-roster)
