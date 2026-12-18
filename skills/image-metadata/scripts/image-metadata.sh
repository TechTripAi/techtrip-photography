#!/usr/bin/env bash
# image-metadata.sh - print the metadata that is set, and whether Facebook
# or Instagram would flag the file from that metadata.
#
# Usage: image-metadata.sh <file> [--detail small|full]
#        image-metadata.sh <folder> [--recursive] [--detail small|full]
#                          [--report md --report-dir <dir> [--report-detail small|full]]
#
# A single file is printed on screen and nothing is written. A folder is
# printed on screen, each file as soon as it has been read. A markdown file
# is written only when --report and --report-dir are both given. It holds
# the same lines, laid out as markdown.
#
# --detail full, the default, prints every set tag. --detail small prints
# the verdict and then only the tags most people ask about, under five
# headings: ai, copyright, camera, shot and location. --report-detail sets
# the size of the markdown file apart from the screen. Without it the file
# is the size of the screen text.
#
# Unset tags are omitted by exiftool. Binary blobs and Camera Raw mask
# strokes are omitted here. A sibling .xmp is read, printed under its own
# heading, and never modified. The Facebook verdict is the image file. A
# sidecar is not part of that verdict. A file exiftool cannot read gets the
# verdict "unknown", never "no".
#
# Exit codes: 0 done; 1 a file could not be read, or there was no image;
# 2 usage; 3 exiftool is missing.
set -eu
# Metadata is bytes, and not always valid UTF-8: a Latin-1 copyright sign in
# an EXIF field is common. In a UTF-8 locale awk, sed and tr stop on such a
# byte, so everything here runs in the C locale.
LC_ALL=C; export LC_ALL
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
. "$SCRIPT_DIR/lib/common.sh"

usage() {
    echo "usage: image-metadata.sh <file> [--detail small|full]" >&2
    echo "       image-metadata.sh <folder> [--recursive] [--detail small|full]" >&2
    echo "                         [--report md --report-dir <dir> [--report-detail small|full]]" >&2
    exit 2
}

src=""; depth=top; report=""; report_dir=""; detail=full; report_detail=""
while [ $# -gt 0 ]; do
    case "$1" in
        --recursive)  depth=all; shift ;;
        --report)     [ $# -ge 2 ] || usage; report="$2"; shift 2 ;;
        --report-dir) [ $# -ge 2 ] || usage; report_dir="$2"; shift 2 ;;
        --detail)     [ $# -ge 2 ] || usage; detail="$2"; shift 2 ;;
        --report-detail) [ $# -ge 2 ] || usage; report_detail="$2"; shift 2 ;;
        -*)           usage ;;
        *) if [ -z "$src" ]; then src="$1"; else usage; fi; shift ;;
    esac
done
[ -n "$src" ] || usage
case "$report" in ""|md) ;; *) usage ;; esac
case "$detail" in small|full) ;; *) usage ;; esac
case "$report_detail" in ""|small|full) ;; *) usage ;; esac
if [ -n "$report_detail" ] && [ -z "$report" ]; then usage; fi
if [ -z "$report_detail" ]; then report_detail="$detail"; fi
if [ -n "$report" ] && [ -z "$report_dir" ]; then
    echo "image-metadata: a folder report needs --report-dir" >&2
    exit 2
fi
if [ -z "$report" ] && [ -n "$report_dir" ]; then usage; fi
[ -e "$src" ] || { echo "image-metadata: not found: $src" >&2; exit 2; }
if [ -d "$src" ]; then
    mode=dir
    src="$(cd "$src" && pwd -P)"
elif [ -f "$src" ]; then
    mode=file
    src="$(cd "$(dirname "$src")" && pwd -P)/$(basename "$src")"
    if [ "$depth" = all ] || [ -n "$report" ]; then
        echo "image-metadata: a single file is printed on screen" >&2
        exit 2
    fi
else
    echo "image-metadata: not a file or folder: $src" >&2
    exit 2
fi

bash "$SCRIPT_DIR/preflight.sh" --quiet || exit $?

# read_dump <path> <dump>: exiftool's set tags into <dump>. DUMP_OK is 0
# when exiftool reported a failure.
read_dump() {
    DUMP_OK=1
    exiftool -m -a -G1 -s "$1" > "$2" 2>/dev/null || DUMP_OK=0
}

# judge: read WORK/dump with lib/classify.awk. Sets FB to yes, no or
# unknown, sets ERR to exiftool's error or to nothing, and writes the lines
# that go under the verdict to WORK/verdict.
#
# yes is a statement of generative AI in a place Meta has said it reads: one
# of the three generative source types, in the IPTC field or in a Content
# Credentials record, or an Adobe generative tool named in that record. An
# algorithmic source type that is not generative, and a record that names
# Topaz and states no generative source, are printed as "unconfirmed":
# nothing published ties them to a label, so they are shown and not counted.
judge() {
    FB=no; ERR=""
    j_c2pa=0; j_c2pa_alg=0; j_c2pa_topaz=0; j_prov=0; j_ai=0; j_topaz=0; j_noted=0
    : > "$WORK/verdict"
    : > "$WORK/dst"
    : > "$WORK/alg"
    awk -f "$SCRIPT_DIR/lib/classify.awk" "$WORK/dump" > "$WORK/class"
    while IFS= read -r line; do
        key="${line%%=*}"; val="${line#*=}"
        case "$key" in
            c2pa_ai) j_c2pa=1 ;;
            c2pa_alg) j_c2pa_alg=1 ;;
            c2pa_topaz) j_c2pa_topaz=1 ;;
            dst_ai)  printf '%s\n' "reason: iptc-digital-source-type $val" >> "$WORK/dst" ;;
            dst_alg) printf '%s\n' "unconfirmed: iptc-digital-source-type $val" >> "$WORK/alg" ;;
            prov)    j_prov=1 ;;
            ai)      j_ai=1 ;;
            topaz)   j_topaz=1 ;;
            noted)   j_noted=1 ;;
            error)   ERR="$val" ;;
        esac
    done < "$WORK/class"
    if [ "$DUMP_OK" = 0 ] && [ -z "$ERR" ]; then ERR="exiftool could not read this file"; fi
    if [ "$j_c2pa" = 1 ]; then
        FB=yes
        printf '%s\n' "reason: content-credentials" >> "$WORK/verdict"
    fi
    if [ -s "$WORK/dst" ]; then
        FB=yes
        cat "$WORK/dst" >> "$WORK/verdict"
    fi
    # A file that could not be read has not been shown to be clean.
    if [ -n "$ERR" ] && [ "$FB" = no ]; then FB=unknown; fi
    if [ "$j_c2pa" = 0 ] && [ "$j_c2pa_alg" = 1 ]; then
        printf '%s\n' "unconfirmed: content-credentials algorithmic-source-type" >> "$WORK/verdict"
    fi
    if [ "$j_c2pa" = 0 ] && [ "$j_c2pa_topaz" = 1 ]; then
        printf '%s\n' "unconfirmed: content-credentials topaz" >> "$WORK/verdict"
    fi
    cat "$WORK/alg" >> "$WORK/verdict"
    if [ "$j_prov" = 1 ];  then printf '%s\n' "not-a-flag: provenance" >> "$WORK/verdict"; fi
    if [ "$j_ai" = 1 ];    then printf '%s\n' "not-a-flag: ai-system" >> "$WORK/verdict"; fi
    if [ "$j_topaz" = 1 ]; then printf '%s\n' "not-a-flag: topaz-history" >> "$WORK/verdict"; fi
    if [ "$j_noted" = 1 ]; then printf '%s\n' "not-a-flag: retouch-fill-method" >> "$WORK/verdict"; fi
    if [ -n "$ERR" ]; then printf '%s\n' "error: $ERR" >> "$WORK/verdict"; fi
    return 0
}

# print_fields <detail> <dump>: the tags of a dump, at the size asked for.
print_fields() {
    if [ "$1" = small ]; then small_fields "$2"; else full_fields "$2"; fi
}

# full_fields <dump>: every set tag, without binary blobs or Camera Raw mask
# strokes.
full_fields() {
    awk '
        $0 == "" { next }
        index($0, "(Binary data") > 0 { next }
        {
            tag = $0
            sub(/^\[[^]]*\][ \t]*/, "", tag)
            sub(/[ \t]*:.*$/, "", tag)
            if (index(tag, "Dabs") > 0) { omitted = 1; next }
            print
        }
        END { if (omitted) print "Camera Raw mask strokes omitted." }
    ' "$1"
}

# small_fields <dump>: the tags most people ask about, under five headings.
# A heading is printed only when one of its tags is set, and the headings
# with nothing set are named in one "not set:" line. A tag that several
# groups carry is printed once. Inside a Content Credentials record the
# fields that name the action, the tool, the claim generator and the source
# type are kept, each value once.
small_fields() {
    awk '
        function add(cat, name) { n_in[cat]++; ord[cat, n_in[cat]] = name; cat_of[name] = cat }
        function drop(name) { if (name in line) delete line[name] }
        BEGIN {
            ncat = split("ai copyright camera shot location", cats, " ")
            add("ai", "DigitalSourceType"); add("ai", "Software"); add("ai", "CreatorTool")
            add("ai", "HistorySoftwareAgent"); add("ai", "AISystemUsed")
            add("ai", "AIPromptInformation"); add("ai", "Provenance")
            add("copyright", "Artist"); add("copyright", "Creator"); add("copyright", "By-line")
            add("copyright", "Copyright"); add("copyright", "CopyrightNotice")
            add("copyright", "Rights"); add("copyright", "Credit")
            add("copyright", "UsageTerms"); add("copyright", "WebStatement")
            add("copyright", "Marked")
            add("camera", "Make"); add("camera", "Model"); add("camera", "LensModel")
            add("camera", "Lens"); add("camera", "LensID")
            add("shot", "DateTimeOriginal"); add("shot", "CreateDate")
            add("shot", "ExposureTime"); add("shot", "FNumber"); add("shot", "ISO")
            add("shot", "FocalLength"); add("shot", "ExposureCompensation")
            add("shot", "ExposureProgram"); add("shot", "MeteringMode")
            add("shot", "Flash"); add("shot", "WhiteBalance")
            add("location", "GPSPosition"); add("location", "GPSLatitude")
            add("location", "GPSLongitude"); add("location", "GPSAltitude")
            add("location", "Sublocation"); add("location", "Location")
            add("location", "City"); add("location", "State")
            add("location", "Province-State"); add("location", "Country")
            add("location", "Country-PrimaryLocationName")
        }
        substr($0, 1, 1) != "[" { next }
        index($0, "(Binary data") > 0 { next }
        {
            close_at = index($0, "]")
            if (close_at < 3) next
            group = substr($0, 2, close_at - 2)
            rest = substr($0, close_at + 1)
            sub(/^[ \t]+/, "", rest)
            colon = index(rest, ":")
            if (colon < 2) next
            tag = substr(rest, 1, colon - 1)
            sub(/[ \t]+$/, "", tag)
            value = substr(rest, colon + 1)
            sub(/^[ \t]+/, "", value)
            if (tag == "" || value == "") next
            if (group == "JUMBF" || group == "CBOR" || group == "JSON") {
                if (tolower(tag) ~ /softwareagent(name)?$|digitalsourcetype$|generator_infoname$|^claim_generator$|^generator-info|acrvalue$|actionsdescription$|actionsaction$/ && !((tag, value) in seen)) {
                    seen[tag, value] = 1
                    extra[++n_extra] = $0
                }
                next
            }
            if (tag ~ /^(Remove|Retouch)Areas?Fill_method$/) {
                if (!((tag, value) in seen)) { seen[tag, value] = 1; extra[++n_extra] = $0 }
                next
            }
            # Camera Raw settings reuse names such as WhiteBalance.
            if (group == "XMP-crs") next
            if (!(tag in cat_of)) next
            # The Composite GPS tags carry the hemisphere, so they win.
            if (!(tag in line) || (tag ~ /^GPS/ && group == "Composite")) { line[tag] = $0; val[tag] = value }
        }
        END {
            if ("LensModel" in line) { drop("Lens"); drop("LensID") }
            else if ("Lens" in line) drop("LensID")
            if ("DateTimeOriginal" in line) drop("CreateDate")
            if ("GPSPosition" in line) { drop("GPSLatitude"); drop("GPSLongitude") }
            for (c = 1; c <= ncat; c++) {
                cat = cats[c]
                n_out = 0
                for (i = 1; i <= n_in[cat]; i++) {
                    name = ord[cat, i]
                    if (!(name in line)) continue
                    # The same owner is often written into several fields.
                    if (cat == "copyright") {
                        if ((cat, val[name]) in said) continue
                        said[cat, val[name]] = 1
                    }
                    out[++n_out] = line[name]
                }
                if (cat == "ai") for (i = 1; i <= n_extra; i++) out[++n_out] = extra[i]
                if (n_out == 0) { unset = (unset == "" ? cat : unset ", " cat); continue }
                print cat ":"
                for (i = 1; i <= n_out; i++) print out[i]
            }
            # A heading with nothing under it is named, so a missing
            # copyright or location reads as missing and not as left out.
            if (unset != "") print "not set: " unset
        }
    ' "$1"
}

split_base() {
    case "$1" in
        *.*) EXT="${1##*.}"; STEM="${1%.*}" ;;
        *) EXT=""; STEM="$1" ;;
    esac
}

# show_side <candidate>: print a sidecar under its own heading. A candidate
# that is the source itself, or a sidecar already shown under another
# spelling of its name, is skipped. WORK/sides holds the ones shown for the
# current file.
show_side() {
    [ -n "$1" ] && [ -f "$1" ] || return 0
    if [ "$1" -ef "$f" ]; then return 0; fi
    while IFS= read -r shown <&4; do
        if [ "$1" -ef "$shown" ]; then return 0; fi
    done 4< "$WORK/sides"
    printf '%s\n' "$1" >> "$WORK/sides"
    printf '%s\n' "sidecar: $1"
    printf '%s\n' "A sidecar is not part of the Facebook or Instagram verdict."
    read_dump "$1" "$WORK/sdump"
    print_fields "$SIZE" "$WORK/sdump"
    return 0
}

# section <detail>: this file's section, at that size, on stdout.
section() {
    SIZE="$1"
    : > "$WORK/sides"
    printf '%s\n' "file: $f"
    printf '%s\n' "facebook-instagram: $FB"
    cat "$WORK/verdict"
    print_fields "$SIZE" "$WORK/dump"
    show_side "$f.xmp"
    show_side "$f.XMP"
    if [ -n "$EXT" ]; then
        show_side "$dir/$STEM.xmp"
        show_side "$dir/$STEM.XMP"
    fi
    printf '\n'
}

# one_file <path>: write this file's section to WORK/section, and to
# WORK/rsection at the report's size when that is a different size.
one_file() {
    f="$1"
    read_dump "$f" "$WORK/dump"
    judge
    case "$FB" in
        yes) n_yes=$((n_yes + 1)) ;;
        no)  n_no=$((n_no + 1)) ;;
        *)   n_unknown=$((n_unknown + 1)) ;;
    esac
    if [ -n "$ERR" ]; then n_err=$((n_err + 1)); fi
    n_files=$((n_files + 1))
    dir="$(dirname "$f")"
    split_base "$(basename "$f")"
    section "$detail" > "$WORK/section"
    if [ -n "$report" ] && [ "$report_detail" != "$detail" ]; then
        section "$report_detail" > "$WORK/rsection"
    fi
    return 0
}

# as_markdown: the screen text on stdin, laid out as markdown. Each file
# gets a heading, its verdict lines become a list, and its tags go in a
# fenced block so a viewer keeps one tag to a line.
as_markdown() {
    awk '
        function put(s) { print s; blank = (s == "") }
        function gap() { if (!blank) put("") }
        function shut() { if (fenced) { put("```"); fenced = 0 } }
        NR == 1 { put("# Image metadata"); gap(); put($0); next }
        /^file: / { shut(); gap(); put("## `" substr($0, 7) "`"); gap(); next }
        /^sidecar: / { shut(); gap(); put("### Sidecar `" substr($0, 10) "`"); gap(); next }
        /^(facebook-instagram|reason|unconfirmed|not-a-flag|error): / { shut(); put("- " $0); next }
        /^(ai|copyright|camera|shot|location):$/ { shut(); gap(); put("**" substr($0, 1, length($0) - 1) "**"); next }
        /^\[/ { if (!fenced) { gap(); put("```text"); fenced = 1 } put($0); next }
        $0 == "" { shut(); gap(); next }
        { shut(); gap(); put($0) }
        END { shut() }
    '
}

work_new
trap work_clean EXIT

: > "$WORK/list"
if [ "$mode" = file ]; then
    printf '%s\n' "$src" > "$WORK/list"
else
    # -mindepth 1 keeps the dot-folder rule off the folder that was named:
    # a source such as ".staging" is read, a dot folder inside it is not.
    if [ "$depth" = all ]; then
        find "$src" -mindepth 1 -type d -name '.*' -prune -o -type f ! -name '.*' -print > "$WORK/found"
    else
        find "$src" -maxdepth 1 -type f ! -name '.*' -print > "$WORK/found"
    fi
    awk '{ name = tolower($0) } name ~ /\.(jpg|jpeg|png|tif|tiff|heic|heif|webp|avif|dng)$/' "$WORK/found" \
        | sort -f > "$WORK/list"
fi
count="$(wc -l < "$WORK/list" | tr -d ' ')"
if [ "$count" = 0 ]; then
    echo "image-metadata: no images in $src" >&2
    exit 1
fi
if [ -n "$report" ]; then
    mkdir -p "$report_dir" || { echo "image-metadata: cannot create $report_dir" >&2; exit 1; }
fi

# Each file is printed as soon as it is read, so a long folder shows its
# progress and a run that is cut short still leaves what it finished. BODY
# keeps the text for the report, which is the second file when the report
# is a different size from the screen.
BODY="$WORK/body"
: > "$BODY"
say() {
    cat "$1"
    if [ -n "$report" ]; then cat "${2:-$1}" >> "$BODY"; fi
    return 0
}

printf '%s\n\n' "Facebook and Instagram read a Content Credentials record and an IPTC digital source type. This is that metadata, not a guess about a pixel classifier." > "$WORK/section"
say "$WORK/section"
n_files=0; n_yes=0; n_no=0; n_unknown=0; n_err=0
while IFS= read -r path <&3; do
    [ -n "$path" ] || continue
    one_file "$path"
    if [ -n "$report" ] && [ "$report_detail" != "$detail" ]; then
        say "$WORK/section" "$WORK/rsection"
    else
        say "$WORK/section"
    fi
done 3< "$WORK/list"
printf 'image-metadata: files %d, facebook-instagram yes %d, no %d, unknown %d\n' \
    "$n_files" "$n_yes" "$n_no" "$n_unknown" > "$WORK/section"
say "$WORK/section"
if [ -n "$report" ]; then
    rep="$(unique_path "$report_dir/metadata-report" md)"
    as_markdown < "$BODY" | write_new "$rep" || { echo "image-metadata: cannot write $rep" >&2; exit 1; }
    printf 'report: %s\n' "$rep"
fi
if [ "$n_err" -gt 0 ]; then exit 1; fi
exit 0
