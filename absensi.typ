// Attendance sheets for one event. Edit the event's absensi.yaml, not this
// file. Each `bagian` starts a new sheet and numbers its rows from one.

#import "lib/data.typ": load-event-data
#import "lib/attendance.typ": *

// `--input data=<file>` renders another sheet set with the same layout. The
// event's proposal.yaml sits beside it and supplies the name, organisation,
// period, and schedule.
#let loaded = load-event-data("absensi.yaml")
#let attendance = loaded.data
#let event = loaded.event

#set document(
  title: "Daftar Hadir " + str(event.nama).replace("_", ""),
  author: str(event.organisasi),
)

#show: attendance-rules

#for (i, section) in attendance.bagian.enumerate() {
  if i > 0 { pagebreak() }
  attendance-sheet(section, event)
}
