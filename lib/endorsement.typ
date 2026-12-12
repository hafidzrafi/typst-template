// Page 3: endorsement sheet (lembar pengesahan).

#import "style.typ": *
#import "budget.typ": total-funding

#let numbered-item(no, label) = [#box(width: 14.2pt)[#no#" "]#label]
#let sub-item(no, label) = pad(left: 21.25pt)[#box(width: 21.3pt)[#no#" "]#label]

#let endorsement-page(event, committee) = {
  // The sheet states what the event is funded with, not what it spends: the two
  // need not match, and this line is the funding side.
  let funding = total-funding(event.anggaran.sumber_dana)
  set page(margin: endorsement-margin)
  set par(leading: body-leading, spacing: 0pt, justify: true, first-line-indent: 0pt)

  // One context so that the measured title height and the signature block that
  // follows the table share the same shift.
  context {
    let label-column = 155.95pt

    // Title baselines sit at 74.88 and 88.80. Word shades each line separately:
    // strips 414pt wide, 13.68/15.84pt tall, 1.55pt past the text frame on each
    // side. The name strip also carries the organisation, and grows a line when
    // the two do not fit; `shaded-strip` grows with it, so the list follows the
    // title on its own.
    let title = activity-title(event, 414pt)
    v(0.06pt)
    align(center, shaded-strip(text(weight: "bold")[LEMBAR PENGESAHAN PROPOSAL KEGIATAN], width: 414pt, height: 13.68pt, top-pad: 3.09pt))
    align(center, shaded-strip(title, width: 414pt, height: 15.84pt, top-pad: 3.33pt))
    // The strip below the title carries the name and the organisation on one
    // line, so the title block ends one strip early. The reference has a third
    // strip there and spaces the list 17.02pt below it; keeping that space would
    // leave the list 17.08pt lower than the section banners put their body. This
    // gap gives the strip edge the same distance to the first line that a banner
    // strip has.
    v(13.86pt)

    let details = grid(
      columns: (label-column, 1fr),
      row-gutter: body-leading,
      numbered-item[1.][Kegiatan], par(hanging-indent: 7.1pt, justify: false)[: #activity-name(event)],
      numbered-item[2.][Ketua Pelaksana], [],
      sub-item[a.][Nama], par(hanging-indent: 7.1pt)[: #event.ketua_pelaksana.nama],
      sub-item[b.][NIM], [: #event.ketua_pelaksana.nim],
      // The reference types this row as one run: label and value inline, not in
      // the colon column, so the label does not run into the value.
      grid.cell(colspan: 2, pad(left: 21.25pt)[#box(width: 21.3pt)[c.#" "]Jurusan/Program Studi : #event.ketua_pelaksana.jurusan/#event.ketua_pelaksana.prodi]),
      numbered-item[3.][Waktu Pelaksanaan], [: #event.jadwal.hari, #event.jadwal.tanggal #event.jadwal.bulan #event.jadwal.tahun],
      numbered-item[4.][Tempat Pelaksanaan], par(hanging-indent: 7.1pt)[: #event.jadwal.tempat],
      numbered-item[5.][Biaya], [: #format-currency(funding)],
      [], pad(left: 7.1pt)[#emph[(#number-to-words(funding) Rupiah)]],
      // One source reads as a plain value; two or more become a list whose
      // dashes stack under the first one. The indent is the advance of ": ".
      numbered-item[6.][Sumber Dana], if event.anggaran.sumber_dana.len() == 1 {
        [: #event.anggaran.sumber_dana.at(0).uraian]
      } else {
        par(hanging-indent: 6.33pt)[: #event.anggaran.sumber_dana.map(source => "- " + source.uraian).join("\n")]
      },
      numbered-item[7.][Panitia #emph[Offline]], [: #committee.count Orang],
      // The reference hangs this cell 7.1pt: the wrapped continuation sits in the
      // column the colon opens, not under it.
      numbered-item[8.][Peserta #emph[Offline]], par(hanging-indent: 7.1pt)[: #event.peserta.jumlah Orang (#event.peserta.keterangan)],
    )
    // The signature block hangs from the list's last baseline instead of sitting
    // at fixed page baselines. A title that wraps and a list that runs long both
    // move the list, and the block follows it, so the space between the two stays
    // the reference's. 454.56pt is the reference baseline of `Malang,`, and
    // 32.58pt the distance from the list's last baseline to it.
    details
    // Signature block. Word fills the gaps with empty single-spaced paragraphs,
    // so every row is placed at its measured baseline instead of being stacked.
    // Baselines: 454.56, 468.48, 537.36, 551.52, 592.80, 624.48, 703.92, 719.76.
    // The reference indents the Ketua Pelaksana names 33pt right of their title,
    // and the HMTI names 36pt left of theirs. Each right-hand block is aligned on
    // one x instead: the title line that opens it.
    //
    // The right column is as wide as its longest line and keeps the reference's x
    // until it no longer fits the frame, then moves left only as far as it must.
    // The left column takes what is left, so a long name there wraps inside its
    // own column instead of growing the right one into the margin. A name is
    // placed together with its NIM in one block: if it has to wrap, the NIM moves
    // down with it rather than being overrun.
    context {
      // `here()` is the insertion point after the list, which is the baseline of
      // its last row. The block keeps its distance from that, whatever the title
      // and the list did above it.
      let shift = here().position().y + 32.58pt - 454.56pt
      let max-width(lines) = lines.map(line => measure(line).width).fold(0pt, calc.max)
      // Widths here are relative to the text frame, which is what `place` uses.
      let frame-width = 210mm - endorsement-margin.left - endorsement-margin.right
      // Closest the right column may come to the left one.
      let column-gap = 14.2pt

      let chair-wri = event.pejabat.ketum_wri.nama
      let chair-event = event.ketua_pelaksana.nama
      let advisor = event.pejabat.pembina.nama
      let chair-hmti = event.pejabat.ketua_hmiti.nama
      let date-line = [#event.administrasi.tempat_surat, #event.administrasi.tanggal_surat]
      let id-wri = [NIM. #event.pejabat.ketum_wri.nim]
      let id-event = [NIM. #event.ketua_pelaksana.nim]
      let id-advisor = [NIP. #event.pejabat.pembina.nip]
      let id-hmti = [NIM. #event.pejabat.ketua_hmiti.nim]

      // The reference sets its two right-hand blocks 3pt apart (362.30 and
      // 365.30 from the page edge, or 248.89pt and 251.89pt from the frame's).
      // That reads as one column and is not one: a long name in the upper block
      // would move it alone and leave the lower block behind. Both blocks share
      // one x, so a name that pushes the column moves both.
      //
      // The column keeps the reference's x until a name no longer fits, then
      // moves left. It stops where the left column would start losing lines: the
      // left column keeps its own width, and the right block wraps instead. A
      // long name there costs one wrapped line, not three on the other side.
      let right-top = max-width(([Ketua Pelaksana,], chair-event, id-event, date-line))
      let right-bottom = max-width(([Ketua Umum HMTI,], chair-hmti, id-hmti))
      let left-top = max-width(([Ketua Umum WRI,], chair-wri, id-wri))
      let left-bottom = max-width(([Dosen Pembina WRI,], advisor, id-advisor))
      let right-needed = calc.max(right-top, right-bottom)
      let left-needed = calc.max(left-top, left-bottom)
      let right-x = calc.min(
        248.89pt,
        calc.max(frame-width - right-needed, left-needed + column-gap),
      )
      let left-width = calc.max(0pt, right-x - column-gap)
      let right-width = calc.max(0pt, frame-width - right-x)

      // `leading` sets the gap between a name and its NIM: 537.36+7.95+6.21 =
      // 551.52 and 703.92+7.95+7.89 = 719.76. Names are not justified: a column
      // too narrow for one would otherwise stretch it across the full width.
      let row(dy, x, w, leading: 0pt, content) = place(
        top + left,
        dx: x,
        dy: dy - 63.78pt - 7.945pt + shift,
        block(width: w, par(leading: leading, justify: false, content)),
      )

      row(454.56pt, right-x, right-width, date-line)
      row(468.48pt, 0pt, left-width, [Ketua Umum WRI,])
      row(468.48pt, right-x, right-width, [Ketua Pelaksana,])
      row(537.36pt, 0pt, left-width, leading: 6.21pt, [#chair-wri \ #id-wri])
      row(537.36pt, right-x, right-width, leading: 6.21pt, [#chair-event \ #id-event])
      row(592.80pt, 139.50pt, frame-width - 139.50pt, [Mengetahui dan menyetujui,])
      row(624.48pt, 0pt, left-width, [Dosen Pembina WRI,])
      row(624.48pt, right-x, right-width, [Ketua Umum HMTI,])
      row(703.92pt, 0pt, left-width, leading: 7.89pt, [#advisor \ #id-advisor])
      row(703.92pt, right-x, right-width, leading: 7.89pt, [#chair-hmti \ #id-hmti])
    }
  }
}
