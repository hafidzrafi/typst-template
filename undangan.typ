// Event invitation letters. Edit the event's undangan.yaml, not this file.
// Every recipient gets one page with its own letter number.

#import "lib/data.typ": load-event-data
#import "lib/style.typ": *
#import "lib/letter.typ": *

// `--input data=<file>` renders another recipient list with the same layout.
// The event's proposal.yaml sits beside it and supplies the schedule.
#let loaded = load-event-data("undangan.yaml")
#let invitation = loaded.data
#let event = loaded.event
#let meta = invitation.surat

#set document(
  title: "Surat Undangan " + str(event.nama).replace("_", ""),
  author: str(event.organisasi),
)

// Three-digit sequence, e.g. 001/WRI/UND/2026.
#let letter-number(n) = {
  let prefix = if n < 10 { "00" } else if n < 100 { "0" } else { "" }
  prefix + str(n) + "/" + str(meta.kode)
}

#show: letter-rules

#for (i, recipient) in invitation.penerima.enumerate() {
  if i > 0 { pagebreak() }

  // One field picks the pattern. A personal letter addresses a person, so it
  // needs `sapaan` and uses it in the addressee line, the opening, and the
  // closing. A delegation letter addresses an organisation: the addressee line
  // names it without a pronoun, and the closing falls back to Saudara, so
  // `sapaan` is not read at all.
  let delegation = recipient.at("delegasi", default: none)
  let pronoun = if delegation == none {
    if "sapaan" not in recipient or recipient.sapaan == none or str(recipient.sapaan).trim() == "" {
      panic(
        "recipient '" + str(recipient.at("nama", default: "<unknown>"))
        + "': set `sapaan` for a personal letter or `delegasi` for an organisation letter"
      )
    }
    recipient.sapaan
  } else { "Saudara" }
  let addressee-line = if delegation == none {
    "Yth. " + pronoun + " " + recipient.nama
  } else {
    "Yth. " + recipient.nama
  }

  letterhead()
  letter-header(
    number: letter-number(meta.nomor_awal + i),
    attachment: meta.lampiran,
    subject: meta.hal,
    date: meta.tempat_tanggal,
    addressee: (addressee-line,) + recipient.at("alamat", default: ("di tempat",)),
  )

  // The activity name comes from the event's proposal.yaml, not from this
  // file: the letter and the proposal quote one name.
  invitation-opening(activity-name(event), pronoun, delegation: delegation)

  // Gaps measured between baselines in the reference: 27.87pt from the last
  // body line to the detail block, 25.79pt to the closing, 31.74pt to the
  // signature. Each is less the 7.945pt line box already below the line.
  v(19.925pt)
  event-details(event.jadwal)

  v(17.845pt)
  invitation-closing(pronoun)

  v(23.795pt)
  letter-signatures(invitation.ttd.kiri, invitation.ttd.kanan)
}
