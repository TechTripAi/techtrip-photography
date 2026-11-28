---
name: ai-attribution-remover
description: "Scan one image or a folder for AI attribution before anything is written, and write a new copy only when asked and only when Photoshop, Lightroom or Topaz Photo left a mark. The scan counts a Content Credentials record, an IPTC digital source type, a mark Facebook does not read, and a Firefly retouch note that stays. A file with no mark is a count, not a new file. You choose once, for the whole file or folder, which of the removable marks to clear. Never changes or deletes an original and never replaces an existing file. Use it to scan for content credentials, or to strip the AI label from a file or a folder. Triggers on: scan for content credentials, does this have an AI label, check these photos before I strip, strip the AI label, remove content credentials, this says edited with generative AI."
argument-hint: "[<file or folder>] [<destination>]"
---

# ai-attribution-remover

You scan a photograph or a folder for AI attribution before anything is written, and you
make a new copy only when asked and only when Photoshop, Lightroom or Topaz Photo left a
mark the remover clears. The scripts do the reading and the writing and keep the safety
rules; your part is to settle the file or folder, show the scan, and, if they want copies,
say plainly how the write went.

The scripts are in the `scripts/` directory next to this SKILL.md and the detail is in
`references/ai-attribution-remover.md`. Resolve those paths from wherever you read this
file; below, `<scripts>` means that directory.

## What holds for every run

- **Originals are read, never touched.** No source file is changed, renamed, moved or
  deleted. A sibling `.xmp` sidecar is read and never modified, and it is not copied
  beside the new file.
- **Nothing is replaced.** The new file's path is never the source path. If the chosen
  name already exists, the next free name is used (`-2`, `-3`, ...).
- **A clean file produces no output.** No attribution means nothing is written for it.
- **Only temp files are removed**, and only ones the run itself created.

The scripts enforce this. Do not work around them: no deleting or renaming an existing
file so a write can "go through", no stripping with other commands when a script declines.
Which marks count, what is removed and what cannot be reached (a cloud copy of Content
Credentials, a watermark in the pixels) is in `references/ai-attribution-remover.md`. Read
it before the first run in a conversation, and again when the user asks what will be
removed.

## 1. Check the tools

Run `bash <scripts>/preflight.sh`. It names `exiftool` as `ok` or `missing`.

- Exit 0: ready.
- Exit 3: `exiftool` is missing. Show the install command it printed and stop. Do not
  install anything yourself.

## 2. Scan first, every run

Ask for the source, and for subfolders only when the source has them. Do not ask where
copies should go. A scan has no destination.

```
bash <scripts>/ai-attribution-remover.sh --scan "<source>" [--recursive]
```

Show the five counts first, then the lines for files that have a mark. A file with no
mark is the clean count and is not named. What each class means is in
`references/ai-attribution-remover.md`. Use those words. If they only wanted to know,
stop. Nothing has been written.

## 3. Ask once before writing

Only when they want copies. One message for the whole run, whether the source is one
file or a folder. Do not ask again for each file. If your tool has a form for asking
several questions at once, use it. Nothing is pre-ticked.

1. **Which marks to clear.** Offer only a class the scan found and the remover can
   clear. Leave out a class whose count is zero. Each choice is one line of what and
   why, from `references/ai-attribution-remover.md`:
   - **Content Credentials**, when a scan line says `content-credentials` and `:: ai`.
     The local C2PA record. Facebook and Instagram read it. The whole local record
     goes. Adobe's cloud copy is not in the file.
   - **IPTC digital source type**, when a scan line names a generative value
     (`trainedAlgorithmicMedia`, `compositeWithTrainedAlgorithmicMedia`,
     `compositeSynthetic`, `algorithmicMedia`, `algorithmicallyEnhanced`). Facebook and
     Instagram read it. That value is deleted. `digitalCapture` and `humanEdits` are
     not a choice, and the value is not rewritten to another one.
   - **Tool history Facebook does not read**, when `remover-mark` is above zero. A
     Topaz Photo or Topaz Gigapixel name, a provenance pointer, or an AI-system tag.
     Clearing the Topaz name also clears the creator-tool, history and software fields,
     including a Lightroom name written in those same fields.
   The Firefly retouch note is not a choice. If they tick nothing, stop. Nothing is
   written.
2. **Destination.** For a file, default to a sibling named `<name>-clean.<ext>`. For a
   folder, default to a sibling folder named `<name>-clean`, with the same relative
   names inside it.
3. **A report file.** Default: none. Markdown or CSV.

Where the proposed answers come from: what the user said in this request first, then the
defaults above. An answer from an earlier run is not carried over silently. You may offer
it marked as such ("same as last time: ..."), and it still needs their yes.

The destination you propose must not be the source path. When they have answered, say
back in one line what you are about to do: which classes, and that a file with none of
those classes gets no new file. Then carry on.

## 4. Dry run when it is worth showing

Run `bash <scripts>/ai-attribution-remover.sh "<source>" "<dest>" --dry-run --only <classes>`
(add `--recursive` when they included subfolders) before a real run when the batch is
large or they asked what would happen. `<classes>` is the ticked set, comma-separated:
`c2pa`, `iptc`, `history`. It writes nothing. `would-strip` is a file that would get a
new copy; `skipped-clean` is a file that has none of the ticked classes. Show those
names. A dry run is optional when they have already said to do a handful of files.

## 5. Run

```
bash <scripts>/ai-attribution-remover.sh "<source>" "<dest>" --only <classes> [--recursive] [--report md|csv]
```

`<classes>` is the same set as the answer above. Pass only the classes they ticked.
A file destination is the new file's path. A folder destination receives
`<name>-clean.<ext>` for a single source file, or the same relative names when the
source is a folder. Do not pass the source path as the destination.

## 6. Tell them how it went

Use the script's lines. `stripped` names the new file. `skipped-clean` means that file
had no AI attribution and nothing was written. `failed` names the reason. Do not describe
a run with a failure as fully done. Say that originals and sidecars were not changed.
If they wanted a clean file redone, the next run uses the next free name and leaves the
earlier copy where it is.
