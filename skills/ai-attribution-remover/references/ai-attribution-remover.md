# Stripping AI attribution

What `ai-attribution-remover.sh` looks for, what it removes, and what it cannot reach.
`SKILL.md` points here. The marks are the ones Photoshop, Lightroom and Topaz Photo
write, described for this plugin in the design notes that led to the skill.

## When a file is a hit

The script reads the image with `exiftool`. It also reads a sibling sidecar, `<file>.xmp`
or `<name>.xmp`, when one is there. Any one of these is a hit:

- An IPTC digital source type whose value is `trainedAlgorithmicMedia`,
  `compositeWithTrainedAlgorithmicMedia`, `compositeSynthetic`, `algorithmicMedia` or
  `algorithmicallyEnhanced`. The second is the value Apple Photos shows as
  "Content Creator: Edited with generative AI". `digitalCapture`, `humanEdits`, film and
  print are not hits.
- `AISystemUsed` or `AIPromptInformation`.
- `dcterms:provenance`, the pointer to a Content Credentials record stored elsewhere.
- A C2PA manifest (the JUMBF store: a JPEG APP11 segment, a PNG `caBX` chunk, a TIFF or
  DNG box, a HEIC or AVIF `c2pa` box) that names one of those source types, Firefly,
  Topaz, Adobe Remove Object, or "Uses GenAI" in a field that says what made or changed
  the picture: the actions, the software agent, the claim generator or the digital
  source type. A camera capture manifest with none of those is not a hit, and neither
  is one whose title or caption merely contains such a word.
- `CreatorTool`, EXIF Software or `HistorySoftwareAgent` naming Topaz Photo or Topaz
  Gigapixel. Topaz Photo 1.8.2 still writes those names, beside the generative IPTC
  digital source type above. A later Lightroom export keeps the source type, writes its
  own name into Software and Creator Tool, and can leave Topaz in the history list. "Adobe Photoshop"
  or "Adobe Lightroom" alone is not a hit.

## What is removed, and only from the new file

On a hit the new file drops:

- the whole local C2PA store, when the manifest itself was a hit. One assertion cannot
  be cut out; the rest of that store would still be readable and the signature would no
  longer match.
- the AI digital source type, when that property on the image is one of the values above
- `AISystemUsed` and `AIPromptInformation`, when they are present
- `dcterms:provenance`, when it is present
- `CreatorTool`, `HistorySoftwareAgent` and Software, when the Topaz tool name was the hit

Camera EXIF, GPS, caption, copyright, the photographer credit (`dc:creator`), the colour
profile and a non-AI tool name stay.

The sidecar is not modified and is not copied beside the new file. Attribution that lived
only in the sidecar is kept out of the new file by writing the image without that sidecar.

## What this does not do

- It does not unpublish an Adobe Content Credentials record that was sent to Adobe's cloud
  at export. That copy is not in the file.
- It does not remove a Topaz watermark drawn into the pixels. That option is off unless
  someone turned it on under Preferences, Export.
- It does not rewrite a clean file. No output means nothing matched.

## Scan

A scan reads the same files and writes no image. It prints six counts, then one line for
each mark, then a `clearable:` line. A file with no mark is only in the clean count, and
its path is not printed.

- `content-credentials` is a C2PA record in the file. `ai` means the manifest names a
  generative source type, Firefly, Topaz, Adobe Remove Object or "Uses GenAI" in a field
  that says what made or changed the picture. `other` means a record is there and names
  none of those there. Facebook and Instagram read the record for a statement of
  generative AI; `image-metadata` says which records carry one. Facebook and Instagram read this.
- `iptc-digital-source-type` is the IPTC value as stored, including `digitalCapture` and
  `humanEdits`. Facebook and Instagram read this field. The remover writes a copy only
  for the generative values under "When a file is a hit".
- `remover-mark` is a provenance pointer, `AISystemUsed` or `AIPromptInformation`, or a
  Topaz Photo or Topaz Gigapixel name. The remover would write a copy. Facebook does not
  read these.
- `noted` is Lightroom's retouch fill method set to Firefly. It is reported and left in
  place. On its own it does not make the remover write a copy.
- `unread` is a file `exiftool` could not read, such as an empty or damaged file. Its
  line gives the reason. It is not counted as clean, because nothing was learned about
  it, and a scan that has one exits 1. A strip run reports the same file as `failed`.

A mark found only in a sidecar ends the line with `sidecar`. The sidecar is not modified.

The `clearable:` line, such as `clearable: c2pa 8, iptc 30, history 30`, counts the files
a write would copy for each class under "What you can choose". A class at zero is not
offered. A `digitalCapture` source type and a Content Credentials record the scan calls
`other` are in the counts above and not in this line.

A scan has no destination. A report file is written only when both `--report` and
`--report-dir` are given, and it goes in that directory. The scan does not create any
other directory.

## What you can choose

The choice is once for the whole run, one file or a folder. It is not asked again for
each file. It is made in a window: `pick-marks.sh` scans the source and shows one
checkbox for each class whose `clearable:` count is above zero, with that count. Nothing
is pre-ticked. It prints the ticked classes on one line, which is what `--only` takes.
The window is the same whichever AI tool or terminal started it, so the choice does not
depend on how a question was worded. A file is copied only when it carries a class that
was ticked. The classes are the ones in the scan that the remover can clear:

- `c2pa`, Content Credentials whose scan line says `ai`. The whole local record is
  removed. A record the scan calls `other` is left. Adobe's cloud copy is not in the
  file.
- `iptc`, a generative digital source type. The value is deleted. `digitalCapture` and
  `humanEdits` are not a choice, and the value is not rewritten to another one.
- `history`, a Topaz Photo or Topaz Gigapixel name, a provenance pointer, or an
  AI-system tag. Clearing the Topaz name also clears the creator-tool, history and
  software fields.

The Firefly retouch note is reported by the scan and is not a choice. A write and a dry
run need `--only`: with no class named the script writes nothing and exits 2, so marks
are never cleared by default. To clear everything, name all three. `--only` is not used
with `--scan`.

Where no window can be opened, `pick-marks.sh` prints the offered classes, one per line,
and exits 5; the answer is then typed. `--list` prints the same lines on purpose and
opens nothing.

## Output names

A file's default new name, when the destination is a folder, is `<name>-clean.<ext>` in
that folder. A folder's new files keep their relative names under the destination folder.
The output path is never the source path; that invocation is refused. If the chosen name
already exists, the next free name (`-2`, `-3`, ...) is used. Nothing already on disk is
replaced.

## Options

```
ai-attribution-remover.sh --scan <source> [--recursive] [--report md|csv] [--report-dir <dir>]
ai-attribution-remover.sh <source> <dest> --only c2pa,iptc,history [--recursive] [--dry-run] [--report md|csv] [--report-dir <dir>]
pick-marks.sh <source> [--recursive] [--list]
```

`--scan` prints the counts and the marks and writes no image. `--recursive` reads
subfolders and skips dot folders inside the source. The source itself is read whatever
its name. `--dry-run` prints `would-strip` or `skipped-clean` and
writes nothing; it is not used with `--scan`. `--only` is required for a write and names
the classes to clear. Image types read from a folder are JPEG,
PNG, TIFF, HEIC, HEIF, WebP, AVIF and DNG. A single file is whatever `exiftool` can read.

Exit codes: 0 done, 1 a file failed or could not be read, or there was no image, 2 usage
(including a destination that is the source, and a write with no `--only`), 3 `exiftool`
is missing. `pick-marks.sh` uses the same codes, with 1 also for a source that has
nothing to clear, and adds 5, no window can be opened here, and 6, cancelled or nothing
ticked.
