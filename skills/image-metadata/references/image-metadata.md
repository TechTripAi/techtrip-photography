# Reading image metadata

What `image-metadata.sh` prints. `SKILL.md` points here. The skill reads. It does
not write a new image and it does not clear a mark. Clearing a mark is
`ai-attribution-remover`.

## What is printed

Unset tags are left out. Binary blobs are left out. Camera Raw mask strokes are
left out, and the report says so in one line, because those lists are too long
to read. A sibling `.xmp` is read and shown under its own heading. It is not
modified.

## Two sizes

`--detail full` prints every set tag. It is the script's default, and it is a
few hundred lines for one photograph.

`--detail small` prints the verdict and then only the tags most people ask
about, under five headings. A heading is printed only when one of its tags is
set.

| Heading | Tags |
|---|---|
| `ai:` | `DigitalSourceType`, `Software`, `CreatorTool`, `HistorySoftwareAgent`, `AISystemUsed`, `AIPromptInformation`, `Provenance`, Lightroom's fill note, and, from a Content Credentials record, the action, the software agent, the claim generator, the source type and Adobe's parameter text |
| `copyright:` | `Artist`, `Creator`, `By-line`, `Copyright`, `CopyrightNotice`, `Rights`, `Credit`, `UsageTerms`, `WebStatement`, `Marked` |
| `camera:` | `Make`, `Model`, and the lens, as `LensModel`, or `Lens`, or `LensID` |
| `shot:` | `DateTimeOriginal`, or `CreateDate` without it, then `ExposureTime`, `FNumber`, `ISO`, `FocalLength`, `ExposureCompensation`, `ExposureProgram`, `MeteringMode`, `Flash`, `WhiteBalance` |
| `location:` | `GPSPosition`, or `GPSLatitude` and `GPSLongitude` without it, then `GPSAltitude`, `Sublocation`, `Location`, `City`, `State`, `Province-State`, `Country`, `Country-PrimaryLocationName` |

A tag that several groups carry is printed once. An owner written into several
copyright fields is printed once. Camera Raw settings are left out, because
they reuse names such as `WhiteBalance`. The headings with nothing set are
named in one last line, so a missing copyright or location reads as missing:

```
not set: copyright, location
```

The verdict lines are the same in both sizes. A sidecar is shown at the same
size as its image.

## Where it is printed

A single file is printed on screen. Nothing is written. A folder is printed on
screen, one section per file, each as soon as it has been read, so a long
folder shows where it has got to. The last line is the count:

```
image-metadata: files 12, facebook-instagram yes 2, no 9, unknown 1
```

A markdown file is written only when both `--report md` and `--report-dir` are
given. It holds the same lines laid out as markdown: a heading for each file,
the verdict lines as a list, and the tags in a fenced block so a viewer keeps
one tag to a line. In a small report each of the five headings is set in bold
above its own block. `--report-detail small` or `full` sets the size of the
file apart from the screen, so a folder can be small on screen and full in the
file. Without it the file is the size of the screen text. That file goes in the directory you name, as
`metadata-report.md`, or `metadata-report-2.md` when that name is taken.

## Facebook and Instagram

The first lines of each file are the verdict for that image. A sidecar is not
part of the verdict, because the sidecar is not what those apps receive when
the image is uploaded.

`facebook-instagram: yes` when either of these is in the image:

- A C2PA Content Credentials record that states generative AI: one of the
  source types `trainedAlgorithmicMedia`, `compositeWithTrainedAlgorithmicMedia`
  or `compositeSynthetic`, or the names Firefly, Adobe Remove Object or
  "Uses GenAI", in a field that says what made or changed the picture. Those
  fields are the actions, the software agent, the claim generator and the
  digital source type. The same word in the record's title, a caption or an
  author's name is not a flag, so a capture called `firefly at dusk.jpg` is a
  `no`.
- An IPTC digital source type of `trainedAlgorithmicMedia`,
  `compositeWithTrainedAlgorithmicMedia` or `compositeSynthetic`.

Those three source types are the ones the IPTC and C2PA standards class as
generative AI, and those two places are where Meta has said it reads. The
`reason:` line names which of them it was.

A `yes` means the file carries a note Meta has said it reads. It is not a
promise that a label appears: tests have seen Instagram skip files that carry
one. For a photo that was edited, not generated, Meta puts the note in the
post's Options menu and not on the post.

`facebook-instagram: no` when neither is present. `digitalCapture` and
`humanEdits` are not a flag.

`unconfirmed:` is a mark that no published source ties to a Facebook or
Instagram label. It is printed so you can see it, and it does not change the
verdict. There are three:

- `unconfirmed: iptc-digital-source-type` with a value of `algorithmicMedia`
  or `algorithmicallyEnhanced`. Neither standard classes these as generative
  AI.
- `unconfirmed: content-credentials algorithmic-source-type`, the same two
  values inside a Content Credentials record.
- `unconfirmed: content-credentials topaz`, a record that names Topaz as the
  tool and states none of the three generative source types.

`ai-attribution-remover` still treats each of those as a mark it can clear.

`not-a-flag:` is a mark Meta has not said it reads: a Topaz name in the tool
history, a provenance pointer, an AI-system tag, and Lightroom's Firefly fill
note (`RetouchAreaFill_method` or `RemoveAreasFill_method`, depending on the
export).

`facebook-instagram: unknown` when `exiftool` could not read the file, such as
an empty or damaged file. An `error:` line gives the reason. Nothing was
learned about that file, so it is not a `no`, and the run exits 1.

The opening sentence of the report is the limit of the verdict: it is the
metadata those apps document, not a guess about a pixel classifier. Other
platforms are not given a verdict. How those platforms describe their own
labels, and which edit in which program writes the note, is in
`references/social-ai-labels.md`.

## Options

```
image-metadata.sh <file> [--detail small|full]
image-metadata.sh <folder> [--recursive] [--detail small|full]
                  [--report md --report-dir <dir> [--report-detail small|full]]
```

`--detail` is `full` when it is not given. `--report-detail` is refused
without `--report`.

`--recursive` reads subfolders and skips dot folders inside the source. The
source itself is read whatever its name. It is refused for a single file, as
is `--report`. Image types read from a folder are JPEG, PNG,
TIFF, HEIC, HEIF, WebP, AVIF and DNG. A single file is whatever `exiftool` can
read.

A sidecar is found under either spelling of its extension, `.xmp` or `.XMP`,
beside the image as `<name>.xmp` or `<name>.<ext>.xmp`.

The script looks for `exiftool` each time it starts. When it is missing the
run prints the install command for this system and exits 3. `preflight.sh`
prints the same check by itself, for someone who asks whether a machine is
ready.

Exit codes: 0 done, 1 a file could not be read or there was no image, 2 usage,
3 `exiftool` is missing.
