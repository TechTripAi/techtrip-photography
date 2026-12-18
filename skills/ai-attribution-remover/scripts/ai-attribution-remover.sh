#!/usr/bin/env bash
# ai-attribution-remover.sh - scan for AI attribution, and write a new image
# only when a mark the remover clears is present.
#
# Usage: ai-attribution-remover.sh --scan <source> [options]
#        ai-attribution-remover.sh <source> <dest> [options]
#
#   --scan               report marks and write no image. A report file is
#                        written only when --report-dir is also given.
#   <source>             one image file, or a folder of images
#   <dest>               for a file: the new file's path, or a folder to put
#                        <name>-clean.<ext> in. For a folder: the folder the
#                        new files go in, with the same relative names.
#                        Not used with --scan.
#   --recursive          also read subfolders; each output keeps that path
#                        under <dest>
#   --dry-run            say what would happen; write nothing. Not used with
#                        --scan.
#   --only <list>        comma-separated classes to clear: c2pa, iptc,
#                        history. One choice for the whole run. Required for
#                        a write and for a dry run: with no choice named,
#                        nothing is cleared and the run is refused. Not used
#                        with --scan. pick-marks.sh prints the list the user
#                        ticked.
#   --report <md|csv>    also write a report file
#   --report-dir <dir>   where the report goes (default, when writing images:
#                        the destination folder, or the new file's folder).
#                        Required when --scan and --report are both set.
#
# A file is written only when Photoshop, Lightroom or Topaz Photo attribution
# is found in the image or in a sibling .xmp sidecar. The sidecar is read and
# never modified, and it is not copied beside the new file. Camera data,
# location, caption, copyright, the photographer credit and a non-AI tool
# name stay. Detail is in references/ai-attribution-remover.md.
#
# The output path is never the source path. If the chosen name already
# exists, the next free name (-2, -3, ...) is used. Nothing is replaced.
#
# What it never does: change, move or delete a source or a sidecar; replace
# an existing file; remove anything but temp files this run made; install
# anything; send anything off the machine.
#
# A file exiftool cannot read is never called clean: a scan counts it as
# unread, and a strip run reports it as failed.
#
# Exit codes: 0 done, nothing failed; 1 at least one file failed or could
# not be read, or no images; 2 usage, including a destination that is the
# source and a write with no --only; 3 exiftool is missing.
set -eu
# Metadata is bytes, and not always valid UTF-8: a Latin-1 copyright sign in
# an EXIF field is common. In a UTF-8 locale awk, sed and tr stop on such a
# byte, so everything here runs in the C locale.
LC_ALL=C; export LC_ALL
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
. "$SCRIPT_DIR/lib/common.sh"

usage() {
    echo "usage: ai-attribution-remover.sh --scan <source> [--recursive] [--report md|csv] [--report-dir <dir>]" >&2
    echo "       ai-attribution-remover.sh <source> <dest> --only c2pa,iptc,history [--recursive] [--dry-run] [--report md|csv] [--report-dir <dir>]" >&2
    exit 2
}

src=""; dest=""; depth=top; dry=0; report=""; report_dir=""; scan=0; only=""
only_c2pa=0; only_iptc=0; only_history=0
while [ $# -gt 0 ]; do
    case "$1" in
        --scan)       scan=1; shift ;;
        --recursive)  depth=all; shift ;;
        --dry-run)    dry=1; shift ;;
        --only)       [ $# -ge 2 ] || usage; only="$2"; shift 2 ;;
        --report)     [ $# -ge 2 ] || usage; report="$2"; shift 2 ;;
        --report-dir) [ $# -ge 2 ] || usage; report_dir="$2"; shift 2 ;;
        -*)           usage ;;
        *) if [ -z "$src" ]; then src="$1"; elif [ -z "$dest" ]; then dest="$1"; else usage; fi; shift ;;
    esac
done
if [ -n "$only" ]; then
    rest="$only"
    while [ -n "$rest" ]; do
        case "$rest" in
            *,*) tok="${rest%%,*}"; rest="${rest#*,}" ;;
            *) tok="$rest"; rest="" ;;
        esac
        case "$tok" in
            c2pa) only_c2pa=1 ;;
            iptc) only_iptc=1 ;;
            history) only_history=1 ;;
            *) usage ;;
        esac
    done
    [ "$only_c2pa$only_iptc$only_history" != "000" ] || usage
fi
if [ "$scan" = 1 ]; then
    [ -n "$src" ] || usage
    [ -z "$dest" ] || usage
    [ -z "$only" ] || usage
    [ "$dry" = 0 ] || usage
    if [ -n "$report" ] && [ -z "$report_dir" ]; then
        echo "ai-attribution-remover: a scan report needs --report-dir" >&2
        exit 2
    fi
else
    [ -n "$src" ] && [ -n "$dest" ] || usage
    # Which marks to clear is the user's choice, so there is no default set.
    if [ -z "$only" ]; then
        echo "ai-attribution-remover: no marks were chosen; name them with --only (c2pa, iptc, history). Nothing was written." >&2
        exit 2
    fi
fi
case "$report" in ""|md|csv) ;; *) usage ;; esac
[ -e "$src" ] || { echo "ai-attribution-remover: not found: $src" >&2; exit 2; }
if [ -d "$src" ]; then
    mode=dir
    src="$(cd "$src" && pwd -P)"
elif [ -f "$src" ]; then
    mode=file
    src="$(cd "$(dirname "$src")" && pwd -P)/$(basename "$src")"
else
    echo "ai-attribution-remover: not a file or folder: $src" >&2
    exit 2
fi
if [ "$scan" = 0 ]; then
    if [ "$mode" = dir ] && [ -f "$dest" ]; then
        echo "ai-attribution-remover: destination is a file, not a folder: $dest" >&2
        exit 2
    fi
    if [ "$mode" = dir ]; then
        [ "$(canon_path "$src")" = "$(canon_path "$dest")" ] && {
            echo "ai-attribution-remover: refusing to write over the source: $src" >&2
            exit 2; }
    elif [ ! -d "$dest" ] && [ "$(canon_path "$src")" = "$(canon_path "$dest")" ]; then
        echo "ai-attribution-remover: refusing to write over the source: $src" >&2
        exit 2
    fi
fi

bash "$SCRIPT_DIR/preflight.sh" --quiet || exit $?

# --- what counts as a hit ------------------------------------------------
# Flags set by classify: image tags decide what is deleted; a sidecar hit
# only decides that a new file is written. The rules are in
# lib/classify.awk, which image-metadata carries too, so the two skills
# agree on what a mark is.
HIT_DST=0; HIT_AI=0; HIT_PROV=0; HIT_C2PA=0; HIT_TOPAZ=0

# classify <file>: read one image or sidecar. Does not write. HIT_ERROR is
# exiftool's error when the file could not be read, and empty otherwise.
classify() {
    HIT_DST=0; HIT_AI=0; HIT_PROV=0; HIT_C2PA=0; HIT_TOPAZ=0
    HIT_C2PA_ANY=0; HIT_DST_VALUE=""; HIT_NOTED=0; HIT_ERROR=""
    [ -f "$1" ] || return 0
    dump_ok=1
    exiftool -a -G1 -s "$1" > "$WORK/dump" 2>/dev/null || dump_ok=0
    awk -f "$SCRIPT_DIR/lib/classify.awk" "$WORK/dump" > "$WORK/class"
    while IFS= read -r line; do
        key="${line%%=*}"; val="${line#*=}"
        case "$key" in
            c2pa_any)  HIT_C2PA_ANY=1 ;;
            # A mark is a mark here whether or not a platform is known to
            # read it: the algorithmic source types and a record that
            # names Topaz are cleared like the generative ones.
            c2pa_ai|c2pa_alg|c2pa_topaz) HIT_C2PA=1 ;;
            dst_value) HIT_DST_VALUE="$val" ;;
            dst_ai|dst_alg) HIT_DST=1 ;;
            ai)        HIT_AI=1 ;;
            prov)      HIT_PROV=1 ;;
            topaz)     HIT_TOPAZ=1 ;;
            noted)     HIT_NOTED=1 ;;
            error)     HIT_ERROR="$val" ;;
        esac
    done < "$WORK/class"
    if [ "$dump_ok" = 0 ] && [ -z "$HIT_ERROR" ]; then HIT_ERROR="exiftool could not read this file"; fi
    return 0
}

# --- scan: report classes, write no image --------------------------------
REASONS=""
add_reason() {
    case " $REASONS " in
        *" $1 "*) ;;
        *)
            if [ -z "$REASONS" ]; then REASONS="$1"; else REASONS="$REASONS $1"; fi ;;
    esac
}
reasons_of() {
    REASONS=""
    [ "$1" = 1 ] && add_reason provenance
    [ "$2" = 1 ] && add_reason ai-system
    [ "$3" = 1 ] && add_reason topaz
    return 0
}
scan_emit() {
    printf '%s\t%s\t%s\t%s\n' "$1" "$f" "$2" "$3" >> "$WORK/hits"
    marked=1
}
scan_report() {
    printf 'content-credentials: %d\n' "$n_c2pa"
    printf 'iptc-digital-source-type: %d\n' "$n_iptc"
    printf 'remover-mark: %d\n' "$n_rem"
    printf 'noted: %d\n' "$n_noted"
    printf 'clean: %d\n' "$n_clean"
    printf 'unread: %d\n' "$n_unread"
    while IFS= read -r rec; do
        [ -n "$rec" ] || continue
        class=$(printf '%s' "$rec" | cut -f1)
        path=$(printf '%s' "$rec" | cut -f2)
        detail=$(printf '%s' "$rec" | cut -f3)
        where=$(printf '%s' "$rec" | cut -f4)
        if [ -n "$where" ]; then
            printf '%s %s :: %s %s\n' "$class" "$path" "$detail" "$where"
        else
            printf '%s %s :: %s\n' "$class" "$path" "$detail"
        fi
    done < "$WORK/hits"
    printf 'clearable: c2pa %d, iptc %d, history %d\n' "$c_c2pa" "$c_iptc" "$c_history"
    printf 'ai-attribution-remover: scan content-credentials %d, iptc-digital-source-type %d, remover-mark %d, noted %d, clean %d, unread %d\n' \
        "$n_c2pa" "$n_iptc" "$n_rem" "$n_noted" "$n_clean" "$n_unread"
}
scan_files() {
    : > "$WORK/hits"
    n_c2pa=0; n_iptc=0; n_rem=0; n_noted=0; n_clean=0; n_unread=0
    # Files a write would copy for each class, counted the way one_file
    # decides: the image or its sidecar carries the class.
    c_c2pa=0; c_iptc=0; c_history=0
    while IFS= read -r f <&3; do
        [ -n "$f" ] || continue
        marked=0
        classify "$f"
        if [ -n "$HIT_ERROR" ]; then
            scan_emit unread "$HIT_ERROR" ""
            n_unread=$((n_unread + 1))
            continue
        fi
        i_c2pa_any=$HIT_C2PA_ANY; i_c2pa_ai=$HIT_C2PA; i_dst_value=$HIT_DST_VALUE
        i_prov=$HIT_PROV; i_ai=$HIT_AI; i_topaz=$HIT_TOPAZ; i_noted=$HIT_NOTED
        i_dst=$HIT_DST; s_dst=0
        s_c2pa_any=0; s_c2pa_ai=0; s_dst_value=""
        s_prov=0; s_ai=0; s_topaz=0; s_noted=0
        take_side() {
            [ -n "$1" ] && [ -f "$1" ] && [ "$1" != "$f" ] || return 0
            classify "$1"
            [ "$HIT_C2PA_ANY" = 1 ] && s_c2pa_any=1
            [ "$HIT_C2PA" = 1 ] && s_c2pa_ai=1
            if [ -n "$HIT_DST_VALUE" ] && [ -z "$s_dst_value" ]; then s_dst_value=$HIT_DST_VALUE; fi
            [ "$HIT_DST" = 1 ] && s_dst=1
            [ "$HIT_PROV" = 1 ] && s_prov=1
            [ "$HIT_AI" = 1 ] && s_ai=1
            [ "$HIT_TOPAZ" = 1 ] && s_topaz=1
            [ "$HIT_NOTED" = 1 ] && s_noted=1
            return 0
        }
        side_a="$f.xmp"
        split_base "$(basename "$f")"
        if [ -n "$EXT" ]; then side_b="$(dirname "$f")/$STEM.xmp"; else side_b=""; fi
        take_side "$side_a"
        take_side "$side_b"
        if [ "$i_c2pa_ai$s_c2pa_ai" != "00" ]; then c_c2pa=$((c_c2pa + 1)); fi
        if [ "$i_dst$s_dst" != "00" ]; then c_iptc=$((c_iptc + 1)); fi
        if [ "$i_prov$i_ai$i_topaz$s_prov$s_ai$s_topaz" != "000000" ]; then c_history=$((c_history + 1)); fi
        if [ "$i_c2pa_any" = 1 ]; then
            if [ "$i_c2pa_ai" = 1 ]; then detail=ai; else detail=other; fi
            scan_emit content-credentials "$detail" ""
            n_c2pa=$((n_c2pa + 1))
        elif [ "$s_c2pa_any" = 1 ]; then
            if [ "$s_c2pa_ai" = 1 ]; then detail=ai; else detail=other; fi
            scan_emit content-credentials "$detail" sidecar
            n_c2pa=$((n_c2pa + 1))
        fi
        if [ -n "$i_dst_value" ]; then
            scan_emit iptc-digital-source-type "$i_dst_value" ""
            n_iptc=$((n_iptc + 1))
        elif [ -n "$s_dst_value" ]; then
            scan_emit iptc-digital-source-type "$s_dst_value" sidecar
            n_iptc=$((n_iptc + 1))
        fi
        reasons_of "$i_prov" "$i_ai" "$i_topaz"
        img_reasons=$REASONS
        reasons_of "$s_prov" "$s_ai" "$s_topaz"
        side_reasons=$REASONS
        if [ -n "$img_reasons" ]; then
            detail=$img_reasons
            for extra in $side_reasons; do
                case " $detail " in
                    *" $extra "*) ;;
                    *) detail="$detail $extra" ;;
                esac
            done
            scan_emit remover-mark "$detail" ""
            n_rem=$((n_rem + 1))
        elif [ -n "$side_reasons" ]; then
            scan_emit remover-mark "$side_reasons" sidecar
            n_rem=$((n_rem + 1))
        fi
        if [ "$i_noted" = 1 ]; then
            scan_emit noted "retouch-fill-method" ""
            n_noted=$((n_noted + 1))
        elif [ "$s_noted" = 1 ]; then
            scan_emit noted "retouch-fill-method" sidecar
            n_noted=$((n_noted + 1))
        fi
        if [ "$marked" = 0 ]; then n_clean=$((n_clean + 1)); fi
    done 3< "$WORK/list"
    scan_report
    if [ -n "$report" ]; then
        mkdir -p "$report_dir" || { echo "ai-attribution-remover: cannot create $report_dir" >&2; exit 1; }
        if [ "$report" = md ]; then rep_ext=md; else rep_ext=csv; fi
        rep="$(free_path "$report_dir/scan-report.$rep_ext")"
        scan_report | write_new "$rep" || { echo "ai-attribution-remover: cannot write $rep" >&2; exit 1; }
        printf 'report: %s\n' "$rep"
    fi
}

# apply_strip <file> <c2pa> <dst> <ai> <prov> <topaz>
# Deletes only the marks present in the image. The file must be this run's
# own temp file, never the source.
apply_strip() {
    _file="$1"; _c2pa="$2"; _dst="$3"; _ai="$4"; _prov="$5"; _topaz="$6"
    if [ "$_c2pa$_dst$_ai$_prov$_topaz" = "00000" ]; then
        return 0
    fi
    : > "$WORK/args"
    # -config has to be the first option on the command line, so it is not
    # put in the arg file.
    printf '%s\n' -q -overwrite_original >> "$WORK/args"
    [ "$_c2pa" = 1 ] && printf '%s\n' -jumbf:all= >> "$WORK/args"
    [ "$_dst" = 1 ] && printf '%s\n' -XMP-iptcExt:DigitalSourceType= >> "$WORK/args"
    if [ "$_ai" = 1 ]; then
        printf '%s\n' -XMP-iptcExt:AISystemUsed= >> "$WORK/args"
        printf '%s\n' -XMP-iptcExt:AIPromptInformation= >> "$WORK/args"
    fi
    [ "$_prov" = 1 ] && printf '%s\n' -XMP-dcterms:Provenance= >> "$WORK/args"
    if [ "$_topaz" = 1 ]; then
        printf '%s\n' -CreatorTool= >> "$WORK/args"
        printf '%s\n' -HistorySoftwareAgent= >> "$WORK/args"
        printf '%s\n' -Software= >> "$WORK/args"
    fi
    printf '%s\n' "$_file" >> "$WORK/args"
    exiftool -config "$SCRIPT_DIR/exiftool-dcterms.config" -@ "$WORK/args" >/dev/null || return 1
}

split_base() {
    # sets STEM and EXT from a file name
    case "$1" in
        *.*) EXT="${1##*.}"; STEM="${1%.*}" ;;
        *) EXT=""; STEM="$1" ;;
    esac
}

# free_path <preferred>: a path that does not exist yet, never replacing.
free_path() {
    split_base "$(basename "$1")"
    _dir=$(dirname "$1")
    if [ -n "$EXT" ]; then
        unique_path "$_dir/$STEM" "$EXT"
    else
        _p="$_dir/$STEM"; _n=2
        while [ -e "$_p" ]; do _p="$_dir/$STEM-$_n"; _n=$((_n + 1)); done
        printf '%s' "$_p"
    fi
}

clean_sibling() {
    # clean_sibling <directory> <filename> -> <directory>/<stem>-clean.<ext>
    split_base "$2"
    if [ -n "$EXT" ]; then
        printf '%s/%s-clean.%s' "$1" "$STEM" "$EXT"
    else
        printf '%s/%s-clean' "$1" "$STEM"
    fi
}

PART=""; LOCK=""
part_clean() {
    [ -n "$PART" ] && [ -f "$PART" ] && rm -f "$PART"
    [ -n "$LOCK" ] && [ -f "$LOCK" ] && rm -f "$LOCK"
    PART=""; LOCK=""
    return 0
}
cleanup() {
    part_clean
    work_clean
}
work_new
trap cleanup EXIT

: > "$WORK/list"
if [ "$mode" = file ]; then
    printf '%s\n' "$src" > "$WORK/list"
else
    if [ "$depth" = all ]; then
        # -mindepth 1 keeps the dot-folder rule off the folder that was named.
        find "$src" -mindepth 1 -type d -name '.*' -prune -o -type f ! -name '.*' -print > "$WORK/found"
    else
        find "$src" -maxdepth 1 -type f ! -name '.*' -print > "$WORK/found"
    fi
    while IFS= read -r found <&3; do
        [ -n "$found" ] || continue
        case "$(printf '%s' "$found" | tr '[:upper:]' '[:lower:]')" in
            *.jpg|*.jpeg|*.png|*.tif|*.tiff|*.heic|*.heif|*.webp|*.avif|*.dng)
                printf '%s\n' "$found" ;;
        esac
    done 3< "$WORK/found" | sort -f > "$WORK/list"
fi
count="$(wc -l < "$WORK/list" | tr -d ' ')"
if [ "$count" = 0 ]; then
    echo "ai-attribution-remover: no images in $src" >&2
    exit 1
fi

if [ "$scan" = 1 ]; then
    scan_files
    if [ "$n_unread" -gt 0 ]; then exit 1; fi
    exit 0
fi

if [ "$dry" = 0 ]; then
    if [ "$mode" = dir ] || [ -d "$dest" ]; then
        mkdir -p "$dest" || { echo "ai-attribution-remover: cannot create $dest" >&2; exit 1; }
        dest="$(cd "$dest" && pwd -P)"
    else
        mkdir -p "$(dirname "$dest")" || { echo "ai-attribution-remover: cannot create $(dirname "$dest")" >&2; exit 1; }
        dest="$(canon_path "$dest")"
    fi
elif [ -d "$dest" ]; then
    dest="$(cd "$dest" && pwd -P)"
fi

LOG="$WORK/log.tsv"; : > "$LOG"
n_strip=0; n_skip=0; n_fail=0

# one_file <absolute source>
one_file() {
    f="$1"
    STATUS=""; NOTE=""; OUT=""
    i_dst=0; i_ai=0; i_prov=0; i_c2pa=0; i_topaz=0
    s_dst=0; s_ai=0; s_prov=0; s_c2pa=0; s_topaz=0
    classify "$f"
    if [ -n "$HIT_ERROR" ]; then
        # Not shown to be clean, so it is not reported as clean.
        STATUS=failed; NOTE="could not be read: $HIT_ERROR"
        return 0
    fi
    i_dst=$HIT_DST; i_ai=$HIT_AI; i_prov=$HIT_PROV; i_c2pa=$HIT_C2PA; i_topaz=$HIT_TOPAZ
    side_a="$f.xmp"
    split_base "$(basename "$f")"
    if [ -n "$EXT" ]; then side_b="$(dirname "$f")/$STEM.xmp"; else side_b=""; fi
    read_side() {
        [ -n "$1" ] && [ -f "$1" ] && [ "$1" != "$f" ] || return 0
        classify "$1"
        [ "$HIT_DST" = 1 ] && s_dst=1
        [ "$HIT_AI" = 1 ] && s_ai=1
        [ "$HIT_PROV" = 1 ] && s_prov=1
        [ "$HIT_C2PA" = 1 ] && s_c2pa=1
        [ "$HIT_TOPAZ" = 1 ] && s_topaz=1
        return 0
    }
    read_side "$side_a"
    read_side "$side_b"
    if [ "$only_c2pa" = 0 ]; then i_c2pa=0; s_c2pa=0; fi
    if [ "$only_iptc" = 0 ]; then i_dst=0; s_dst=0; fi
    if [ "$only_history" = 0 ]; then i_ai=0; i_prov=0; i_topaz=0; s_ai=0; s_prov=0; s_topaz=0; fi
    if [ "$i_c2pa$i_dst$i_ai$i_prov$i_topaz$s_c2pa$s_dst$s_ai$s_prov$s_topaz" = "0000000000" ]; then
        STATUS=skipped-clean
        return 0
    fi

    if [ "$mode" = file ] && [ -d "$dest" ]; then
        pref="$(clean_sibling "$dest" "$(basename "$f")")"
    elif [ "$mode" = file ]; then
        pref="$dest"
    else
        pref="$dest/${f#"$src"/}"
    fi
    if [ "$(canon_path "$pref")" = "$(canon_path "$f")" ]; then
        echo "ai-attribution-remover: refusing to write over the source: $f" >&2
        exit 2
    fi
    OUT="$(free_path "$pref")"

    if [ "$dry" = 1 ]; then
        STATUS=would-strip
        return 0
    fi

    mkdir -p "$(dirname "$OUT")" || { STATUS=failed; NOTE="cannot create the destination folder"; OUT=""; return 0; }
    LOCK="$(mktemp "$(dirname "$OUT")/.ai-attribution.XXXXXX" 2>/dev/null)" || {
        LOCK=""; STATUS=failed; NOTE="cannot write to the destination"; OUT=""; return 0; }
    split_base "$(basename "$f")"
    if [ -n "$EXT" ]; then PART="$LOCK.$EXT"; else PART="$LOCK.out"; fi
    if [ -e "$PART" ]; then
        STATUS=failed; NOTE="temp name already taken"; OUT=""; part_clean; return 0
    fi
    if ! cat "$f" | write_new "$PART"; then
        STATUS=failed; NOTE="could not write a new file"; OUT=""; part_clean; return 0
    fi
    if ! apply_strip "$PART" "$i_c2pa" "$i_dst" "$i_ai" "$i_prov" "$i_topaz"; then
        STATUS=failed; NOTE="could not remove the attribution"; OUT=""; part_clean; return 0
    fi
    # The free name was chosen before the write. Take the next one if it
    # appeared while this file was being written.
    if [ -e "$OUT" ] || [ -L "$OUT" ]; then
        OUT="$(free_path "$OUT")"
    fi
    mv -n "$PART" "$OUT" 2>/dev/null || true
    if [ -e "$PART" ]; then
        STATUS=failed; NOTE="could not give the new file its name"; OUT=""; part_clean; return 0
    fi
    PART=""
    part_clean
    STATUS=stripped
    return 0
}

while IFS= read -r f <&3; do
    [ -n "$f" ] || continue
    one_file "$f"
    case "$STATUS" in
        stripped|would-strip) n_strip=$((n_strip + 1)) ;;
        skipped-clean) n_skip=$((n_skip + 1)) ;;
        failed) n_fail=$((n_fail + 1)) ;;
    esac
    printf '%s\t%s\t%s\t%s\n' "$STATUS" "$f" "$OUT" "$NOTE" >> "$LOG"
    case "$STATUS" in
        stripped|would-strip) printf '%s %s -> %s\n' "$STATUS" "$f" "$OUT" ;;
        failed) printf '%s %s %s\n' "$STATUS" "$f" "$NOTE" ;;
        *) printf '%s %s\n' "$STATUS" "$f" ;;
    esac
done 3< "$WORK/list"

if [ "$dry" = 0 ] && [ -n "$report" ]; then
    if [ -z "$report_dir" ]; then
        if [ "$mode" = dir ] || [ -d "$dest" ]; then report_dir="$dest"; else report_dir="$(dirname "$dest")"; fi
    fi
    mkdir -p "$report_dir" || true
    if [ "$report" = md ]; then rep_base="$report_dir/strip-report"; rep_ext=md; else rep_base="$report_dir/strip-report"; rep_ext=csv; fi
    rep="$(free_path "$rep_base.$rep_ext")"
    if [ "$report" = md ]; then
        {
            printf '# AI attribution\n\n'
            printf '| Status | Source | Output | Note |\n|---|---|---|---|\n'
            awk -F'\t' '{ gsub(/\|/, "/", $4); printf "| %s | %s | %s | %s |\n", $1, $2, $3, $4 }' "$LOG"
            printf '\n**Totals:** stripped or would-strip %d; skipped-clean %d; failed %d\n' "$n_strip" "$n_skip" "$n_fail"
        } | write_new "$rep" || true
    else
        {
            printf 'status,source,output,note\n'
            awk -F'\t' '{ for (i = 1; i <= 4; i++) { v = $i; gsub(/"/, "\"\"", v); printf "%s\"%s\"", (i > 1 ? "," : ""), v }
                         printf "\n" }' "$LOG"
        } | write_new "$rep" || true
    fi
    if [ -f "$rep" ]; then printf 'report: %s\n' "$rep"; fi
fi

word=stripped
[ "$dry" = 1 ] && word=would-strip
printf 'ai-attribution-remover: %s %d, skipped-clean %d, failed %d\n' "$word" "$n_strip" "$n_skip" "$n_fail"
if [ "$n_fail" -gt 0 ]; then exit 1; fi
exit 0
