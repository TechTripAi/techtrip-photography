# How a platform adds an AI label

A plain account of how the large social platforms decide to mark a photo as AI, written
for someone who has never looked at metadata. Checked 1 December 2026. A platform can
change this without notice. Where a company has published a rule, this page says so.
Where the evidence is one test, this page says that too.

`image-metadata` reads one file and says whether Facebook or Instagram would flag it
from the notes in that file. The rules that script uses are in
`references/image-metadata.md`. This page is the longer map: what the notes are, which
platforms say they read them, and which edit in which program writes them.

## A photo file is the picture plus notes

The picture is the pixels. Packed into the same file, invisibly, are notes about the
camera, the date, the copyright, and sometimes about how the file was made. Those notes
are metadata. You do not see them by looking at the photo. A program such as `exiftool`
can print the ones that are set.

Three different things get called "the AI mark". Only the first two are notes in the
file.

1. **Content Credentials.** A signed note, built to a standard called C2PA, of what made
   or changed the file: the app, the date, and sometimes a statement that a generative
   model created pixels. Content Credentials is the standard's own name for this note,
   and Adobe, Topaz and others use it. It lives inside the file. Adobe can also keep a
   copy on Adobe's servers. Removing the copy in the file leaves the server copy where
   it is. A screenshot, or a save that rebuilds the file from pixels, usually drops the
   copy that was in the file.
2. **Digital source type.** One field, from the IPTC photo standard, that says where the
   pixels came from. It can sit in the file on its own. The same words can also sit
   inside the Content Credentials note. The field's name in a metadata dump is
   `DigitalSourceType`.
3. **Something that is not a note.** Some companies hide a watermark in the pixels.
   Google's is called SynthID. Meta said in February 2024 that its own Meta AI images
   carry an invisible watermark as well as an IPTC note. You cannot see a watermark,
   and it is made to survive edits such as cropping and compression, so removing the
   notes does not remove it. Pinterest, YouTube and TikTok also say they run their own
   detector on the picture and can add a label when the file contains no note at all.
   This plugin reads the notes. It does not look for a watermark and it does not guess
   from the pixels.

A sibling `.xmp` file is a notepad beside the photo. Uploading the photo does not upload
that notepad. A label decision is about the image file that was uploaded.

## The words in the digital source type

The field holds one of a fixed set of words. The useful ones, in plain language:

| Value | What it means |
|---|---|
| `digitalCapture` | A camera or phone took it. |
| `computationalCapture` | A phone or camera built it from several frames, with processing that is not generative. Some phones write this on every photo. |
| `humanEdits` | A person edited it with tools that are not generative. |
| `trainedAlgorithmicMedia` | A trained model made the picture. Firefly's text-to-image result is this kind of file. Inside a Content Credentials note the same word can also sit on one generative step in the editing of a real photo. |
| `compositeWithTrainedAlgorithmicMedia` | A real photo, or another existing picture, changed with a generative model: pixels added, replaced, corrected or enhanced. Generative Fill, Generative Expand and a generative remove are this kind of edit. |
| `compositeSynthetic` | A mix of pieces, and at least one piece is generative AI. |
| `composite` | A mix of pieces, any of which may or may not be generative AI. |
| `algorithmicallyEnhanced` | A change by an algorithm that leaves the main content as it was, such as sharpening or noise reduction. IPTC does not put this word in the same group as a picture a model invented. |
| `algorithmicMedia` | Made by a formula, with no trained model, such as a fractal. |

The standards say which of these words mean generative AI. C2PA's July 2026 guidance
names three: `trainedAlgorithmicMedia`, `compositeWithTrainedAlgorithmicMedia` and
`compositeSynthetic`. `algorithmicallyEnhanced` and `algorithmicMedia` are outside that
group.

Meta has said it reads the "AI generated" information in the C2PA and IPTC standards. It
has not published the exact word list. This plugin's Facebook and Instagram line is
`yes` for those three words, in the digital source type field or inside a Content
Credentials note, and for a Content Credentials note that names Firefly, Adobe Remove
Object or "Uses GenAI" as what made the change. `digitalCapture` and `humanEdits` are a
`no`.

`algorithmicallyEnhanced`, `algorithmicMedia`, and a Content Credentials note that names
Topaz and holds none of the three words, are printed as `unconfirmed`. Nothing found for
this page ties any of them to a Facebook or Instagram label, and the standards do not
class the two words as generative AI. They are shown so you can see them. They do not
make the line `yes`.

## What the platforms have said

A label also appears when you tick a box yourself. The rows below are the automatic
path, the one that reads the file or the picture.

| Platform | What it has said it uses | What you see |
|---|---|---|
| Facebook, Instagram, Threads | On 6 February 2024 Meta said it would label images when it can detect the "AI generated" information in the C2PA and IPTC standards, and named Google, OpenAI, Microsoft, Adobe, Midjourney and Shutterstock as they add that metadata. Meta AI images are labeled by Meta itself. In July 2024 Meta changed the visible words from "Made with AI" to "AI info", and said the old wording had been applied to minor AI retouching because those files carried the same industry indicators. On 12 September 2024 it took the label off the post for content that was only modified with AI and kept it on the post for content an AI tool generated. Meta told its Oversight Board, in a decision published 10 March 2026, that it labels still images automatically from the metadata generative tools embed. Meta has also said it is building detectors for files that have no marker, and that markers can be stripped. | "AI content" on the post, when the signal says the picture was created with AI. The help pages said "AI info" until about August 2026. When the signal says the picture was only modified, nothing is on the post, and the note is in the post's Options menu. |
| TikTok | TikTok says it labels content made with its own AI effects and content whose Content Credentials it can read. A TikTok newsroom post of 19 November 2025 adds its own detection models. Creators are also asked to label realistic AI content themselves. | "AI-generated". |
| YouTube | YouTube's help says it may apply a label for content made with YouTube's own generative tools, content that contains C2PA metadata, and content its internal systems decide is AI-generated or altered. A Content Credentials note that says the whole video was made with AI, at C2PA 2.1 or newer, is carried forward, and that label cannot be switched off in Studio. A separate "Captured with a camera" line can appear when the note says that. Creators must disclose realistic AI. YouTube says minor edits, such as colour correction, do not require that disclosure. | A label on the player or in the description. |
| Pinterest | Pinterest's help says it reads a Pin's metadata following the IPTC standard, and that it also runs classifiers that can label a Pin with no marker in the file. | "AI modified". |
| LinkedIn | LinkedIn's help says image and video content signed with C2PA Content Credentials is marked with the C2PA icon. A test written up by IPTC on 18 March 2026 found LinkedIn recognising content from Google and from OpenAI, and not Meta AI images that carried only the IPTC field. | A Content Credentials icon, when the file has a C2PA note the site understands. The icon marks signed content, not only AI. |
| X | No field list published by X was found for this page. People have reported "Made with AI" on X after a Lightroom generative remove wrote Content Credentials. Treat any automatic "Made with AI" label as X's own system. | "Made with AI", where X shows one. |

Instagram can also show a different label, "Captured with a camera", when a file carries
capture Content Credentials from a camera it supports. Instagram's help says a photo
created or edited with AI does not get that label.

How reliably the notes are read is a separate question. A March 2026 audit by Indicator
posted synthetic images to several of these sites and found the results uneven.
Instagram labeled 15 of 105 synthetic images. IPTC's write-up of the same audit says
TikTok and YouTube missed Meta AI files that used the IPTC field and not C2PA, that
Pinterest read both kinds of note and still missed Google's more complicated C2PA note,
and that Instagram seemed to read the IPTC field and not C2PA. Other tests point the
other way for Instagram. One in November 2026 saw a file get an AI entry from a Content
Credentials note alone, and saw no entry on the same file with the note removed. The
Verge, on 4 September 2026, uploaded files that carried C2PA and saw no label on any of
them. Each of these is one test, not a promise that a later upload will match it. The
practical reading is that a note in the file is a reason a label can appear, and the
absence of a note is not a promise that a label will not.

## Which edit writes the note

Ordinary finishing does not, by itself, write the two notes above. Exposure, white
balance, colour, crop, lens correction, sharpening and a clone or heal that never calls
a generative model are in that group. What matters is what the export contains.
Facebook and Instagram can label a file whose export holds Content Credentials or an
IPTC digital source type that states generative AI. Adobe's generative tools now write
that note automatically, and that includes Lightroom's Generative Remove.

### Adobe Firefly, and Photoshop

Firefly is the model. Photoshop is the editor. They are not the same step.

- **Firefly on the web, text to image, and any Firefly result where the model made every
  pixel.** Adobe says it applies Content Credentials automatically. The note is in the
  file and may also be stored in Adobe's Content Credentials cloud. It names Adobe, the
  Firefly tool, and that the file was created. The word in a Firefly file's note is
  `trainedAlgorithmicMedia`.
- **Photoshop Generative Fill and Generative Expand.** These take a photograph, or
  another image, and add or extend pixels with a generative model. Photoshop's September
  2023 release note says it automatically adds Content Credentials when that image is
  exported as PNG or JPEG, or saved with Save As, so the file shows it was edited with
  Firefly. A Generative Fill export read in 2024 held `compositeWithTrainedAlgorithmicMedia`
  and the software agent "Adobe Firefly". Generative Fill can also offer partner models
  beside Firefly. Adobe says content made with partner models gets Content Credentials
  that say so. Read the exported file.
- **Photoshop's Remove tool.** The 2023 release note named Generative Fill and
  Generative Expand, not the Remove tool. The Remove tool now has a mode with generative
  AI on, and Adobe lists it among Photoshop's generative features. No Remove tool export
  has been read for this page, so read the exported file before treating a remove as
  labeled. A heal or clone that does not call Firefly writes neither note.
- **Content Credentials you turn on yourself** in Photoshop (Window > Content
  Credentials) can record your name and a list of ordinary edits, and can be published to
  Adobe's cloud. That is an attribution note. This plugin treats it as a Facebook or
  Instagram flag only when the note states generative AI.

Adobe's generative-AI labeling FAQ, updated 25 August 2026, says that when a qualifying
generative tool creates or changes content, C2PA metadata is attached automatically and
cannot be switched off for that content. The same FAQ says this does not apply to
traditional AI-powered features. The FAQ does not list the tools. Adobe staff, answering
on Adobe's community forum, have named Lightroom's Generative Remove as a qualifying
feature. Adobe does not add a visible sticker to the picture. The label you see on a
social site is the site's, after it reads the note.

### Lightroom and Lightroom Classic

- **Exposure, colour, crop, lens corrections, presets.** These do not write a generative
  Content Credentials note.
- **Generative Remove, from Lightroom Classic 15.5.1 and the Lightroom desktop release
  of late August 2026.** The export carries Content Credentials whatever the export
  dialog says. Adobe staff have said that is by design and that the export option does
  not control it. A Lightroom Classic 15.5.1 export read for this page holds
  `compositeWithTrainedAlgorithmicMedia`, the software agent "Adobe Remove Object" and
  the parameter text "Uses GenAI", all inside the Content Credentials note. It has no
  separate IPTC digital source type field. A Lightroom Classic 16.0.1 export read for
  this page holds the same note. A test of Lightroom Classic 15.6 on 9
  November 2026 found the same note with the export option off, and Instagram showed an
  AI entry for that file. That test was one account and one run, by a site that offers
  a tool for removing the note.
- **Generative Remove, in Lightroom Classic 15.4 and earlier.** The record was a private
  Lightroom field and no Content Credentials. `exiftool` prints that field as
  `RetouchAreaFill_method` or `RemoveAreasFill_method`, depending on the export, set to
  `firefly`. It is Lightroom's own reminder of how a spot was filled. Meta has not said
  it reads it. A file that has this field and nothing else, no Content Credentials and
  no digital source type, is not labeled from the two notes above. Lightroom Classic
  15.3 exports have been seen in that state, and those files were not flagged. Newer
  exports carry the field too, beside the Content Credentials note.
- **AI Denoise and Super Resolution.** The November 2026 test found no Content
  Credentials for either, and no Instagram label for the Denoise photo. It gave no
  Instagram result for Super Resolution.
- **The export dialog's Content Credentials option** is a separate choice. Lightroom
  Classic's help describes it as something you turn on per photo, to attach or publish
  your name, connected accounts and an edit summary. Switching it off does not remove
  the private fill field, and it does not remove the automatic note on a generative
  edit.

### Topaz Photo and Topaz Gigapixel

- **The tool history.** A Topaz export leaves the words "Topaz Photo" or "Topaz
  Gigapixel" in the tool history (`HistorySoftwareAgent`, Creator Tool and Software).
  Meta has not said it reads those history fields. This plugin prints them as
  `not-a-flag` for Facebook and Instagram. They are still a mark the remover can clear,
  because they record that Topaz processed the file. A later export from Lightroom
  writes its own name into Software and Creator Tool. The history list can still name
  Topaz.
- **Topaz Photo 1.7, released 25 August 2026,** says it embeds Content Credentials noting
  that the image was processed with the application, to meet the California AI
  Transparency Act. Any image can be checked at Topaz's inspect tool. The release does
  not say which digital source type word it writes. A Content Credentials note that
  names Topaz and states none of the three generative words is printed as `unconfirmed`
  in this plugin.
- **What Topaz Photo 1.8.2 exports hold.** Two DNG files it produced were read for this
  page on 1 December 2026, one from Denoise and one from Super Focus. Both hold the IPTC
  digital source type `compositeWithTrainedAlgorithmicMedia`, the word for an edit with
  a generative model, in the plain field. Topaz wrote the same word for a noise
  reduction as for a generative refocus. Neither file held a Content Credentials note.
  Lightroom had saved metadata into both after Topaz, so a file straight from Topaz is
  still to be read before saying Topaz writes no note at all. Lightroom Classic
  exports of Topaz results, a TIFF and a JPEG, both kept the source type. The JPEG's
  history still named Topaz and the TIFF's did not. That field is a Facebook and
  Instagram `yes` in this plugin, and it travels with every later export until it is
  cleared.
- **The watermark.** An optional Topaz watermark can be drawn into the pixels. It is off
  unless you turn it on under Preferences, Export.
- **Topaz Gigapixel 1.3.4, released 13 August 2026,** added support for adding and
  updating provenance metadata, and the same optional watermark, off by default. The
  release does not say which digital source type it writes. Topaz calls its upscaler a
  generative model, so do not assume the milder `algorithmicallyEnhanced`. No Gigapixel
  export has been read for this page. Read the exported file.

### DxO PhotoLab and PureRAW

DeepPRIME and DeepPRIME XD are neural-network denoise and demosaic. DxO says that
processing stays on your computer and that your photos are not uploaded. DxO has not
published a Content Credentials note or a digital source type for those tools. Nothing
in DxO's help says an export is marked as generative AI. A label on a DxO export is a
reason to read the file: a field written by an earlier program may still be in it.

### Other editors

Capture One can add Content Credentials to a JPEG or TIFF on export, from version
16.5.0. It is off unless you turn it on. Luminar and ON1 have no statement in the
sources for this page about writing Content Credentials or a digital source type.
People have reported Instagram labels after Canva's background remover. A test reported
by The Verge on 4 September 2026 did not reproduce that label. Canva's help says the
background remover does not add Canva's AI-generated content metadata. A report is a
reason to read the file. It is not a rule about the tool.

Apple Photos shows `compositeWithTrainedAlgorithmicMedia` as edited with generative AI.
That is the display name of the IPTC word. Whether a particular Apple cleanup wrote it
is answered by reading the file.

## What does not, by itself, make this plugin say yes

- The software name "Adobe Photoshop" or "Adobe Lightroom" with no generative note.
- "Topaz Photo" or "Topaz Gigapixel" in the tool history, with no Content Credentials
  note.
- A Content Credentials note that names Topaz and states none of the three generative
  words. It is printed as `unconfirmed`.
- `algorithmicallyEnhanced` or `algorithmicMedia`. They are printed as `unconfirmed`.
- Lightroom's fill note, `RetouchAreaFill_method` or `RemoveAreasFill_method` set to
  `firefly`, on its own.
- `digitalCapture` or `humanEdits`.
- The word "firefly" or "topaz" in a title, a caption or an author's name.
- A `.xmp` sidecar you do not upload.

## Reading a file before you post

Point `image-metadata` at the exported file, the one you would upload. The first lines
are the Facebook and Instagram verdict for that image. The fields underneath are the
notes that are actually set.

A `yes` means the file carries a note Meta has said it reads. Whether a label then
appears has varied from one test to the next, and for an edited photo the note is in
the post's Options menu, not on the post.

Clearing a note is a separate step, `ai-attribution-remover`, and it writes a new copy.
It can remove a Content Credentials note that is in the file, a generative digital
source type, and a Topaz name in the tool history. It cannot unpublish a copy Adobe
already stored in its Content Credentials cloud, and it cannot remove a watermark that
was drawn into the pixels.

## Sources

- Meta, 6 February 2024, "Labeling AI-Generated Images on Facebook, Instagram and
  Threads": https://about.fb.com/news/2024/02/labeling-ai-generated-images-on-facebook-instagram-and-threads/
- Meta, 5 April 2024, updated 1 July and 12 September 2024, "Our Approach to Labeling
  AI-Generated Content and Manipulated Media":
  https://about.fb.com/news/2024/04/metas-approach-to-labeling-ai-generated-content-and-manipulated-media/
- Meta Help Centre, how AI content is labeled, read as archived 29 November 2026:
  https://www.meta.com/help/artificial-intelligence/1783222608822690/
- Instagram Help, "Label AI content on Instagram", read as archived 26 November 2026:
  https://help.instagram.com/761121959519495
- Instagram Help, "About camera capture labels", read as archived 2 October 2026:
  https://help.instagram.com/1609515487247407/
- Oversight Board decision of 10 March 2026, with Meta's statement on still images:
  https://www.oversightboard.com/decision/fb-46usuh23/
- The Verge, 1 July 2024, reporting Meta's change from "Made with AI" to "AI info":
  https://www.theverge.com/2024/7/1/24190026/meta-instagram-facebook-made-with-ai-info-label-metadata
- The Verge, 4 September 2026, on Instagram label confusion and the Canva reports:
  https://www.theverge.com/ai-artificial-intelligence/989617/instagram-ai-content-label-confusion
- Indicator, 18 March 2026, the audit with the 15 of 105 figure:
  https://indicator.media/p/ai-labeling-is-still-very-much-a-work-in-progress
- IPTC, 18 March 2026, "AI disclosure on social media, a work in progress", on the
  Indicator audit: https://iptc.org/news/ai-disclosure-on-social-media-a-work-in-progress/
- TikTok, "Supporting responsible, transparent AI-generated content":
  https://www.tiktok.com/safety/en/policies-and-engagement/supporting-responsible-transparent-ai-generated-content
- TikTok newsroom, 19 November 2025, on its own detection models:
  https://newsroom.tiktok.com/more-ways-to-spot-shape-and-understand-ai-content?lang=en
- YouTube Help, "Disclosing use of GenAI content" and "Understanding How this content was
  made": https://support.google.com/youtube/answer/14328491 and
  https://support.google.com/youtube/answer/15447836
- Pinterest Help, "Gen AI labels": https://help.pinterest.com/en/article/gen-ai-labels
- LinkedIn Help, on the C2PA icon: https://www.linkedin.com/help/linkedin/answer/a6282984
- Adobe, "Generative AI content labeling FAQ", updated 25 August 2026:
  https://helpx.adobe.com/creative-cloud/apps/generative-ai/ai-content-labeling-faq.html
- Adobe, "Content Credentials overview" for Firefly, updated 25 August 2026:
  https://helpx.adobe.com/firefly/web/get-started/learn-the-basics/content-credentials-overview.html
- Adobe, Photoshop September 2023 release note, Generative Fill and Generative Expand
  append Content Credentials on PNG, JPEG and Save As. The page has since been replaced,
  so this is the copy archived 15 July 2024:
  http://web.archive.org/web/20240715054346/https://helpx.adobe.com/photoshop/using/whats-new/2024.html
- Adobe, "Creative Cloud Generative AI features", updated 24 November 2026:
  https://helpx.adobe.com/creative-cloud/apps/generative-ai/creative-cloud-generative-ai-features.html
- Adobe, "Partner models in Adobe products", updated 24 November 2026:
  https://helpx.adobe.com/creative-cloud/apps/generative-ai/non-adobe-models-in-adobe-products.html
- Adobe, "Content Credentials in Adobe Lightroom Classic", updated 25 August 2026:
  https://helpx.adobe.com/lightroom-classic/desktop/content-authenticity/content-credentials.html
- Adobe Community, 31 August 2026, Content Credentials added on export after Lightroom
  Classic 15.5.1, with a reading of the file:
  https://community.adobe.com/questions-675/p-post-15-5-1-content-credentials-may-be-added-automatically-during-export-1639701
- Adobe Community, 21 October 2026, Adobe's reply that the automatic note on Generative
  Remove is by design and is not controlled by the export option:
  https://community.adobe.com/questions-680/c2pa-ai-metadata-persisting-despite-content-credentials-being-disabled-1652317
- Adobe Community, 14 June 2024, a reading of a Photoshop Generative Fill export:
  https://community.adobe.com/questions-712/generative-ai-and-metadata-1169687
- A Lightroom Classic 15.5.1 Generative Remove export, published as a test file,
  September 2026: https://github.com/znznzna/imgscrub
- Lightroom Classic 15.6 export test, 9 November 2026:
  https://unflagphoto.com/guides/lightroom-content-credentials-export-off/
- Topaz Photo 1.7.0 release, 25 August 2026:
  https://community.topazlabs.com/t/topaz-photo-v1-7-0-wonder-3-5/104557
- Topaz Gigapixel 1.3.4 release, 13 August 2026:
  https://community.topazlabs.com/t/topaz-gigapixel-v1-3-4/104403
- Topaz Content Credentials inspect tool: https://inspect.topazlabs.com/
- Topaz Photo 1.8.2 DNG exports from Denoise and from Super Focus, Lightroom Classic
  16.0.1 TIFF and JPEG exports of Topaz results, and a Lightroom Classic 16.0.1 JPEG
  export with Generative Remove, read with `exiftool` for this page on 1 December 2026.
- DxO, DeepPRIME processing stays on the computer:
  https://support.dxo.com/hc/en-us/articles/6758873797917-Will-my-images-be-sent-to-DxO-servers-when-using-DeepPRIME-technologies-or-AI-Masks
- Capture One, Content Credentials on export:
  https://support.captureone.com/hc/en-us/articles/21230910200477
- Canva Help, Background Remover: https://www.canva.com/help/background-remover/
- IPTC digital source type vocabulary:
  https://cv.iptc.org/newscodes/digitalsourcetype/
- C2PA, July 2026, which digital source type values mark generative AI:
  https://c2pa.org/wp-content/uploads/sites/33/2026/07/Use-of-Content-Credentials-to-Identify-Synthetic-and-Non-Synthetic-Content.pdf
