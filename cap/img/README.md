# cap/img - the figures

One hand-authored SVG per figure, referenced from a chapter as
`img/<name>.svg`. `build.py` finds them by scanning each chapter's body for
`img/*.svg`, counts them in the part index, and reports both directions:
a reference with no file (*not drawn yet*) and a file no chapter references
(*orphan*).

**Part 1 is complete: 100 figures across its thirty chapters.** Parts 2 to 5
are planned and not drawn.

**No figure invents a number.** Every value in a measurement figure comes from a
table in the chapter that references it. Where the chapter states a range or
several runs, the figure draws the range rather than picking one of them. Where
the chapter declines to decompose something, the figure says so instead of
filling the gap - `p1-01-roundtrips.svg` draws PostgreSQL's single hop as one
undecomposed block for exactly that reason.

## Two visual languages, one palette

| | for | looks like |
|---|---|---|
| **measurement** | bars, lines, stacks, anything carrying a number | no chart frame, few gridlines, direct labels at the mark, axes that stop where the data stops, a word beside every colour |
| **mechanism** | nodes, paths, panels, sequences, decisions | flat filled panels, solid shapes, bold weight, one idea per panel, step numbers keyed to the caption |

Most figures use both: a mechanism diagram on top and a measurement panel
below, or a table of rows with a chart under it. The two share one palette and
one type stack, which is what keeps them one book.

Copy the `<style>` preamble verbatim from any recent file - every figure in
Part 1 carries the identical custom-property block and `.mono` rule, then
appends its own classes before `</style>`. Do not invent palette values.

`p1-01-triangle.svg` and `p1-01-fixed-point.svg` predate this convention - a
blueprint-line style and a hand-drawn style, each used once. They are legible
and language-neutral, so they stand; nothing else should copy them.

## The class vocabulary that settled

Not a framework, just the names that recur, so a new figure reads like the
others:

| class | what it is |
|---|---|
| `.h` | the small letter-spaced header line at `y="18"` |
| `.cl` / `.clh` | column and section headings, 8.5px bold, letter-spaced |
| `.bx` / `.bxh` / `.note` | a neutral panel, an accent band for the chapter's own sentence, a warn band for what the chapter admits |
| `.b` / `.t` / `.cap` | 11px bold lead, 10px body, 10.5px caption below the drawing |
| `.bw` | an 11px bold lead inside a warn band |
| `.ar` / `.arw` | arrows, grey and warn, with the `a-g` / `a-w` markers |
| chips | a rounded rect plus 9px bold letter-spaced text, for a verdict on a row |

Layout conventions: 720 px wide, content between `x="8"` and `x="712"`, two
half-width panels at `x="8"` and `x="368"` with width `344`, body lines 13 px
apart, caption lines 16 px apart, the `viewBox` height set to the last caption
baseline plus about 8.

## Honesty devices

Three of them hardened over Part 1 and should carry forward:

- **A closing caption naming what is illustration.** Where a figure draws three
  rows because three is legible, the caption says the rows are an illustration
  and the rule is the chapter's.
- **A dash where the chapter attributes nothing.** `p1-25-nine-defects.svg` and
  `p1-30-three-lists.svg` print `-` rather than guessing a chapter, and a note
  says how many dashes there are and why.
- **A warn band for the thing the figure would rather not say.** Every figure
  that draws a result also draws the gap beside it: the measurement that sits
  above its own fit line, the queue that is correct and lossy, the arithmetic
  with no estate behind it.

## Rules every file follows

- **Self-contained.** No external font, no external stylesheet, no raster.
  System sans stack; `ui-monospace` system stack for identifiers only.
- **Its own dark mode.** Each file carries a `@media (prefers-color-scheme: dark)`
  block, so one file reads correctly on a light and a dark page and the chapter
  knows nothing about it.
- **Colour is never the only channel.** Anything said with colour is also said
  with a shape, a hatch, a stroke weight, a direction glyph or a word.
- **Legible at 720 px wide**, which is the width the chapters are read at.
- **`<title>` and `<desc>`** on every file, describing what the figure shows -
  not what it means.

## Text inside the drawing, and the `-ru` twin

One SVG serves both editions. The original intention was to keep text out of
the drawing and put it in the caption, using acronym letters (`C A P`, `E L C`),
numbered callouts keyed to a caption legend, and pictograms.

In practice Part 1 did not hold to that. Nearly every figure carries English
words inside it, because the figures turned out to do most of their work through
labelled rows, chips and bands rather than through shapes alone. That is a
deliberate trade - the figures are more useful and less portable - and the bill
for it is a `-ru` twin per figure.

**No `-ru` twin has been drawn yet.** The Russian edition currently shows the
English figure. A twin is a copy of the file with the inside text translated and
decimal commas applied; the geometry does not change, so the work is translation
plus a width check, not redrawing.

## Placed, not just drawn

The index column counts a figure as drawn when the file exists and the chapter
names it, which for a while meant a name in a planning block under `## Figures`
and nothing in the prose.

**Part 1 is placed.** All 98 figures sit in the section whose argument they
make, as a `<figure>` with an `<img>`, a `Figure P.CC.N` label and a caption, in
both editions; the planning blocks are gone, and so are the `*Step 4 - drawn*`
lines that tracked them. PLAN.md section 6 holds the markup and the numbering
rule. Parts 2 to 5 have neither figures nor planning blocks yet.

`build.py` finds a figure by matching `img/*.svg` anywhere in the chapter body
and takes the set, so an `<img>` reference counts exactly as the planning line
did and removing the block changed no tally.

## Parked

`unused/` holds figures that are drawn and correct and have no chapter to sit
in. `build.py --check` does not scan it, so nothing there is reported as an
orphan. Its own README says why each one is there.
