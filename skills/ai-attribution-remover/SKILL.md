---
name: ai-attribution-remover
description: "Scan one image or a folder for AI attribution before anything is written, and write a new copy only when asked and only when Photoshop, Lightroom or Topaz Photo left a mark. The scan counts a Content Credentials record, an IPTC digital source type, a mark Facebook does not read, and a Firefly retouch note that stays. A file with no mark is a count, not a new file. You choose once, for the whole file or folder, which of the removable marks to clear. Never changes or deletes an original and never replaces an existing file. Use it to scan for content credentials, or to strip the AI label from a file or a folder. Triggers on: scan for content credentials, does this have an AI label, check these photos before I strip, strip the AI label, remove content credentials, this says edited with generative AI."
compatibility: "Requires bash and exiftool. macOS, Linux, or Windows through Git Bash; the checkbox window for choosing marks is macOS only. scripts/preflight.sh reports what is missing and how to install it."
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

## 1. No tool check of your own

Do not check the machine before a run. The script looks for `exiftool` itself each time
it starts, a scan included, so a separate check is one more step for nothing.

- Exit 3 from the script: `exiftool` is missing. Show the install command it printed,
  which is the one for this system, and stop. Do not install anything yourself.

Run `bash <scripts>/preflight.sh` only when they ask whether this machine is ready.

## 2. Scan first, every run

Ask for the source, and for subfolders only when the source has them. The folder you
were started in is a proposal to confirm, not an answer. Do not ask where copies should
go. A scan has no destination.

```
bash <scripts>/ai-attribution-remover.sh --scan "<source>" [--recursive]
```

Show the six counts first, then the lines for files that have a mark, then the
`clearable:` line, which counts the files a write would copy for each class. A file with no
mark is the clean count and is not named. `unread` is a file that could not be read. It
is named with the reason, it is not clean, and the scan exits 1 when there is one. What each class means is in
`references/ai-attribution-remover.md`. Use those words. If they only wanted to know,
stop. Nothing has been written.

## 3. Ask once before writing

Only when they want copies, and when the `clearable:` line is not all zeros. If it is,
say that no file carries a mark the remover clears, and stop.

One message for the whole run, whether the source is one file or a folder. If your tool
has a form for asking several questions at once, use it.

1. **Destination.** For a file, default to a sibling named `<name>-clean.<ext>`. For a
   folder, default to a sibling folder named `<name>-clean`, with the same relative
   names inside it.
2. **A report file.** Default: none. Markdown or CSV.

Where the proposed answers come from: what the user said in this request first, then the
defaults above. An answer from an earlier run is not carried over silently. You may offer
it marked as such ("same as last time: ..."), and it still needs their yes. A reply that
answers something else is not a yes to these. The destination you propose must not be
the source path.

## 4. The marks are ticked in a window, every run

Which marks to clear is not one of your questions. The user ticks them in a window, the
same window on every run and in every tool, so the choice never depends on how you
phrased it. Tell them a window is about to open on their screen, then run

```
bash <scripts>/pick-marks.sh "<source>" [--recursive]
```

It offers one checkbox for each class the scan found and the remover clears, with the
number of files, and nothing is ticked to begin with. One choice covers every file in
the run. The call does not return while the window is open, so give it a long timeout if
your tool lets you set one, and do not run anything else meanwhile.

- Exit 0: it printed the ticked classes, such as `c2pa,iptc`. Pass that line to `--only`
  exactly as printed.
- Exit 6: they cancelled or ticked nothing. Write nothing; ask what they would like.
- Exit 1: no file carries a mark the remover clears. Say so and stop.
- Exit 5: no window can be opened here. It printed the offered classes, one per line.
  Show those lines as they are and ask which to clear.

Run it every time copies are wanted, including a second run in the same conversation and
when the user already named the marks in their request: say the window will ask, and let
them tick. Do not choose the classes yourself, do not carry them over from an earlier
run, and do not ask for them in the chat in place of the window. The typed answer is for
exit 5, or when the user asks to type: then run it with `--list`, which prints the same
lines and opens nothing.

What each class clears is in `references/ai-attribution-remover.md`. The Firefly retouch
note is not a choice.

When you have the classes, say back in one line what you are about to do: which classes,
where the copies go, and that a file with none of those classes gets no new file. Then
carry on.

## 5. Dry run when it is worth showing

Run `bash <scripts>/ai-attribution-remover.sh "<source>" "<dest>" --dry-run --only <classes>`
(add `--recursive` when they included subfolders) before a real run when the batch is
large or they asked what would happen. `<classes>` is the ticked set, comma-separated:
`c2pa`, `iptc`, `history`, as `pick-marks.sh` printed it. It writes nothing. `would-strip` is a file that would get a
new copy; `skipped-clean` is a file that has none of the ticked classes. Show those
names. A dry run is optional when they have already said to do a handful of files.

## 6. Run

```
bash <scripts>/ai-attribution-remover.sh "<source>" "<dest>" --only <classes> [--recursive] [--report md|csv]
```

`<classes>` is the line `pick-marks.sh` printed. Pass only the classes they ticked. The
script refuses a write that has no `--only` (exit 2, nothing written); when that happens
the window was skipped, so go back to step 4. Do not make up a list to get past it.
A file destination is the new file's path. A folder destination receives
`<name>-clean.<ext>` for a single source file, or the same relative names when the
source is a folder. Do not pass the source path as the destination.

## 7. Tell them how it went

Use the script's lines. `stripped` names the new file. `skipped-clean` means that file
had no AI attribution and nothing was written. `failed` names the reason, which includes
a source that could not be read. Do not describe
a run with a failure as fully done. Say that originals and sidecars were not changed.
If they wanted a clean file redone, the next run uses the next free name and leaves the
earlier copy where it is.
