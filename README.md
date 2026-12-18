# techtrip-photography

<p align="center">
  <img src="img/FellowshipOfTheAgents-Photography.png" alt="techtrip-photography: non-destructive image tools for photographers, from TechTrip AI" width="100%" />
</p>

**[Install and update](#install-and-update):** [Claude Code](#claude-code) · [GitHub Copilot CLI](#github-copilot-cli) · [Codex](#codex) · [Grok Build](#grok-build) · [Gemini CLI and other tools](#gemini-cli-and-other-tools)

> **HEIC to TIFF is macOS only.** That conversion uses the decoder built into macOS. On
> Linux and Windows it installs and reports that the conversion is not supported there yet.
> Reading metadata and stripping AI attribution need `exiftool` and run wherever `exiftool` runs.

> **Status: under test (version 0.2.2).** It works and is installable, but expect rough
> edges and changes while it is being tried on real photographs. Reports of anything that
> goes wrong are welcome as issues on this repository.

**TechTrip AI's photography skills, one plugin for the whole domain.** The skills are safe
to point at a folder of irreplaceable photographs: they read your originals, write new
files, and never change, delete or replace anything. One turns HEIC photos into TIFF files
with no further loss. One reads the metadata that is set and says whether Facebook or
Instagram would flag a file. One writes a new copy only when Photoshop, Lightroom or
Topaz Photo left AI attribution in a file. Why that mark should come off is in
[Why the label comes off](#why-the-label-comes-off). It is installed from the
[TechTrip-AI-plugins](https://github.com/TechTripAi/TechTrip-AI-plugins) catalog.

| Skill | Feature                                                                                                                                    |
|---|--------------------------------------------------------------------------------------------------------------------------------------------|
| `image-transform-tools` | HEIC or HEIF to TIFF with exactly the pixels the original decodes to. An HDR gain map, depth data and a Live Photo's video are not carried |
| `image-metadata` | Reports the metadata that is set on a folder or an individual image. Will also say whether Facebook or Instagram would flag an image as AI |
| `ai-attribution-remover` | Scan for AI attribution markers in your files, then clear the marks you choose                                                             |
| `photo-expert` | A skill driven tour of how to use these tools and ask questions                                                                            |

## Install and update

The plugin is installed from the
[TechTrip-AI-plugins](https://github.com/TechTripAi/TechTrip-AI-plugins) catalog in Claude
Code, GitHub Copilot CLI, Codex and Grok Build, and with the skills CLI in Gemini CLI and
other tools. Install it by one route per tool: Copilot CLI, Codex, Grok Build and Gemini
CLI all read the shared `~/.agents/skills` folder as well as their own plugins, so a
second copy there leaves the bare skill name pointing at whichever loaded first.

### Claude Code

Type this in Claude Code:

```
/plugin marketplace add TechTripAi/TechTrip-AI-plugins
/plugin install techtrip-photography@TechTrip-AI-plugins
/techtrip-photography:photo-expert
```

The first line registers the TechTrip catalog, the second installs the plugin, the third
starts its tour.

To update:

```
/plugin marketplace update TechTrip-AI-plugins
/plugin update techtrip-photography@TechTrip-AI-plugins
```

Then run `/reload-plugins` or start a new session. To remove it:
`/plugin uninstall techtrip-photography@TechTrip-AI-plugins`.

### GitHub Copilot CLI

Type these in a terminal:

```
copilot plugin marketplace add TechTripAi/TechTrip-AI-plugins
copilot plugin install techtrip-photography@TechTrip-AI-plugins
```

To update:

```
copilot plugin marketplace update TechTrip-AI-plugins
copilot plugin update techtrip-photography
```

Copilot CLI refreshes a catalog you added yourself only when you run those commands,
unless you set `autoUpdate: true` on the catalog's entry in your Copilot user settings. To
remove it: `copilot plugin uninstall techtrip-photography`.

### Codex

Type these in a terminal:

```
codex plugin marketplace add TechTripAi/TechTrip-AI-plugins
codex plugin add techtrip-photography@TechTrip-AI-plugins
```

To update, refresh the catalog and run the add command again. Codex has no separate
update command; adding a plugin that is already installed installs the version the
catalog now lists.

```
codex plugin marketplace upgrade TechTrip-AI-plugins
codex plugin add techtrip-photography@TechTrip-AI-plugins
```

To remove it: `codex plugin remove techtrip-photography@TechTrip-AI-plugins`.

### Grok Build

Type these in a terminal:

```
grok plugin marketplace add TechTripAi/TechTrip-AI-plugins
grok plugin install techtrip-photography --trust
```

`--trust` lets the skills load; without it Grok Build shows what it would install and
stops. To update:

```
grok plugin marketplace update TechTrip-AI-plugins
grok plugin update techtrip-photography
```

To remove it: `grok plugin uninstall techtrip-photography`.

Grok Build also loads the plugins Claude Code has installed on the same machine. If this
plugin is already installed in Claude Code, it is already in Grok Build; do not install it
again.

### Gemini CLI and other tools

The four folders under `skills/` are plain Agent Skills, and each worker skill carries
its own scripts and references, so it works in any tool that reads a skills folder. One
command installs them for Gemini CLI, Cursor and other tools. Type it in a terminal; it
needs Node.js:

```
npx skills add TechTripAi/techtrip-photography -g
```

It asks which tools to install for. `-g` installs for your user account, into
`~/.agents/skills`; leave it off to install into the current project only. To update:
`npx skills update -g`. To remove: `npx skills remove -g`.

Gemini CLI can also install from the repository itself, into `~/.gemini/skills`, which no
other tool reads:

```
gemini skills install https://github.com/TechTripAi/techtrip-photography.git --path skills
```

Add `--scope workspace` to install into the current project only. Requires Gemini CLI
0.68.0 or later. To update, run the same command again.

Gemini CLI uses its own authentication, which this plugin does not configure. Set it up
with a Gemini API key on a project that has billing enabled. See
[Google's API key instructions](https://ai.google.dev/gemini-api/docs/api-key).

### Command-line tools the skills need

The skills require third party command-line tools. Install those in a terminal:

```
brew install exiftool
brew install libtiff
```

Those two lines are for macOS with Homebrew. On Linux, install `exiftool` with the
system's package manager: `sudo apt-get install libimage-exiftool-perl` on Debian and
Ubuntu, `sudo dnf install perl-Image-ExifTool` on Fedora. On Windows,
`winget install OliverBetz.ExifTool`. A skill that finds `exiftool` missing prints the
line for the system it is on.

`exiftool` is required on every system. `libtiff` supplies `tiffcp` and `tiffinfo` for
HEIC to TIFF transformations, which also needs `sips`. `sips` is part of macOS. What each one is for is
in [Requirements](#requirements).

## Requirements

These are command-line tools. The install commands are in
[Command-line tools the skills need](#command-line-tools-the-skills-need). The skills
check for them before they run and print the install command when one is missing.

- **macOS, for HEIC to TIFF.** That conversion decodes with `sips`, which is part of macOS,
  so the result matches what Apple Photos and Preview show. It also needs `tiffcp` and
  `tiffinfo` from `libtiff`.
- **`exiftool`.** The HEIC conversion uses it to copy capture data. Reading metadata and
  stripping AI attribution need it on any system.

## How it works

You say which folder to work on. The skill asks its questions up front, all at once, every
time: where the results go, the whole folder or individual files, whether to include
subfolders, and whether you want a report. What you already said is filled in for you to
confirm; answers from an earlier run are never reused without asking. Nothing opens on your
screen and nothing is written until you have answered. It then checks that
the tools it needs are installed, shows you what will happen when the batch is large or the
destination is not empty, converts, checks every new file against its original, and tells
you how each file went.

**HEIC to TIFF.** iPhone photos and other HEIC or HEIF files become TIFF files that hold
exactly the pixels the original decodes to. Capture date, location, camera, lens and
exposure data are carried across, and so is the colour profile. Compression is LZW, which is
lossless. This is for editors that handle HEIC badly, where a picture looks right and then
looks different when it is reopened or passed to another program.

**A whole folder, or the files you tick.** Convert everything in a folder, or ask to
choose: a window opens listing the files sorted by name, each with a checkbox, and only the
ones you tick are converted. Where no window can be opened, you get a numbered list and
answer with numbers such as `1-5, 9`.

**Subfolders if you want them.** By default only the folder you name is read. Include its
subfolders and each TIFF goes in the same subfolder of the destination.

**Every output is verified.** Each new TIFF is decoded and compared with its original,
pixel for pixel, before it is given its name. A file that does not match is not kept.

**Progress you can see, and a Stop button.** A small window shows a progress bar, how many
photos are done and about how long is left, and closes itself at the end. Stop ends the
run early and keeps everything already converted; so does Ctrl-C in a terminal. Where no
window can be opened, the skill works quietly and reports when it is done. Every file's line in the output
carries the same counter, and in a terminal you get a bar there too. A run that is cut off carries
on where it stopped when you ask again, because finished photos are skipped.

**A dry run on request.** It says what would be converted, what would be skipped and why,
and writes nothing.

**A report if you want one.** A Markdown or CSV file with one row per photo: what was
written, sizes, dimensions, colour profile and the result.

You talk in plain words:

- "convert the HEIC files in ~/Pictures/export to TIFF"
- "show me the HEIC files in this folder and let me tick which to convert"
- "what would be converted? don't convert yet"
- "convert that folder and write a report"
- "check that I have the tools to convert HEIC files"
- "why do my HEIC edits look different when I reopen them?"

## What it will never do

- Change, rename, move or delete an original.
- Replace a file that already exists. If a TIFF of that name is there, that photo is
  skipped and reported. If a strip's chosen name is taken, the next free name is used
  (`-2`, `-3`, ...) and the earlier file stays.
- Pick a winner when two originals would become the same file. Both are skipped and
  reported.
- Remove anything except temporary files it created during the run.
- Install software, or send anything off your machine.

The scripts enforce these, and the tests check them.

## What a TIFF does not carry

A HEIC is already compressed when the camera writes it; converting adds no further loss and
cannot restore what the camera discarded. A phone HEIC also holds extras that a TIFF cannot:
the HDR gain map, depth data for portrait effects and, for a Live Photo, a video beside it.
The TIFF is the standard image without those. Your HEIC keeps them and stays where it was.
A TIFF is typically eight to ten times the size of its HEIC.

## Why the label comes off

Denoise, colour correction and focus fixes are ordinary finishing. Compute is part of
making a photograph, and it is already in the camera. Canon processing uses algorithms
for lens-distortion correction, noise and similar fixes, and that work carries no AI
attribution. Doing the same kind of work afterwards on the desktop, in Photoshop,
Lightroom or Topaz Photo, is treated as a reason to add one. That is a ridiculous reason
for the mark. `ai-attribution-remover` writes a new copy with it removed. A file with no
such mark is left as it is.

How a platform decides to add that label, in plain language, is in
[How a platform adds an AI label](skills/image-metadata/references/social-ai-labels.md).
It explains the two notes a file can carry, what Facebook, Instagram, Threads, TikTok,
YouTube, Pinterest, LinkedIn and X have actually said, and which actions in Firefly,
Photoshop, Lightroom, Topaz Photo, Topaz Gigapixel and DxO write a note.

## Skills included

- **`image-transform-tools`**: the HEIC to TIFF conversion above. Works out the folders and
  whether you want the whole folder or a selection, checks the tools, converts, verifies
  and reports. Try "convert the HEIC files in this folder to TIFF", or `/image-transform-tools`.
- **`image-metadata`**: the metadata that is set on one file or a folder, and whether
  Facebook or Instagram would flag each image from that metadata. A file is on screen
  only. A folder is on screen, and a markdown file is written only when you ask. A small
  report is the verdict with the AI, copyright, camera, shot and location fields, and a
  full report is every set field. Try "show me the exif on this photo", or
  `/image-metadata`.
- **`ai-attribution-remover`**: a scan of one file or a folder, then a new copy only when
  you ask and only for the marks you tick once for that whole run. The scan counts
  Content Credentials, an IPTC digital source type, other marks, and a Firefly retouch
  note. The marks are ticked in a window with a checkbox for each kind the scan found,
  the same window in every AI tool, and nothing is cleared that was not ticked. A file
  with none of the ticked marks gets no new file. Try "scan this folder for
  content credentials", or `/ai-attribution-remover`.
- **`photo-expert`**: a menu-style tour that hands you the prompts to type and never runs
  anything. Try "give me the photo tour", or `/techtrip-photography:photo-expert`.

## What it writes

Only the files you ask for. A conversion writes one `.tif` per photo in the destination
folder you name and, when you ask for one, a report file. A metadata look writes nothing
for one file. For a folder it writes a markdown file only when you ask, in the directory
you name, and it writes no image. A strip writes a new image only
for a file that carries AI attribution, under a name that is not the original, and a
report when you ask for one. While a file is being written it has a temporary name
starting with `.image-transform` or `.ai-attribution` in the destination folder; that is
renamed or removed before the run ends. Scratch files go in the system temp folder and are
removed at the end of the run. Nothing is written to the source folder unless you name it
as the destination, and even then a strip will not use the original's own path. Nothing
leaves your machine.

## Developing

To work on the plugin, register a clone as its own marketplace. It then loads in place:
edits apply at the next session start or after `/reload-plugins`, with no version bump. Do
not keep this and the catalog install side by side.

```
git clone https://github.com/TechTripAi/techtrip-photography.git
claude plugin marketplace add /path/to/techtrip-photography
claude plugin install techtrip-photography@techtrip-photography
```

```
bash scripts/check.sh      # syntax, frontmatter, versions, safety rules, tests
claude plugin validate .   # Claude Code's own manifest check
```

To try a clone in another tool, link its skill folders in place of the `npx` install:
`gemini skills link /path/to/techtrip-photography/skills` for Gemini CLI (0.68.0 or later),
or symlink each folder under `skills/` into the shared skills directory,
`~/.agents/skills/`.

Maintainer conventions, including how to add a transformation, are in `docs/conventions.md`;
decisions about this repository are in `docs/decisions/`.

## No warranty

Provided as is. Keep a backup of photographs that matter, whatever tool you use on them.

## License

FSL-1.1-MIT (`LICENSE.md`): source-available, converts to MIT two years after each release.
Copyright 2026 Terry Trippany (Try AI Solutions).
