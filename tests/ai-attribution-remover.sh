#!/usr/bin/env bash
# End-to-end test of ai-attribution-remover on synthetic images.
# Everything is built under a fresh mktemp directory; no photograph is stored
# in this repository. Deletes nothing; the OS temp cleaner owns the directory.
# The strip needs exiftool. Where it is absent, the test only checks that
# preflight says so.
# Exit 0 when every assertion holds.
set -eu
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
S="$HERE/../skills/ai-attribution-remover/scripts"
T="$(mktemp -d "${TMPDIR:-/tmp}/ttph-strip.XXXXXX")"
T="$(cd "$T" && pwd -P)"
fails=0
pass() { printf 'ok    %s\n' "$1"; }
bad()  { printf 'FAIL  %s\n' "$1"; fails=$((fails + 1)); }
is()   { if [ "$2" = "$3" ]; then pass "$1"; else bad "$1: expected '$3', got '$2'"; fi; }
has()  { if printf '%s' "$2" | grep -qF -- "$3"; then pass "$1"; else bad "$1: '$3' not found"; fi; }
hasnt(){ if printf '%s' "$2" | grep -qF -- "$3"; then bad "$1: '$3' should not appear"; else pass "$1"; fi; }
code() { set +e; "$@" >/dev/null 2>&1; c=$?; set -e; printf '%s' "$c"; }
exists() { if [ -e "$2" ]; then pass "$1"; else bad "$1: $2 missing"; fi; }
absent() { if [ -e "$2" ]; then bad "$1: $2 should not exist"; else pass "$1"; fi; }
sum()  { cksum < "$1" | tr -d ' '; }
tag()  { exiftool -s -s -s -"$2" "$1" 2>/dev/null || true; }
finish() { echo; if [ "$fails" -gt 0 ]; then echo "$fails failure(s)"; exit 1; else echo "all passed"; exit 0; fi; }

is "no arguments is a usage error" "$(code bash "$S/ai-attribution-remover.sh")" 2
is "a missing source is a usage error" "$(code bash "$S/ai-attribution-remover.sh" "$T/nope.jpg" "$T/out.jpg")" 2
is "scan without a source is a usage error" "$(code bash "$S/ai-attribution-remover.sh" --scan)" 2
is "scan does not take a destination" "$(code bash "$S/ai-attribution-remover.sh" --scan "$T/nope.jpg" "$T/out.jpg")" 2
is "scan with a dry run is a usage error" "$(code bash "$S/ai-attribution-remover.sh" --scan "$T/nope.jpg" --dry-run)" 2
is "scan does not take a class choice" "$(code bash "$S/ai-attribution-remover.sh" --scan "$T/nope.jpg" --only iptc)" 2
is "an unknown class is a usage error" "$(code bash "$S/ai-attribution-remover.sh" "$T/nope.jpg" "$T/out.jpg" --only nope)" 2
is "only with no class is a usage error" "$(code bash "$S/ai-attribution-remover.sh" --only)" 2
is "pick-marks with no source is a usage error" "$(code bash "$S/pick-marks.sh")" 2
is "pick-marks with an unknown option is a usage error" "$(code bash "$S/pick-marks.sh" "$T" --nope)" 2

if ! command -v exiftool >/dev/null 2>&1; then
    is "preflight exits 3 when exiftool is absent" "$(code bash "$S/preflight.sh" --quiet)" 3
    finish
fi
is "preflight is ready" "$(code bash "$S/preflight.sh" --quiet)" 0
mkdir -p "$T/nobin"
if PATH="$T/nobin:/usr/bin:/bin" command -v exiftool >/dev/null 2>&1; then
    printf 'skip  exiftool is on the base PATH; did not retest the missing-tool exit\n'
else
    is "preflight exits 3 when exiftool is hidden" "$(PATH="$T/nobin:/usr/bin:/bin" bash "$S/preflight.sh" --quiet >/dev/null 2>&1; printf '%s' $?)" 3
    is "pick-marks stops before its window when exiftool is hidden" "$(PATH="$T/nobin:/usr/bin:/bin" bash "$S/pick-marks.sh" "$T" >/dev/null 2>&1; printf '%s' $?)" 3
    # A stand-in uname and apt-get make this system look like Debian.
    mkdir -p "$T/linuxbin"
    printf '#!/bin/sh\necho Linux\n' > "$T/linuxbin/uname"
    printf '#!/bin/sh\nexit 0\n' > "$T/linuxbin/apt-get"
    chmod +x "$T/linuxbin/uname" "$T/linuxbin/apt-get"
    hint=$(PATH="$T/linuxbin:/usr/bin:/bin" bash "$S/preflight.sh" 2>&1 || true)
    has "on Linux the hint is the system package" "$hint" "apt-get install libimage-exiftool-perl"
    hasnt "on Linux the hint is not Homebrew" "$hint" "brew"
fi

if ! command -v python3 >/dev/null 2>&1; then
    bad "python3 is required to build the synthetic images"
    finish
fi

python3 - "$T" << 'PY'
import struct, sys, zlib
out = sys.argv[1]

def u32(n):
    return struct.pack(">I", n)

def u16(n):
    return struct.pack(">H", n)

jpeg = bytes.fromhex(
    "ffd8ffe000104a46494600010100000100010000"
    "ffdb004300080606070605080707070909080a0c140d0c0b0b0c1912130f141d1a1f1e1d1a1c1c20242e2720222c231c1c2837292c30313434341f27393d38323c2e333432"
    "ffc0000b080001000101011100"
    "ffc4001f0000010501010101010100000000000000000102030405060708090a0b"
    "ffda00080001000100003f00fbffd9"
)

def box(kind, payload):
    return u32(8 + len(payload)) + kind + payload

def jumd(uuid, label):
    return box(b"jumd", uuid + bytes([0x02]) + label.encode() + b"\x00")

def cbor_text(s):
    b = s.encode()
    n = len(b)
    if n < 24:
        return bytes([0x60 | n]) + b
    return bytes([0x78, n]) + b

uri = "http://cv.iptc.org/newscodes/digitalsourcetype/compositeWithTrainedAlgorithmicMedia"
cbor = (
    bytes([0xA2])
    + cbor_text("digitalSourceType") + cbor_text(uri)
    + cbor_text("softwareAgent") + cbor_text("Adobe Firefly")
)
uuid_c2pa = bytes.fromhex("6332706100110010800000aa00389b71")
uuid_cbor = bytes.fromhex("63626f7200110010800000aa00389b71")
store = box(
    b"jumb",
    jumd(uuid_c2pa, "c2pa")
    + box(b"jumb", jumd(uuid_cbor, "c2pa.actions.v2") + box(b"cbor", cbor)),
)
payload = b"JP" + b"\x00\x01" + u32(1) + store
app11 = b"\xff\xeb" + u16(2 + len(payload)) + payload
open(out + "/c2pa.jpg", "wb").write(jpeg[:2] + app11 + jpeg[2:])
open(out + "/plain.jpg", "wb").write(jpeg)

def chunk(tag, data):
    return u32(len(data)) + tag + data + u32(zlib.crc32(tag + data) & 0xFFFFFFFF)

raw = b"\x00\x00"
png = (
    b"\x89PNG\r\n\x1a\n"
    + chunk(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 0, 0, 0, 0))
    + chunk(b"IDAT", zlib.compress(raw))
    + chunk(b"IEND", b"")
)
open(out + "/plain.png", "wb").write(png)
open(out + "/bare.jpg", "wb").write(jpeg)
PY

CFG="$S/exiftool-dcterms.config"
ALL="c2pa,iptc,history"
AI="http://cv.iptc.org/newscodes/digitalsourcetype/compositeWithTrainedAlgorithmicMedia"
CAP="http://cv.iptc.org/newscodes/digitalsourcetype/digitalCapture"

exiftool -q -overwrite_original \
    -Make=KeptMake -Model=KeptModel \
    -XMP-dc:Creator=Credit \
    -XMP-xmp:CreatorTool="Adobe Photoshop 26.0" \
    -XMP-iptcExt:DigitalSourceType="$AI" \
    "$T/plain.jpg"
cp "$T/plain.jpg" "$T/ai.jpg"
exiftool -q -overwrite_original \
    -XMP-iptcExt:DigitalSourceType="$CAP" \
    -XMP-xmp:CreatorTool="Adobe Photoshop 26.0" \
    -Make=KeptMake \
    "$T/plain.jpg"
# plain.jpg was overwritten as the clean file; ai.jpg was copied first with the AI type.
# Re-assert ai.jpg still has the AI type (the copy happened before the overwrite).
exiftool -q -overwrite_original -Make=KeptMake "$T/c2pa.jpg"
exiftool -config "$CFG" -q -overwrite_original \
    -XMP-dcterms:Provenance="https://example.test/credentials" \
    -XMP-iptcExt:AISystemUsed="Adobe Firefly" \
    -Make=KeptMake \
    "$T/plain.png"
cp "$T/plain.jpg" "$T/topaz.jpg"
exiftool -q -overwrite_original \
    -XMP-xmp:CreatorTool="Topaz Photo 1.7" \
    -Software="Topaz Photo 1.7" \
    -XMP-xmpMM:HistorySoftwareAgent="Topaz Photo 1.7" \
    -Make=KeptMake \
    "$T/topaz.jpg"

# ai.jpg was copied from plain.jpg BEFORE plain was rewritten to digitalCapture.
# Confirm the fixture is what the assertions assume.
has "fixture keeps the AI source type" "$(tag "$T/ai.jpg" DigitalSourceType)" "$AI"
has "fixture clean file is a capture" "$(tag "$T/plain.jpg" DigitalSourceType)" "$CAP"
has "fixture png keeps the provenance pointer" "$(tag "$T/plain.png" Provenance)" "https://example.test/credentials"

cp "$T/bare.jpg" "$T/noted.jpg"
cat > "$T/noted.xmp" << 'EOF'
<?xpacket begin="" id="W5M0MpCehiHzreSzNTczkc9d"?>
<x:xmpmeta xmlns:x="adobe:ns:meta/">
 <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
  <rdf:Description rdf:about="" xmlns:crs="http://ns.adobe.com/camera-raw-settings/1.0/">
   <crs:RetouchAreas>
    <rdf:Seq>
     <rdf:li rdf:parseType="Resource" crs:fill_method="firefly"/>
    </rdf:Seq>
   </crs:RetouchAreas>
  </rdf:Description>
 </rdf:RDF>
</x:xmpmeta>
<?xpacket end="w"?>
EOF
exiftool -q -overwrite_original "-xmp<=$T/noted.xmp" "$T/noted.jpg"
has "fixture notes a Firefly retouch" "$(tag "$T/noted.jpg" RetouchAreaFill_method)" "firefly"

scan_before=$(sum "$T/ai.jpg")
bare=$(bash "$S/ai-attribution-remover.sh" --scan "$T/bare.jpg")
has "scan counts a file with no mark as clean" "$bare" "clean: 1"
hasnt "scan does not name a clean file" "$bare" "$T/bare.jpg"
absent "scan writes no image" "$T/bare-clean.jpg"
is "scan left the source" "$(sum "$T/ai.jpg")" "$scan_before"

cap=$(bash "$S/ai-attribution-remover.sh" --scan "$T/plain.jpg")
has "scan names a capture source type" "$cap" "iptc-digital-source-type $T/plain.jpg :: $CAP"
has "scan does not call a capture a content credential" "$cap" "content-credentials: 0"
has "a capture is not a clean count" "$cap" "clean: 0"
has "a capture is nothing a write would clear" "$cap" "clearable: c2pa 0, iptc 0, history 0"

ai_scan=$(bash "$S/ai-attribution-remover.sh" --scan "$T/ai.jpg")
has "scan names the AI source type" "$ai_scan" "compositeWithTrainedAlgorithmicMedia"
has "an XMP source type is not a content credential" "$ai_scan" "content-credentials: 0"

c2_scan=$(bash "$S/ai-attribution-remover.sh" --scan "$T/c2pa.jpg")
has "scan names a content credential" "$c2_scan" "content-credentials $T/c2pa.jpg :: ai"
has "scan counts one content credential" "$c2_scan" "content-credentials: 1"
has "scan says a write would clear the credential" "$c2_scan" "clearable: c2pa 1, iptc 0, history 0"

png_scan=$(bash "$S/ai-attribution-remover.sh" --scan "$T/plain.png")
has "scan names provenance and an AI system" "$png_scan" "remover-mark $T/plain.png :: provenance ai-system"
has "provenance is not a content credential" "$png_scan" "content-credentials: 0"
has "provenance and an AI system are tool history" "$png_scan" "clearable: c2pa 0, iptc 0, history 1"

top_scan=$(bash "$S/ai-attribution-remover.sh" --scan "$T/topaz.jpg")
has "scan names a Topaz tool" "$top_scan" "remover-mark $T/topaz.jpg :: topaz"

note_scan=$(bash "$S/ai-attribution-remover.sh" --scan "$T/noted.jpg")
has "scan notes the Firefly retouch" "$note_scan" "noted $T/noted.jpg :: retouch-fill-method"
has "a Firefly retouch is not a remover mark" "$note_scan" "remover-mark: 0"
absent "a noted file is not copied" "$T/noted-clean.jpg"

is "a scan report needs a directory" "$(code bash "$S/ai-attribution-remover.sh" --scan "$T/ai.jpg" --report md)" 2
absent "a refused scan report writes nothing beside the source" "$T/scan-report.md"
bash "$S/ai-attribution-remover.sh" --scan "$T/ai.jpg" --report md --report-dir "$T/reports" >/dev/null
exists "scan report was written" "$T/reports/scan-report.md"
absent "scan report directory has no image" "$T/reports/ai.jpg"

mkdir -p "$T/look"
cp "$T/bare.jpg" "$T/look/bare.jpg"
cp "$T/ai.jpg" "$T/look/ai.jpg"
cp "$T/ai.jpg" "$T/look/blue sky.jpg"
look_n=$(find "$T/look" -type f | wc -l | tr -d ' ')
look=$(bash "$S/ai-attribution-remover.sh" --scan "$T/look")
has "folder scan counts the clean file" "$look" "clean: 1"
has "folder scan counts the marked files" "$look" "iptc-digital-source-type: 2"
has "folder scan keeps a space in the name" "$look" "iptc-digital-source-type $T/look/blue sky.jpg ::"
hasnt "folder scan does not list the clean path" "$look" "$T/look/bare.jpg"
has "folder scan counts what a write would clear" "$look" "clearable: c2pa 0, iptc 2, history 0"
is "folder scan creates nothing" "$(find "$T/look" -type f | wc -l | tr -d ' ')" "$look_n"

before=$(sum "$T/ai.jpg")
is "same path is refused" "$(code bash "$S/ai-attribution-remover.sh" --only "$ALL" "$T/ai.jpg" "$T/ai.jpg")" 2
is "refused run left the source" "$(sum "$T/ai.jpg")" "$before"

# Which marks to clear is the user's choice: with none named, nothing is written.
is "a write with no class choice is refused" "$(code bash "$S/ai-attribution-remover.sh" "$T/ai.jpg" "$T/no-choice.jpg")" 2
absent "a refused write creates nothing" "$T/no-choice.jpg"
is "a dry run with no class choice is refused" "$(code bash "$S/ai-attribution-remover.sh" "$T/ai.jpg" "$T/no-choice.jpg" --dry-run)" 2
has "the refusal names the option" "$(bash "$S/ai-attribution-remover.sh" "$T/ai.jpg" "$T/no-choice.jpg" 2>&1 || true)" "--only"

out=$(bash "$S/ai-attribution-remover.sh" --only "$ALL" "$T/ai.jpg" "$T/ai-clean.jpg")
is "source checksum unchanged" "$(sum "$T/ai.jpg")" "$before"
exists "AI file produced a new file" "$T/ai-clean.jpg"
has "run says stripped" "$out" "-> $T/ai-clean.jpg"
is "AI source type removed" "$(tag "$T/ai-clean.jpg" DigitalSourceType)" ""
is "camera make kept" "$(tag "$T/ai-clean.jpg" Make)" "KeptMake"
is "camera model kept" "$(tag "$T/ai-clean.jpg" Model)" "KeptModel"
is "credit kept" "$(tag "$T/ai-clean.jpg" Creator)" "Credit"
is "Photoshop tool name kept" "$(tag "$T/ai-clean.jpg" CreatorTool)" "Adobe Photoshop 26.0"
first=$(sum "$T/ai-clean.jpg")

out2=$(bash "$S/ai-attribution-remover.sh" --only "$ALL" "$T/ai.jpg" "$T/ai-clean.jpg")
exists "second run uses the next name" "$T/ai-clean-2.jpg"
is "first output untouched" "$(sum "$T/ai-clean.jpg")" "$first"
has "second run names the new file" "$out2" "ai-clean-2.jpg"
absent "second run did not replace the first" "$T/ai-clean.jpg.replaced"

clean_before=$(sum "$T/plain.jpg")
outc=$(bash "$S/ai-attribution-remover.sh" --only "$ALL" "$T/plain.jpg" "$T/plain-clean.jpg")
absent "clean file writes nothing" "$T/plain-clean.jpg"
has "clean file is skipped" "$outc" "skipped-clean"
is "clean source unchanged" "$(sum "$T/plain.jpg")" "$clean_before"

c2_before=$(sum "$T/c2pa.jpg")
bash "$S/ai-attribution-remover.sh" --only "$ALL" "$T/c2pa.jpg" "$T/c2pa-clean.jpg" >/dev/null
exists "C2PA file produced a new file" "$T/c2pa-clean.jpg"
is "C2PA source unchanged" "$(sum "$T/c2pa.jpg")" "$c2_before"
c2tags=$(exiftool -a -s -JUMDLabel -SoftwareAgent "$T/c2pa-clean.jpg" 2>/dev/null || true)
hasnt "C2PA label removed" "$c2tags" "c2pa"
hasnt "Firefly agent removed" "$c2tags" "Firefly"
is "C2PA file keeps camera make" "$(tag "$T/c2pa-clean.jpg" Make)" "KeptMake"

png_before=$(sum "$T/plain.png")
bash "$S/ai-attribution-remover.sh" --only "$ALL" "$T/plain.png" "$T/plain-clean.png" >/dev/null
exists "PNG produced a new file" "$T/plain-clean.png"
is "PNG source unchanged" "$(sum "$T/plain.png")" "$png_before"
is "provenance removed" "$(tag "$T/plain-clean.png" Provenance)" ""
is "AI system removed" "$(tag "$T/plain-clean.png" AISystemUsed)" ""
is "PNG keeps camera make" "$(tag "$T/plain-clean.png" Make)" "KeptMake"

top_before=$(sum "$T/topaz.jpg")
bash "$S/ai-attribution-remover.sh" --only "$ALL" "$T/topaz.jpg" "$T/topaz-clean.jpg" >/dev/null
exists "Topaz file produced a new file" "$T/topaz-clean.jpg"
is "Topaz source unchanged" "$(sum "$T/topaz.jpg")" "$top_before"
is "Topaz tool name removed" "$(tag "$T/topaz-clean.jpg" CreatorTool)" ""
is "Topaz software tag removed" "$(tag "$T/topaz-clean.jpg" Software)" ""
is "Topaz file keeps camera make" "$(tag "$T/topaz-clean.jpg" Make)" "KeptMake"

# Sidecar only: the image is clean, the .xmp holds the AI source type.
cp "$T/plain.jpg" "$T/side.jpg"
exiftool -q -overwrite_original -XMP-iptcExt:DigitalSourceType= "$T/side.jpg" || true
cat > "$T/side.jpg.xmp" << EOF
<?xpacket begin="" id="W5M0MpCehiHzreSzNTczkc9d"?>
<x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
<rdf:Description rdf:about="" xmlns:Iptc4xmpExt="http://iptc.org/std/Iptc4xmpExt/2008-02-29/">
<Iptc4xmpExt:DigitalSourceType>$AI</Iptc4xmpExt:DigitalSourceType>
</rdf:Description>
</rdf:RDF></x:xmpmeta>
<?xpacket end="w"?>
EOF
side_sum=$(sum "$T/side.jpg.xmp")
img_sum=$(sum "$T/side.jpg")
side_scan=$(bash "$S/ai-attribution-remover.sh" --scan "$T/side.jpg")
has "scan names a source type that is only in the sidecar" "$side_scan" "iptc-digital-source-type $T/side.jpg :: $AI sidecar"
has "a sidecar-only source type is one a write would clear" "$side_scan" "clearable: c2pa 0, iptc 1, history 0"
bash "$S/ai-attribution-remover.sh" --only "$ALL" "$T/side.jpg" "$T/side-clean.jpg" >/dev/null
exists "sidecar hit writes a new image" "$T/side-clean.jpg"
is "sidecar unchanged" "$(sum "$T/side.jpg.xmp")" "$side_sum"
is "sidecar image unchanged" "$(sum "$T/side.jpg")" "$img_sum"
absent "sidecar was not copied" "$T/side-clean.jpg.xmp"

# A folder: one hit, one miss, a name with a space, and a subfolder.
mkdir -p "$T/batch/nested"
cp "$T/ai.jpg" "$T/batch/ai.jpg"
cp "$T/plain.jpg" "$T/batch/plain.jpg"
cp "$T/ai.jpg" "$T/batch/blue sky.jpg"
cp "$T/ai.jpg" "$T/batch/nested/nested.jpg"
batch_ai=$(sum "$T/batch/ai.jpg")
dry=$(bash "$S/ai-attribution-remover.sh" --only "$ALL" "$T/batch" "$T/batch-out" --dry-run)
has "dry run names a hit" "$dry" "would-strip"
has "dry run skips the clean file" "$dry" "skipped-clean"
absent "dry run writes nothing" "$T/batch-out"
bash "$S/ai-attribution-remover.sh" --only "$ALL" "$T/batch" "$T/batch-out" --recursive --report md >/dev/null
exists "folder hit is written" "$T/batch-out/ai.jpg"
absent "folder miss is not written" "$T/batch-out/plain.jpg"
exists "space in the name is kept" "$T/batch-out/blue sky.jpg"
exists "subfolder is mirrored" "$T/batch-out/nested/nested.jpg"
is "folder source unchanged" "$(sum "$T/batch/ai.jpg")" "$batch_ai"
exists "report was written" "$T/batch-out/strip-report.md"
is "folder destination that is the source is refused" "$(code bash "$S/ai-attribution-remover.sh" --only "$ALL" "$T/batch" "$T/batch")" 2

# One choice for the whole run. both.jpg carries a generative source type and a Topaz name.
cp "$T/ai.jpg" "$T/both.jpg"
exiftool -q -overwrite_original \
    -XMP-xmp:CreatorTool="Topaz Photo 1.7" \
    -Software="Topaz Photo 1.7" \
    -XMP-xmpMM:HistorySoftwareAgent="Topaz Photo 1.7" \
    "$T/both.jpg"
both_before=$(sum "$T/both.jpg")
bash "$S/ai-attribution-remover.sh" "$T/both.jpg" "$T/both-iptc.jpg" --only iptc >/dev/null
exists "iptc-only writes a copy" "$T/both-iptc.jpg"
is "iptc-only removes the source type" "$(tag "$T/both-iptc.jpg" DigitalSourceType)" ""
is "iptc-only keeps the Topaz tool name" "$(tag "$T/both-iptc.jpg" CreatorTool)" "Topaz Photo 1.7"
is "iptc-only leaves the source" "$(sum "$T/both.jpg")" "$both_before"
bash "$S/ai-attribution-remover.sh" "$T/both.jpg" "$T/both-history.jpg" --only history >/dev/null
exists "history-only writes a copy" "$T/both-history.jpg"
is "history-only keeps the source type" "$(tag "$T/both-history.jpg" DigitalSourceType)" "$AI"
is "history-only clears the tool name" "$(tag "$T/both-history.jpg" CreatorTool)" ""
is "history-only leaves the source" "$(sum "$T/both.jpg")" "$both_before"
iptc_skip=$(bash "$S/ai-attribution-remover.sh" "$T/topaz.jpg" "$T/topaz-iptc.jpg" --only iptc)
absent "a Topaz file is not copied for an iptc-only run" "$T/topaz-iptc.jpg"
has "a Topaz file is skipped when only iptc is chosen" "$iptc_skip" "skipped-clean"
c2pa_skip=$(bash "$S/ai-attribution-remover.sh" "$T/ai.jpg" "$T/ai-c2pa-only.jpg" --only c2pa)
absent "an IPTC file is not copied for a c2pa-only run" "$T/ai-c2pa-only.jpg"
has "an IPTC file is skipped when only c2pa is chosen" "$c2pa_skip" "skipped-clean"

mkdir -p "$T/pick"
cp "$T/ai.jpg" "$T/pick/ai.jpg"
cp "$T/topaz.jpg" "$T/pick/topaz.jpg"
pick_ai=$(sum "$T/pick/ai.jpg")
pick_top=$(sum "$T/pick/topaz.jpg")
bash "$S/ai-attribution-remover.sh" "$T/pick" "$T/pick-out" --only iptc >/dev/null
exists "one folder choice copies the IPTC file" "$T/pick-out/ai.jpg"
absent "one folder choice skips the Topaz file" "$T/pick-out/topaz.jpg"
is "folder choice leaves the IPTC source" "$(sum "$T/pick/ai.jpg")" "$pick_ai"
is "folder choice leaves the Topaz source" "$(sum "$T/pick/topaz.jpg")" "$pick_top"

# The class choice is made in a window. pick-marks.sh offers only the classes
# the scan found, and prints the ticked ones for --only.
mkdir -p "$T/marks" "$T/nomarks"
cp "$T/ai.jpg" "$T/marks/ai.jpg"
cp "$T/ai.jpg" "$T/marks/blue sky.jpg"
cp "$T/topaz.jpg" "$T/marks/topaz.jpg"
cp "$T/bare.jpg" "$T/marks/bare.jpg"
cp "$T/bare.jpg" "$T/nomarks/bare.jpg"
cp "$T/plain.jpg" "$T/nomarks/capture.jpg"
marks_n=$(find "$T/marks" -type f | wc -l | tr -d ' ')
offered=$(bash "$S/pick-marks.sh" "$T/marks" --list)
has "the list offers the source type with its count" "$offered" "IPTC digital source type, 2 files."
has "the list offers the tool history with its count" "$offered" "Tool history, 1 file."
hasnt "the list leaves out a class no file carries" "$offered" "Content Credentials"
is "the list is one line for each offered class" "$(printf '%s\n' "$offered" | wc -l | tr -d ' ')" 2
is "the list opens with the class name" "$(printf '%s\n' "$offered" | head -1 | cut -c1-4)" "iptc"
is "nothing to clear is exit 1" "$(code bash "$S/pick-marks.sh" "$T/nomarks")" 1
is "nothing to clear is exit 1 for a list too" "$(code bash "$S/pick-marks.sh" "$T/nomarks" --list)" 1
is "a missing source is a usage error for the picker" "$(code bash "$S/pick-marks.sh" "$T/nope")" 2
if [ "$(uname -s)" = Darwin ] && command -v osascript >/dev/null 2>&1; then
    is "the picker prints the ticked class" "$(AI_ATTRIBUTION_PICK_TEST=iptc bash "$S/pick-marks.sh" "$T/marks")" "iptc"
    is "the picker prints classes in a fixed order" "$(AI_ATTRIBUTION_PICK_TEST=history,iptc bash "$S/pick-marks.sh" "$T/marks")" "iptc,history"
    is "a class that was not offered cannot be ticked" "$(AI_ATTRIBUTION_PICK_TEST=c2pa,history bash "$S/pick-marks.sh" "$T/marks")" "history"
    is "ticking nothing is exit 6" "$(AI_ATTRIBUTION_PICK_TEST=c2pa code bash "$S/pick-marks.sh" "$T/marks")" 6
    ticked=$(AI_ATTRIBUTION_PICK_TEST=iptc bash "$S/pick-marks.sh" "$T/marks")
    bash "$S/ai-attribution-remover.sh" "$T/marks" "$T/marks-out" --only "$ticked" >/dev/null
    exists "the ticked class is what the write clears" "$T/marks-out/ai.jpg"
    absent "a file with only an unticked class gets no copy" "$T/marks-out/topaz.jpg"
else
    is "with no window the picker exits 5" "$(code bash "$S/pick-marks.sh" "$T/marks")" 5
    has "with no window the picker still prints the classes" "$(bash "$S/pick-marks.sh" "$T/marks" 2>/dev/null || true)" "Tool history, 1 file."
fi
is "the picker creates nothing in the source" "$(find "$T/marks" -type f | wc -l | tr -d ' ')" "$marks_n"

# What a Content Credentials record says, field by field. The rules are in
# lib/classify.awk, the same file image-metadata carries.
python3 - "$T" << 'PY'
import json, struct, sys
out = sys.argv[1]

def u32(n):
    return struct.pack(">I", n)

def u16(n):
    return struct.pack(">H", n)

jpeg = bytes.fromhex(
    "ffd8ffe000104a46494600010100000100010000"
    "ffdb004300080606070605080707070909080a0c140d0c0b0b0c1912130f141d1a1f1e1d1a1c1c20242e2720222c231c1c2837292c30313434341f27393d38323c2e333432"
    "ffc0000b080001000101011100"
    "ffc4001f0000010501010101010100000000000000000102030405060708090a0b"
    "ffda00080001000100003f00fbffd9"
)

def box(kind, payload):
    return u32(8 + len(payload)) + kind + payload

def jumd(uuid, label):
    return box(b"jumd", uuid + bytes([0x02]) + label.encode() + b"\x00")

def head(major, n):
    if n < 24:
        return bytes([major << 5 | n])
    if n < 256:
        return bytes([major << 5 | 24, n])
    return bytes([major << 5 | 25]) + u16(n)

def cbor(v):
    if isinstance(v, str):
        b = v.encode()
        return head(3, len(b)) + b
    if isinstance(v, list):
        return head(4, len(v)) + b"".join(cbor(x) for x in v)
    return head(5, len(v)) + b"".join(cbor(k) + cbor(x) for k, x in v.items())

uuid_c2pa = bytes.fromhex("6332706100110010800000aa00389b71")
uuid_cbor = bytes.fromhex("63626f7200110010800000aa00389b71")
uuid_json = bytes.fromhex("6a736f6e00110010800000aa00389b71")

def write(name, parts):
    body = jumd(uuid_c2pa, "c2pa")
    for kind, label, data in parts:
        if kind == "cbor":
            body += box(b"jumb", jumd(uuid_cbor, label) + box(b"cbor", cbor(data)))
        else:
            body += box(b"jumb", jumd(uuid_json, label) + box(b"json", json.dumps(data).encode()))
    payload = b"JP" + b"\x00\x01" + u32(1) + box(b"jumb", body)
    app11 = b"\xff\xeb" + u16(2 + len(payload)) + payload
    open(out + "/" + name, "wb").write(jpeg[:2] + app11 + jpeg[2:])

iptc = "http://cv.iptc.org/newscodes/digitalsourcetype/"
# An ordinary capture record whose title happens to hold a tool's name.
write("title.jpg", [
    ("cbor", "c2pa.claim.v2", {"dc:title": "firefly at dusk.jpg", "claim_generator": "Camera/1.0"}),
    ("cbor", "c2pa.actions.v2", {"actions": [{
        "action": "c2pa.created", "digitalSourceType": iptc + "digitalCapture"}]})])
# The AI statement in a JSON box, which exiftool prints under the group JSON.
write("json.jpg", [("json", "stds.iptc.photo-metadata", {
    "Iptc4xmpExt:DigitalSourceType": iptc + "trainedAlgorithmicMedia"})])
# A field whose exiftool name has a hyphen in it.
write("hyphen.jpg", [("cbor", "c2pa.claim.v2", {"generator-info": "Adobe Firefly"})])
# A record that names Topaz and states no generative source type.
write("topaz-record.jpg", [("cbor", "c2pa.claim.v2", {
    "claim_generator_info": [{"name": "Topaz Photo", "version": "1.7.0"}]})])
PY
title_scan=$(bash "$S/ai-attribution-remover.sh" --scan "$T/title.jpg")
has "a tool's name in a title is not an AI credential" "$title_scan" "content-credentials $T/title.jpg :: other"
title_run=$(bash "$S/ai-attribution-remover.sh" --only "$ALL" "$T/title.jpg" "$T/title-clean.jpg")
has "a capture credential is left alone" "$title_run" "skipped-clean"
absent "a capture credential is not copied" "$T/title-clean.jpg"
has "a source type in a JSON box is an AI credential" "$(bash "$S/ai-attribution-remover.sh" --scan "$T/json.jpg")" "content-credentials $T/json.jpg :: ai"
has "a hyphenated field name is still read" "$(bash "$S/ai-attribution-remover.sh" --scan "$T/hyphen.jpg")" "content-credentials $T/hyphen.jpg :: ai"
# The remover clears a mark whether or not a platform is known to read it.
has "a record that names Topaz is still a mark" "$(bash "$S/ai-attribution-remover.sh" --scan "$T/topaz-record.jpg")" "content-credentials $T/topaz-record.jpg :: ai"
ENH="http://cv.iptc.org/newscodes/digitalsourcetype/algorithmicallyEnhanced"
cp "$T/bare.jpg" "$T/enhanced.jpg"
exiftool -q -overwrite_original -XMP-iptcExt:DigitalSourceType="$ENH" "$T/enhanced.jpg"
bash "$S/ai-attribution-remover.sh" --only "$ALL" "$T/enhanced.jpg" "$T/enhanced-clean.jpg" >/dev/null
exists "an enhancement source type is still cleared" "$T/enhanced-clean.jpg"
is "the enhancement source type is gone from the copy" "$(tag "$T/enhanced-clean.jpg" DigitalSourceType)" ""
# Lightroom Classic 15.5.1 writes its fill note under crs:RemoveAreas.
cp "$T/bare.jpg" "$T/removed.jpg"
sed 's/RetouchAreas/RemoveAreas/g' "$T/noted.xmp" > "$T/removed.xmp"
exiftool -q -overwrite_original "-xmp<=$T/removed.xmp" "$T/removed.jpg"
has "the fill note is read under its current name" "$(bash "$S/ai-attribution-remover.sh" --scan "$T/removed.jpg")" "noted $T/removed.jpg :: retouch-fill-method"
bash "$S/ai-attribution-remover.sh" --only "$ALL" "$T/json.jpg" "$T/json-clean.jpg" >/dev/null
exists "a JSON-held credential produced a new file" "$T/json-clean.jpg"
is "a JSON-held credential is removed" "$(exiftool -a -G1 -s "$T/json-clean.jpg" 2>/dev/null | grep -c -E '^\[(JUMBF|CBOR|JSON)\]' || true)" 0

# A byte that is not valid UTF-8, here a Latin-1 copyright sign, in a UTF-8 locale.
mkdir -p "$T/latin"
cp "$T/bare.jpg" "$T/latin/good.jpg"
cp "$T/bare.jpg" "$T/latin/latin.jpg"
exiftool -q -overwrite_original -charset exif=latin -Copyright='© 2024 Example' "$T/latin/latin.jpg"
is "a non-UTF-8 byte does not stop a scan" "$(code env LC_ALL=en_US.UTF-8 bash "$S/ai-attribution-remover.sh" --scan "$T/latin")" 0
has "both files are still counted" "$(env LC_ALL=en_US.UTF-8 bash "$S/ai-attribution-remover.sh" --scan "$T/latin" 2>&1 || true)" "clean: 2"

# A file that cannot be read is never called clean.
mkdir -p "$T/broken"
cp "$T/ai.jpg" "$T/broken/ai.jpg"
: > "$T/broken/empty.jpg"
is "an unreadable file makes a scan exit 1" "$(code bash "$S/ai-attribution-remover.sh" --scan "$T/broken")" 1
brk_scan=$(bash "$S/ai-attribution-remover.sh" --scan "$T/broken" 2>&1 || true)
has "a scan counts it as unread" "$brk_scan" "unread: 1"
has "a scan does not count it as clean" "$brk_scan" "clean: 0"
has "a scan names the unread file" "$brk_scan" "unread $T/broken/empty.jpg :: "
is "an unreadable file makes a strip run exit 1" "$(code bash "$S/ai-attribution-remover.sh" --only "$ALL" "$T/broken" "$T/broken-dry" --dry-run)" 1
brk_run=$(bash "$S/ai-attribution-remover.sh" --only "$ALL" "$T/broken" "$T/broken-out" 2>&1 || true)
has "a strip run reports it as failed" "$brk_run" "failed $T/broken/empty.jpg could not be read"
has "a strip run does not call it clean" "$brk_run" "stripped 1, skipped-clean 0, failed 1"
exists "the readable file beside it is still written" "$T/broken-out/ai.jpg"
absent "nothing is written for the unreadable file" "$T/broken-out/empty.jpg"

# The folder that was named is read even when its own name starts with a dot.
mkdir -p "$T/.staging/sub" "$T/.staging/.cache"
cp "$T/ai.jpg" "$T/.staging/a.jpg"
cp "$T/ai.jpg" "$T/.staging/sub/b.jpg"
cp "$T/ai.jpg" "$T/.staging/.cache/c.jpg"
has "a dot-named source is read with --recursive" "$(bash "$S/ai-attribution-remover.sh" --scan "$T/.staging" --recursive)" "iptc-digital-source-type: 2"

finish
