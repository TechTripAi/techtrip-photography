# Changelog

All notable changes to `techtrip-photography` are documented here.
Format loosely follows [Keep a Changelog](https://keepachangelog.com/).

## [0.2.2] - 2026-12-18

### Fixed
- **`image-transform-tools`, `image-metadata` and `ai-attribution-remover` now load in
  GitHub Copilot CLI.**
  Their frontmatter carried `argument-hint`, a Claude Code key that is not part of Agent Skills.
  Copilot CLI 1.0.128 refuses to load a skill with such a key and still reports the plugin
  as installed, so only the tour was usable there. The key is removed; what each skill takes
  as an argument is in its description. Nothing else about the skills changed.

### Changed
- **The README has one short "Install and update" section, linked from the top of the page.**
  It gives the Claude Code commands, a table of install commands for GitHub Copilot CLI,
  Codex, Grok Build and the `npx skills` route for Gemini CLI and other tools, and a link
  to the catalog's install reference for updating and uninstalling. It replaces the
  separate "Install", "Other AI tools" and "Updating" sections. `image-metadata`
  was run in Codex, Grok Build and Copilot CLI from an installed copy of the plugin, and
  each ran the skill's own script and gave the same report.
- **`scripts/check.sh` fails on any frontmatter key outside Agent Skills** (`name`,
  `description`, `license`, `compatibility`, `metadata`, `allowed-tools`), and runs the
  Agent Skills reference validator on the skill files as shipped. It used to strip
  `argument-hint` before validating, which is how the Copilot CLI failure went unseen.
  `docs/conventions.md`, `AGENTS.md` and `CLAUDE.md` state the rule.
- The tour, `photo-expert`, points at the new README section for the other tools.

## [0.2.1] - 2026-11-30

### Added
- **`image-metadata`**, a skill that reads the metadata set on one image or a folder and
  says whether Facebook or Instagram would flag each image from that metadata. A file is
  printed on screen and nothing is written. A folder is printed on screen, and a markdown
  file is written only when asked, into a directory you name. Unset fields, binary blobs
  and Camera Raw mask strokes are left out. A sidecar is shown under its own heading and
  is not part of the Facebook or Instagram verdict. Originals are never changed. The
  verdict is `yes` only for a statement of generative AI, the three source types the
  IPTC and C2PA standards class that way. `algorithmicMedia`, `algorithmicallyEnhanced`
  and a Content Credentials record that only names Topaz are printed as `unconfirmed`,
  because nothing published ties them to a Facebook or Instagram label. A file that
  cannot be read is `unknown`. The report comes in two sizes. Small is the verdict and
  the fields under five headings, ai, copyright, camera, shot and location, with one
  line naming the headings that have nothing set. Full is every set field. The markdown
  file can be a different size from the screen.
- **A plain-language account of platform AI labels**,
  `skills/image-metadata/references/social-ai-labels.md`. It explains the two notes a
  file can carry, what the major platforms have said they read, and which edits in
  Firefly, Photoshop, Lightroom, Topaz Photo, Topaz Gigapixel and DxO write a note.

### Changed
- **The marks to clear are ticked in a window, on every run.** `pick-marks.sh` scans the
  source and opens a window with one checkbox for each class the scan found and the
  remover clears, with the number of files. Nothing is ticked to begin with. It prints
  the ticked classes for `--only`. The window belongs to the operating system, so the
  choice is asked the same way in every AI tool and no longer depends on how an agent
  words a question. Where no window can be opened it prints the offered classes and
  exits 5, and the answer is typed.
- **A write with no `--only` is refused.** Before, leaving it out cleared every class.
  Now the script writes nothing and exits 2, so no mark is cleared by default. To clear
  everything, name all three classes.
- **A scan ends with a `clearable:` line**, the number of files a write would copy for
  each class. It is what the window offers.
- **The platform account was checked against its sources on 1 December 2026** and
  corrected. Meta now calls the label "AI content" and, for a photo that was only
  edited, puts it in the post's Options menu. From Lightroom Classic 15.5.1 a Generative
  Remove export always carries Content Credentials, whatever the export option says.
  The "15 of 105" figure is credited to Indicator. Topaz Photo 1.8.2 exports were read:
  they hold the generative IPTC digital source type for Denoise as well as for Super
  Focus, and no Content Credentials. Sources were added for each of these.
- **`ai-attribution-remover` and `image-metadata` share one set of rules** for what a
  mark is, `lib/classify.awk`, so a file cannot be a mark in one and clean in the other.
- **A scan prints a sixth count, `unread`**, for a file that could not be read, and exits
  1 when there is one. A strip run reports the same file as `failed`. Before, such a
  file was counted as clean.
- **The missing-`exiftool` message names the command for the system it is on**, not
  Homebrew everywhere.
- **No skill checks the machine before every run.** Each script already looks for its
  tools when it starts, and `list.sh` now does too, so a missing tool is reported before
  the checkbox window opens. `preflight.sh` is for someone who asks whether a machine is
  ready.

### Fixed
- **`ai-attribution-remover` stopped with no output on a byte that is not valid UTF-8**,
  such as a Latin-1 copyright sign in an EXIF field. One such file ended the run for a
  whole folder.
- **`--recursive` found nothing in a folder whose own name starts with a dot.**
- **Content Credentials that hold their AI statement in a JSON assertion were missed**,
  as was a field whose name has a hyphen in it.
- **Lightroom's Firefly fill note was not seen in current exports.** Lightroom Classic
  15.5.1 writes it as `RemoveAreasFill_method`; only the older `RetouchAreas` name was
  read.
- **A word in a title was taken for the tool.** A capture record titled
  `firefly at dusk.jpg` was reported as AI attribution. A tool name now counts only in
  a field that says what made or changed the picture.

## [0.2.0] - 2026-11-28

### Added
- **`ai-attribution-remover`**, a skill that writes a new copy of one image or a folder
  only when Photoshop, Lightroom or Topaz Photo left AI attribution in it. A file with
  no such mark is left alone and nothing is written. Originals and sidecars are never
  modified, and an existing file is never replaced; a taken name gets the next free one.
  Camera data, caption, copyright and the photographer credit stay. An Adobe Content
  Credentials cloud copy and a Topaz watermark in the pixels are outside what it removes.
- **A scan mode** on `ai-attribution-remover`. It runs before any destination is chosen
  and writes no image. The report counts a Content Credentials record, an IPTC digital
  source type (naming the value), a mark the remover would clear that Facebook does not
  read, and a Firefly retouch note that is left in place. A file with no mark is a count.
- **One choice of what to clear**, asked once for a file or a folder, not again per file.
  The choice is Content Credentials, a generative IPTC digital source type, or the tool
  history Facebook does not read. A file that has none of the ticked classes is left
  with no new file. The Firefly retouch note is not a choice.

## [0.1.0] - 2026-11-22

First version.

### Added
- **`image-transform-tools`**, the skill for image transformations. It settles the source
  and destination folders, checks the tools, converts a whole folder or the files ticked
  in a checkbox list, offers a dry run, and reports how each file went.
- **Recipe: HEIC or HEIF to TIFF with no further loss** (`heic-to-tiff.sh`). Decodes with
  macOS's own decoder, writes LZW-compressed TIFF in strips at the source's bit depth with
  its colour profile, and copies capture metadata across unrounded. `--compression none`
  writes it uncompressed.
- **Verification**, on by default: each output is decoded and compared with its source
  pixel for pixel before it is given its name; its compression and capture metadata are
  checked too. A file whose pixels differ is not kept.
- **Safety rules, enforced by the scripts and checked by the tests:** a source is never
  changed, moved or deleted; an existing file is never replaced; two sources that would
  produce the same output name are both skipped; only temp files the run created are
  removed.
- `preflight.sh` reports each required tool as present or missing with its install command,
  and installs nothing. `list.sh` numbers the source files, sorted by name, with size, pixels,
  bit depth, colour profile and status.
- `pick.sh` opens a window with one checkbox per source file and returns the ticked ones.
  It is a macOS window, so it works from any AI tool; where none can be opened the skill
  falls back to the numbered list.
- The skill asks its questions before anything opens or is written, on every run:
  destination, whole folder or individual files, subfolders, a report.
- `--recursive` reads subfolders too and mirrors them in the destination.
- `--progress-window` shows a small self-closing window with a progress bar, the count,
  the time left and a Stop button. The skill always uses it.
- Stopping: the Stop button, `stop.sh` or Ctrl-C ends a run early, keeps what is done and
  leaves nothing half-written.
- Progress: every file's line has a counter and the time left; in a terminal a bar is
  drawn; `--progress-file` keeps a status file that `status.sh` reads, and the skill runs
  large batches in the background and reports from it. An interrupted run carries on when
  the same command is run again.
- Reports: `--report md` or `--report csv` writes one row per file. A report never replaces
  an earlier one.
- **`photo-expert`**, the tour: a menu that teaches the above and hands over the prompts to
  type.
- `references/heic-to-tiff.md` and `references/report-format.md`,
  `tests/heic-to-tiff.sh`, `docs/decisions/ADR-001`.
