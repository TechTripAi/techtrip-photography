#!/usr/bin/env bash
# End-to-end test of image-metadata on synthetic images.
# Everything is built under a fresh mktemp directory; no photograph is stored
# in this repository. Deletes nothing; the OS temp cleaner owns the directory.
# The report needs exiftool. Where it is absent, the test only checks that
# preflight says so.
# Exit 0 when every assertion holds.
set -eu
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
S="$HERE/../skills/image-metadata/scripts"
T="$(mktemp -d "${TMPDIR:-/tmp}/ttph-meta.XXXXXX")"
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
finish() { echo; if [ "$fails" -gt 0 ]; then echo "$fails failure(s)"; exit 1; else echo "all passed"; exit 0; fi; }

is "no arguments is a usage error" "$(code bash "$S/image-metadata.sh")" 2

if ! command -v exiftool >/dev/null 2>&1; then
    is "preflight exits 3 when exiftool is absent" "$(code bash "$S/preflight.sh" --quiet)" 3
    finish
fi
is "preflight is ready" "$(code bash "$S/preflight.sh" --quiet)" 0
mkdir -p "$T/nobin" "$T/linuxbin"
if PATH="$T/nobin:/usr/bin:/bin" command -v exiftool >/dev/null 2>&1; then
    printf 'skip  exiftool is on the base PATH; did not retest the missing-tool exit\n'
else
    is "preflight exits 3 when exiftool is hidden" "$(PATH="$T/nobin:/usr/bin:/bin" bash "$S/preflight.sh" --quiet >/dev/null 2>&1; printf '%s' $?)" 3
    # A stand-in uname and apt-get make this system look like Debian.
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
    """parts: (kind, label, data), kind "cbor" or "json", inside one c2pa store."""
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
write("c2pa.jpg", [("cbor", "c2pa.actions.v2", {
    "digitalSourceType": iptc + "compositeWithTrainedAlgorithmicMedia",
    "softwareAgent": "Adobe Firefly"})])
# The shape a real record has: the tool is named inside the actions list.
write("nested.jpg", [("cbor", "c2pa.actions.v2", {"actions": [{
    "action": "c2pa.edited", "softwareAgent": {"name": "Adobe Firefly"}}]})])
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
# The fields a Lightroom Classic 15.5.1 generative remove writes.
write("lightroom.jpg", [
    ("cbor", "c2pa.actions.v2", {"actions": [{
        "action": "c2pa.edited", "softwareAgent": {"name": "Adobe Remove Object", "version": "1"},
        "parameters": {"com.adobe.acr.value": "Healing changed, Uses GenAI"},
        "digitalSourceType": iptc + "compositeWithTrainedAlgorithmicMedia"}]}),
    ("cbor", "c2pa.claim.v2", {"claim_generator_info": [{"name": "Adobe Lightroom Classic", "version": "15.5.1"}]})])
# A record that names Topaz and states no generative source type.
write("topaz-record.jpg", [("cbor", "c2pa.claim.v2", {
    "claim_generator_info": [{"name": "Topaz Photo", "version": "1.7.0"}]})])
# A record whose source type is algorithmic and not generative.
write("enhanced-record.jpg", [("cbor", "c2pa.actions.v2", {"actions": [{
    "action": "c2pa.edited", "digitalSourceType": iptc + "algorithmicallyEnhanced"}]})])
open(out + "/plain.jpg", "wb").write(jpeg)
open(out + "/bare.jpg", "wb").write(jpeg)
PY

AI="http://cv.iptc.org/newscodes/digitalsourcetype/compositeWithTrainedAlgorithmicMedia"
CAP="http://cv.iptc.org/newscodes/digitalsourcetype/digitalCapture"
exiftool -q -overwrite_original -Make=KeptMake "$T/plain.jpg"
exiftool -q -overwrite_original -XMP-iptcExt:DigitalSourceType="$AI" -Make=KeptMake "$T/plain.jpg"
cp "$T/plain.jpg" "$T/ai.jpg"
exiftool -q -overwrite_original -XMP-iptcExt:DigitalSourceType="$CAP" -Make=KeptMake "$T/plain.jpg"
cp "$T/plain.jpg" "$T/noted.jpg"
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
exiftool -q -overwrite_original -Make=KeptMake "$T/noted.jpg"

before=$(sum "$T/plain.jpg")
out=$(bash "$S/image-metadata.sh" "$T/plain.jpg")
is "source unchanged" "$(sum "$T/plain.jpg")" "$before"
has "set Make is printed" "$out" "KeptMake"
hasnt "unset Model is omitted" "$out" "Model"
has "a capture is not a Facebook flag" "$out" "facebook-instagram: no"
has "the limit of the verdict is stated" "$out" "not a guess about a pixel classifier"
is "a single file refuses a report" "$(code bash "$S/image-metadata.sh" "$T/plain.jpg" --report md --report-dir "$T/reports")" 2
absent "a refused report writes nothing" "$T/reports"

ai=$(bash "$S/image-metadata.sh" "$T/ai.jpg")
has "a generative source type is a Facebook flag" "$ai" "facebook-instagram: yes"
has "the IPTC value is the reason" "$ai" "reason: iptc-digital-source-type $AI"

c2=$(bash "$S/image-metadata.sh" "$T/c2pa.jpg")
has "an AI content credential is a Facebook flag" "$c2" "facebook-instagram: yes"
has "content credentials are the reason" "$c2" "reason: content-credentials"

# Lightroom Classic 15.5.1 writes the same note under crs:RemoveAreas.
cp "$T/plain.jpg" "$T/removed.jpg"
sed 's/RetouchAreas/RemoveAreas/g' "$T/noted.xmp" > "$T/removed.xmp"
exiftool -q -overwrite_original "-xmp<=$T/removed.xmp" "$T/removed.jpg"
has "the fill note is read under its current name" "$(bash "$S/image-metadata.sh" "$T/removed.jpg")" "not-a-flag: retouch-fill-method"
note_before=$(sum "$T/noted.jpg")
note=$(bash "$S/image-metadata.sh" "$T/noted.jpg")
has "a Firefly retouch is not a Facebook flag" "$note" "facebook-instagram: no"
has "a Firefly retouch is named as not a flag" "$note" "not-a-flag: retouch-fill-method"
is "noted source unchanged" "$(sum "$T/noted.jpg")" "$note_before"

# What a Content Credentials record says, field by field.
nest=$(bash "$S/image-metadata.sh" "$T/nested.jpg")
has "a tool named inside the actions is a flag" "$nest" "facebook-instagram: yes"
title=$(bash "$S/image-metadata.sh" "$T/title.jpg")
has "a tool's name in a title is not a flag" "$title" "facebook-instagram: no"
hasnt "a title gives no reason" "$title" "reason:"
has "the title is still printed" "$title" "firefly at dusk.jpg"
js=$(bash "$S/image-metadata.sh" "$T/json.jpg")
has "a source type in a JSON box is a flag" "$js" "facebook-instagram: yes"
has "a JSON box names content credentials" "$js" "reason: content-credentials"
hy=$(bash "$S/image-metadata.sh" "$T/hyphen.jpg")
has "a hyphenated field name is still read" "$hy" "facebook-instagram: yes"
lr=$(bash "$S/image-metadata.sh" "$T/lightroom.jpg")
has "a Lightroom generative remove record is a flag" "$lr" "facebook-instagram: yes"
has "its reason is content credentials" "$lr" "reason: content-credentials"

# Only a statement of generative AI is a yes. Marks that no source ties to a
# label are printed as unconfirmed and are not counted.
ENH="http://cv.iptc.org/newscodes/digitalsourcetype/algorithmicallyEnhanced"
cp "$T/bare.jpg" "$T/enhanced.jpg"
exiftool -q -overwrite_original -XMP-iptcExt:DigitalSourceType="$ENH" "$T/enhanced.jpg"
enh=$(bash "$S/image-metadata.sh" "$T/enhanced.jpg")
has "an enhancement source type is not a yes" "$enh" "facebook-instagram: no"
has "an enhancement source type is printed as unconfirmed" "$enh" "unconfirmed: iptc-digital-source-type $ENH"
hasnt "an enhancement source type gives no reason" "$enh" "reason:"
enr=$(bash "$S/image-metadata.sh" "$T/enhanced-record.jpg")
has "an enhancement record is not a yes" "$enr" "facebook-instagram: no"
has "an enhancement record is printed as unconfirmed" "$enr" "unconfirmed: content-credentials algorithmic-source-type"
tzr=$(bash "$S/image-metadata.sh" "$T/topaz-record.jpg")
has "a record that only names Topaz is not a yes" "$tzr" "facebook-instagram: no"
has "a record that only names Topaz is printed as unconfirmed" "$tzr" "unconfirmed: content-credentials topaz"

# A byte that is not valid UTF-8, here a Latin-1 copyright sign, in a UTF-8 locale.
mkdir -p "$T/latin"
cp "$T/bare.jpg" "$T/latin/good.jpg"
cp "$T/bare.jpg" "$T/latin/latin.jpg"
exiftool -q -overwrite_original -charset exif=latin -Copyright='© 2024 Example' "$T/latin/latin.jpg"
is "a non-UTF-8 byte does not stop the run" "$(code env LC_ALL=en_US.UTF-8 bash "$S/image-metadata.sh" "$T/latin")" 0
lat=$(env LC_ALL=en_US.UTF-8 bash "$S/image-metadata.sh" "$T/latin" 2>&1 || true)
has "every file is still reported beside it" "$lat" "image-metadata: files 2, facebook-instagram yes 0, no 2, unknown 0"
# grep in a UTF-8 locale skips a line that holds such a byte, so this one counts in C.
is "the field with that byte is printed" "$(printf '%s\n' "$lat" | LC_ALL=C grep -c '2024 Example')" 1

# A file that cannot be read is unknown, never no.
mkdir -p "$T/broken"
cp "$T/ai.jpg" "$T/broken/ai.jpg"
: > "$T/broken/empty.jpg"
is "an unreadable file makes the run exit 1" "$(code bash "$S/image-metadata.sh" "$T/broken")" 1
brk=$(bash "$S/image-metadata.sh" "$T/broken" 2>&1 || true)
has "an unreadable file is unknown" "$brk" "facebook-instagram: unknown"
has "an unreadable file carries the error" "$brk" "error: "
has "the readable file beside it is still judged" "$brk" "image-metadata: files 2, facebook-instagram yes 1, no 0, unknown 1"
is "a single unreadable file exits 1" "$(code bash "$S/image-metadata.sh" "$T/broken/empty.jpg")" 1

# Sidecars: an upper-case name is found once, and a sidecar is not its own sidecar.
mkdir -p "$T/side"
cp "$T/plain.jpg" "$T/side/IMG_1.JPG"
cp "$T/noted.xmp" "$T/side/IMG_1.XMP"
side_sum=$(sum "$T/side/IMG_1.XMP")
side=$(bash "$S/image-metadata.sh" "$T/side/IMG_1.JPG")
is "an upper-case sidecar is shown once" "$(printf '%s\n' "$side" | grep -c '^sidecar: ')" 1
has "a sidecar is kept out of the verdict" "$side" "A sidecar is not part of the Facebook or Instagram verdict."
has "a sidecar note does not change the verdict" "$side" "facebook-instagram: no"
is "sidecar unchanged" "$(sum "$T/side/IMG_1.XMP")" "$side_sum"
alone=$(bash "$S/image-metadata.sh" "$T/side/IMG_1.XMP")
hasnt "a sidecar given as the source is not repeated" "$alone" "sidecar: "

mkdir -p "$T/batch"
cp "$T/plain.jpg" "$T/batch/plain.jpg"
cp "$T/ai.jpg" "$T/batch/blue sky.jpg"
plain_sum=$(sum "$T/batch/plain.jpg")
sky_sum=$(sum "$T/batch/blue sky.jpg")
bash "$S/image-metadata.sh" "$T/batch" --report md --report-dir "$T/reports" > "$T/screen.txt"
exists "folder report was written" "$T/reports/metadata-report.md"
rep=$(cat "$T/reports/metadata-report.md")
has "folder report keeps a space in the name" "$rep" "blue sky.jpg"
has "folder report includes the flag" "$rep" "facebook-instagram: yes"
has "screen matches the report" "$(cat "$T/screen.txt")" "facebook-instagram: yes"
has "the report has a title" "$rep" "# Image metadata"
has "the report has a heading for each file" "$rep" '## `'"$T"'/batch/blue sky.jpg`'
has "the report keeps tags one to a line" "$rep" '```text'
absent "report directory has no image" "$T/reports/plain.jpg"
is "folder source unchanged" "$(sum "$T/batch/plain.jpg")" "$plain_sum"
is "named source unchanged" "$(sum "$T/batch/blue sky.jpg")" "$sky_sum"
first_sum=$(sum "$T/reports/metadata-report.md")
bash "$S/image-metadata.sh" "$T/batch" --report md --report-dir "$T/reports" >/dev/null
exists "a second report takes the next free name" "$T/reports/metadata-report-2.md"
is "the first report is not replaced" "$(sum "$T/reports/metadata-report.md")" "$first_sum"
screen_only=$(bash "$S/image-metadata.sh" "$T/batch")
absent "a folder without a report writes nothing" "$T/batch/metadata-report.md"
has "a folder without a report is still on screen" "$screen_only" "image-metadata: files 2, facebook-instagram yes 1, no 1"

# The small report: the verdict, then the tags most people ask about.
mkdir -p "$T/sized"
cp "$T/ai.jpg" "$T/sized/shot.jpg"
exiftool -q -overwrite_original -Model=KeptModel -Artist="Example Owner" \
    -Copyright="Example Owner" -XMP-dc:Rights="All rights kept" -ISO=400 \
    -ExposureTime=1/250 -FNumber=4 -GPSLatitude=10 -GPSLatitudeRef=N \
    -GPSLongitude=20 -GPSLongitudeRef=E "$T/sized/shot.jpg"
cp "$T/plain.jpg" "$T/sized/bare.jpg"
small=$(bash "$S/image-metadata.sh" "$T/sized/shot.jpg" --detail small)
has "the small report keeps the verdict" "$small" "facebook-instagram: yes"
has "the small report keeps the reason" "$small" "reason: iptc-digital-source-type $AI"
is "the small report has an ai heading" "$(printf '%s\n' "$small" | grep -c '^ai:$')" 1
has "the small report shows the source type" "$small" "DigitalSourceType"
is "the small report has a camera heading" "$(printf '%s\n' "$small" | grep -c '^camera:$')" 1
has "the small report shows the camera" "$small" "KeptModel"
is "the small report has a shot heading" "$(printf '%s\n' "$small" | grep -c '^shot:$')" 1
has "the small report shows the shutter speed" "$small" "1/250"
is "the small report has a copyright heading" "$(printf '%s\n' "$small" | grep -c '^copyright:$')" 1
is "an owner written into two fields is shown once" "$(printf '%s\n' "$small" | grep -c 'Example Owner')" 1
has "a different rights line is still shown" "$small" "All rights kept"
is "the small report has a location heading" "$(printf '%s\n' "$small" | grep -c '^location:$')" 1
has "the location carries the hemisphere" "$small" "GPSPosition"
hasnt "the small report leaves out file details" "$small" "FileType"
hasnt "the small report says nothing is unset when all are set" "$small" "not set:"
bare=$(bash "$S/image-metadata.sh" "$T/sized/bare.jpg" --detail small)
has "headings with nothing set are named" "$bare" "not set: copyright, shot, location"
full=$(bash "$S/image-metadata.sh" "$T/sized/shot.jpg" --detail full)
has "the full report keeps file details" "$full" "FileType"
is "full is the default" "$(bash "$S/image-metadata.sh" "$T/sized/shot.jpg" | grep -c 'FileType ')" "$(printf '%s\n' "$full" | grep -c 'FileType ')"
is "an unknown detail is a usage error" "$(code bash "$S/image-metadata.sh" "$T/sized/shot.jpg" --detail tiny)" 2
is "--report-detail needs a report" "$(code bash "$S/image-metadata.sh" "$T/sized" --report-detail small)" 2
# The screen and the markdown file can be different sizes.
bash "$S/image-metadata.sh" "$T/sized" --detail small --report md --report-dir "$T/sized-a" --report-detail full > "$T/sized-screen.txt"
hasnt "a small screen leaves out file details" "$(cat "$T/sized-screen.txt")" "FileType"
has "a full report beside it keeps them" "$(cat "$T/sized-a/metadata-report.md")" "FileType"
has "the full report still has the verdict" "$(cat "$T/sized-a/metadata-report.md")" "- facebook-instagram: yes"
bash "$S/image-metadata.sh" "$T/sized" --detail small --report md --report-dir "$T/sized-b" >/dev/null
srep=$(cat "$T/sized-b/metadata-report.md")
hasnt "the report follows the screen size when none is given" "$srep" "FileType"
has "a small report sets each heading in bold" "$srep" '**camera**'
has "a small report keeps tags in a fenced block" "$srep" '```text'
bash "$S/image-metadata.sh" "$T/sized" --report md --report-dir "$T/sized-c" --report-detail small > "$T/sized-full.txt"
has "a full screen keeps file details" "$(cat "$T/sized-full.txt")" "FileType"
hasnt "a small report beside it leaves them out" "$(cat "$T/sized-c/metadata-report.md")" "FileType"

# Subfolders are read only when asked, and a dot folder inside is skipped.
mkdir -p "$T/batch/nested" "$T/batch/.cache"
cp "$T/plain.jpg" "$T/batch/nested/deep.jpg"
cp "$T/plain.jpg" "$T/batch/.cache/hidden.jpg"
has "subfolders are left alone by default" "$(bash "$S/image-metadata.sh" "$T/batch")" "image-metadata: files 2,"
deep=$(bash "$S/image-metadata.sh" "$T/batch" --recursive)
has "--recursive reads a subfolder" "$deep" "image-metadata: files 3,"
hasnt "--recursive skips a dot folder" "$deep" "hidden.jpg"
# The folder that was named is read even when its own name starts with a dot.
mkdir -p "$T/.staging/sub" "$T/none"
cp "$T/plain.jpg" "$T/.staging/a.jpg"
cp "$T/plain.jpg" "$T/.staging/sub/b.jpg"
has "a dot-named source is read with --recursive" "$(bash "$S/image-metadata.sh" "$T/.staging" --recursive)" "image-metadata: files 2,"
is "a folder with no image exits 1" "$(code bash "$S/image-metadata.sh" "$T/none")" 1

finish
