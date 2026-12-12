# typst-template

Renders a WRI activity proposal, its invitation letters, and its attendance sheets from YAML.

One event is one directory under `events/`. `proposal.yaml` builds the proposal,
`undangan.yaml` builds the letters, and `absensi.yaml` builds the attendance sheets.
Nothing is typed into the `.typ` files, so an event is data rather than code.

Geometry is measured from the WRI Hacktoberfest 2026 proposal, six Hacktoberfest
2026 letters, and an Open Recruitment attendance sheet, all produced in Word and
Google Docs. A build lands within 0.6pt of those references, and `verify.py`
fails a build that leaves the contract.

## Requirements

- Typst 0.15 or newer (tested on 0.15.1). No external Typst packages are downloaded.
- Times New Roman font installed on the system. Check availability with:

```sh
typst fonts | grep -i "times new roman"
```

- `uv` (or Python 3.11+ with `pdfminer.six` and `pyyaml`) for `verify.py`.

## Start a new event

```sh
cp -R events/_template events/<slug>
$EDITOR events/<slug>/proposal.yaml     # proposal
$EDITOR events/<slug>/undangan.yaml     # letters
$EDITOR events/<slug>/absensi.yaml      # attendance sheets
```

Build each document:

```sh
typst compile proposal.typ events/<slug>/proposal.pdf \
  --input data=events/<slug>/proposal.yaml
typst compile undangan.typ events/<slug>/undangan.pdf \
  --input data=events/<slug>/undangan.yaml
typst compile absensi.typ events/<slug>/absensi.pdf \
  --input data=events/<slug>/absensi.yaml
```

Without `--input`, the entrypoints render whichever slug `events/aktif.yaml`
names, so a plain `typst compile proposal.typ` and an editor preview build the
same document. Edit `events/aktif.yaml` to change the active event:

```yaml
event: <slug>
```

`events/*` is gitignored except `events/_template/` and `events/aktif.yaml`,
because a filled event carries the names and NIMs of the committee. A fresh
clone contains no real event directory, so point `events/aktif.yaml` at
`_template` or at your own event directory first.

## Verify

```sh
uv run verify.py events/<slug>/proposal.pdf
```

Pass `--data` when verifying a PDF outside its event directory, and pass
`--genericity` to test proposal compilation with three and six divisions:

```sh
uv run verify.py /tmp/proposal.pdf --data events/_template/proposal.yaml --genericity
```

`verify.py` reads the document kind from the PDF, prints `PASS` or `FAIL` per
check, and exits `1` when any check fails.

## Data

| File | Holds |
|---|---|
| `proposal.yaml` | event name and theme, organisation, officer, schedule, roster, agenda, budget, prose |
| `undangan.yaml` | letter number prefix, signatories, one entry per recipient |
| `absensi.yaml` | one `bagian` per sheet: title, third column, people, blank rows |

Every field is commented in `events/_template/`. Three rules the templates rely on:

- Text markup is `_italic_` only; the template adds no slant of its own, and other Typst syntax characters render literally.
- `nama` is the bare activity name; every page prints it joined with `organisasi`.
- Caps are a display style: the banners uppercase the line, while the YAML keeps regular casing.

A recipient entry carries `sapaan` (personal letter: `Saudara`, `Saudari`,
`Bapak`, or `Ibu`) or `delegasi` (organisation letter, e.g. `dua (2)`), which
also fixes the closing pronoun to `Saudara`. An entry with neither stops the
build with an error naming the recipient.

An attendance sheet whose `kolom` is `NIM` keeps the reference's column width;
any other value is treated as text and wraps inside a wider column. Each row
provides `nama` plus the matching third-column field (such as `nim`, `jabatan`,
`bidang`, or `instansi`).

## Known limitations

- The reference's hand-dragged table rows and stray empty paragraphs cannot be
  reproduced from content, so a budget page can sit up to 11.5pt lower there.
- Typst has no Word-style space compression, so four paragraphs keep the
  reference's line breaks while the last justified line ends up to 5pt short.
- Long strings grow their block instead of overrunning it. A name long enough to
  add a line to the statement page carries the signature block to a second page.
- Page breaks follow the reference rather than the data, so inspect the output
  when an event's roster or budget changes substantially.
- Rendered PDFs are gitignored and the reference documents are not tracked, so a
  clone cannot re-run the comparison that produced `expected.json`.
