// Page 2: statement letter (surat pernyataan). Letter spacing (1.15 lines) so
// that the whole statement keeps to a single page.

#import "style.typ": *
#import "signature.typ": stamp-box

#let statement-page(event) = {
  set page(margin: statement-margin)
  set par(leading: letter-leading, spacing: 0pt, justify: true, first-line-indent: 0pt)

  // Word puts the first baseline 12.88pt below the 3cm margin; the offset keeps
  // the title baseline at 97.92pt like the reference.
  v(3.66pt)
  align(center, text(size: 13.92pt)[#underline[SURAT PERNYATAAN]])
  v(15.34pt)

  [Saya yang bertanda tangan dibawah ini.]
  v(19.89pt)

  grid(
    columns: (42.55pt, 1fr),
    row-gutter: letter-leading,
    [Nama], [: #event.ketua_pelaksana.nama],
    [NIM], [: #event.ketua_pelaksana.nim],
    [Prodi], [: #event.ketua_pelaksana.prodi],
    [Jurusan], [: #event.ketua_pelaksana.jurusan],
    [Alamat], [: #event.ketua_pelaksana.alamat],
    [Telp/Hp], [: #event.ketua_pelaksana.telp],
  )
  // Word's last grid row is 0.24pt taller than the rest.
  v(23.97pt)

  // The bare name: the organisation it belongs to is spelled out right after it,
  // so the abbreviation here would repeat the same words twice.
  tighten-spaces(space-width: 2.70pt)[adalah ketua pelaksana kegiatan #parse-markup(event.nama), pada #event.organisasi #event.institusi.]
  v(23.73pt)

  tighten-spaces(space-width: 2.27pt)[Pada hari #event.jadwal.hari tanggal #event.jadwal.tanggal bulan #event.jadwal.bulan tahun #event.jadwal.tahun diselenggarakan kegiatan #activity-name(event) di #event.institusi. Unsur kepanitiaan kegiatan adalah mahasiswa aktif yang menjadi anggota fungsionaris #event.organisasi periode #event.periode.]
  // Same 0.24pt: Word rounds this paragraph gap up.
  v(23.97pt)

  [Untuk itu saya menyatakan dengan sebenarnya bahwa:]
  v(7.89pt)

  enum(
    indent: 0pt,
    body-indent: 12.3pt,
    spacing: letter-leading,
    [Kegiatan ini dilaksanakan secara Luring (_Offline_) dengan menerapkan protokol kesehatan yang ketat sesuai dengan arahan dari kampus dan pemerintah.],
    [Dalam pelaksanaan kegiatan tersebut, panitia pelaksana tidak akan bertindak untuk mencederai fisik atau mental peserta kegiatan.],
    [Dalam pelaksanaan kegiatan apabila terjadi kekerasan fisik atau mental yang mengakibatkan cidera fisik maupun mental peserta kegiatan, yang dilakukan oleh panitia menjadi tanggung jawab panitia pelaksana, bukan tanggung jawab \ institusi.],
    [Apabila terjadi tindakan pelanggaran hukum dalam kegiatan, menjadi tanggung jawab panitia pelaksanaan, bukan tanggung jawab institusi.],
    [Kegiatan ini dilaksanakan pada pukul #event.jadwal.waktu.],
  )
  v(17.97pt)

  tighten-spaces(space-width: 2.28pt)[Demikian surat pernyataan ini saya buat dengan penuh kesadaran dan tanggung jawab.]
  // Word's accumulated rounding leaves this gap 0.85pt shorter than the
  // 24.58pt the block spacing suggests.
  v(23.73pt)

  // Signature block. Every line of the right column starts on one x, but the
  // materai box does not: the reference sets it 20.95pt left of that column.
  // The column is as wide as its longest line, so a long name stays on one line
  // instead of wrapping into the right margin, and nothing here is justified: a
  // short line such as the date must not stretch.
  context {
    set par(justify: false)
    let date-line = [#event.administrasi.tempat_surat, #event.administrasi.tanggal_surat]
    let right-lines = (
      date-line,
      [Ketua Pelaksana,],
      [#event.ketua_pelaksana.nama],
      [NIM. #event.ketua_pelaksana.nim],
    )
    let right-width = right-lines.map(line => measure(line).width).fold(0pt, calc.max)

    grid(
      columns: (1fr, right-width),
      row-gutter: letter-leading,
      [], date-line,
      [Menyetujui,], [],
      [Dosen Pembina WRI,], [Ketua Pelaksana,],
    )
    v(7.50pt)

    grid(
      columns: (1fr, right-width),
      row-gutter: letter-leading,
      [
        #v(52.95pt)
        #event.pejabat.pembina.nama \
        NIP. #event.pejabat.pembina.nip
      ],
      [
        #place(top + left, dx: -20.95pt, stamp-box())
        #v(52.95pt)
        #event.ketua_pelaksana.nama \
        NIM. #event.ketua_pelaksana.nim
      ],
    )
  }
}
