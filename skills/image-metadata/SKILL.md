---
name: image-metadata
description: "Read the metadata that is set on one image or a folder, and say whether Facebook or Instagram would flag it from that metadata. A small report is that verdict with the AI, copyright, camera, shot and location fields. A full report is every set field. A file is printed on screen and nothing is written. A folder is printed on screen, and a markdown file is written only when you ask. Unset fields are left out. Never changes or deletes an original. Use it to show the exif, to report metadata for a folder, or to ask whether Facebook or Instagram would flag a photo. Triggers on: show me the exif, what's in this photo, metadata for this folder, will Facebook flag this, will Instagram flag this."
compatibility: "Requires bash and exiftool. macOS, Linux, or Windows through Git Bash. scripts/preflight.sh reports what is missing and how to install it."
---

# image-metadata

You read the metadata that is set on a photograph or a folder, and you say
whether Facebook or Instagram would flag each image from that metadata. The
script does the reading. You settle the source, run it, and show what it
printed. You do not clear a mark. That is `ai-attribution-remover`.

The scripts are in the `scripts/` directory next to this SKILL.md and the
detail is in `references/image-metadata.md`. Resolve those paths from wherever
you read this file; below, `<scripts>` means that directory.

## What holds for every run

- **Originals are read, never touched.** No source file and no sidecar is
  changed, renamed, moved or deleted.
- **A single file is printed on screen.** Nothing is written for it.
- **A folder is printed on screen.** A markdown file is written only when they
  ask, into a directory they name.
- **Unset fields are left out.**
- **Two sizes.** Small is the verdict and the fields most people ask about. Full is
  every set field. The size they chose is the size you show.
- **A file that cannot be read is `unknown`.** It is never reported as `no`.

The script enforces this. Which marks make Facebook or Instagram flag a file
is in `references/image-metadata.md`. Read it before the first run in a
conversation. When they ask how a platform decides to add an AI label, or which
edit in Lightroom, Photoshop, Firefly, Topaz or DxO writes the note, read
`references/social-ai-labels.md` and answer from it. Do not restate it.

## 1. No tool check of your own

Do not check the machine before a run. The script looks for `exiftool` itself
each time it starts, so a separate check is one more step for nothing.

- Exit 3 from the script: `exiftool` is missing. Show the install command it
  printed, which is the one for this system, and stop. Do not install anything
  yourself.

Run `bash <scripts>/preflight.sh` only when they ask whether this machine is
ready.

## 2. Ask once

One message, then wait. If your tool has a form for asking several questions
at once, use it. Leave out a question they have already answered.

1. **Source.** One file, or a folder. No default.
2. **Size on screen.** Small or full. Small is the verdict, then the fields
   under five headings: ai, copyright, camera, shot and location. Full is
   every set field, which is a few hundred lines for one photograph. Default:
   small.
3. **Subfolders.** Only when the source is a folder and it has subfolders.
   Default off.
4. **A markdown file.** Only when the source is a folder. Default: none. When
   they want one, ask which directory it goes in and which size it holds.
   Default for the file: full. Do not offer a file for a single source file.

When they have already named one file and what they said settles the size,
there is nothing to ask. Go to step 3. "Show me the exif" or "all the
metadata" is full. "Will Facebook flag this" is small. When the size is not
settled, ask that one question.

Do not ask for an image destination, and do not offer to strip.

## 3. Run

A file:

```
bash <scripts>/image-metadata.sh "<file>" --detail small|full
```

A folder:

```
bash <scripts>/image-metadata.sh "<folder>" --detail small|full [--recursive] [--report md --report-dir "<dir>" --report-detail small|full]
```

`--detail` is the size on screen. `--report-detail` is the size of the
markdown file, and it can differ from the screen.

A folder is printed one file at a time, as each is read, and the last line is
the count. Exit 1 means at least one file could not be read, or the folder
held no image. The files that were read are still reported.

## 4. Tell them how it went

Show the script's text, all of it, at the size they chose. Do not cut a full
report down to the lines you think matter, and do not pad a small one. Lead
with the Facebook and Instagram line for each file, then the fields. In a
small report a `not set:` line names the headings with no field set, such as
copyright or location. Say that plainly, because a missing copyright is
something they may want to fix. A `yes` is a note Meta has said it reads,
not a promise that a label appears. A `not-a-flag` line is a mark Meta has not
said it reads. An `unconfirmed` line is a mark that nothing published ties to
a label: show it, and do not count it as a flag. `unknown` with an `error:` line is a file that could not be read:
say so, and do not call it clear. Say that originals and sidecars were not changed. If they want a
mark cleared, that is a separate request for `ai-attribution-remover`.
