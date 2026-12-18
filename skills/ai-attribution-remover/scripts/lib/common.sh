#!/usr/bin/env bash
# Shared helpers for ai-attribution-remover. Sourced, never run.
#
# A source file is never modified, moved or deleted. An existing file is
# never overwritten. The only files removed are temp files this run created.

have() { command -v "$1" >/dev/null 2>&1; }

# write_new <path>: stdin to <path>, refusing to replace an existing file.
write_new() {
    ( set -C; cat > "$1" ) 2>/dev/null
}

# unique_path <base> <ext>: "<base>.<ext>", or "<base>-2.<ext>", "-3" ...
# so the path printed does not exist yet.
unique_path() {
    _p="$1.$2"; _n=2
    while [ -e "$_p" ]; do _p="$1-$_n.$2"; _n=$((_n + 1)); done
    printf '%s' "$_p"
}

# canon_path <path>: absolute path, for a file, a directory, or a path whose
# parent exists and whose final component does not yet.
canon_path() {
    if [ -d "$1" ]; then
        (cd "$1" && pwd -P)
    elif [ -e "$1" ] || [ -d "$(dirname "$1")" ]; then
        printf '%s/%s\n' "$(cd "$(dirname "$1")" && pwd -P)" "$(basename "$1")"
    else
        printf '%s\n' "$1"
    fi
}

# install_hint: the command that installs exiftool on this system. It is
# printed for the person to run. Nothing here runs it.
install_hint() {
    case "$(uname -s 2>/dev/null || echo unknown)" in
        Darwin) printf '%s' "brew install exiftool" ;;
        Linux)
            if have apt-get; then printf '%s' "sudo apt-get install libimage-exiftool-perl"
            elif have dnf; then printf '%s' "sudo dnf install perl-Image-ExifTool"
            elif have pacman; then printf '%s' "sudo pacman -S perl-image-exiftool"
            else printf '%s' "install exiftool with your package manager (exiftool.org/install.html)"; fi ;;
        MINGW*|MSYS*|CYGWIN*) printf '%s' "winget install OliverBetz.ExifTool" ;;
        *) printf '%s' "see exiftool.org/install.html" ;;
    esac
}

# --- temp work directory -------------------------------------------------
# WORK holds this run's scratch files. work_clean removes only the files in
# it and then the empty directory; nothing is removed recursively.
WORK=""
work_new() {
    WORK="$(mktemp -d "${TMPDIR:-/tmp}/ai-attribution.XXXXXX")" || {
        printf 'cannot create a temp directory\n' >&2; exit 1; }
}
work_clean() {
    [ -n "$WORK" ] && [ -d "$WORK" ] || return 0
    for _f in "$WORK"/*; do
        [ -f "$_f" ] && rm -f "$_f"
    done
    rmdir "$WORK" 2>/dev/null || true
    WORK=""
}
