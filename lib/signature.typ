// The materai box on the statement page.

// The reference places this box 20.95pt left of the right-hand column, so it
// does not sit on the same x as the date and the name above it.
#let stamp-box() = rect(
  width: 55.95pt,
  height: 43.95pt,
  stroke: 0.5pt,
  inset: 0pt,
  pad(
    left: 7.57pt,
    top: 7.59pt,
    align(left + top, par(leading: 8.85pt, justify: false, text(weight: "bold")[Materai \ 10000])),
  ),
)
