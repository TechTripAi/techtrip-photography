#!/usr/bin/env bash
# pick-marks.sh - let the user tick which marks to clear, in a window with
# checkboxes.
#
# Usage: pick-marks.sh <source> [--recursive] [--list]
#
# Scans <source> the way ai-attribution-remover.sh --scan does, then opens a
# window on the user's screen with one checkbox for each class the scan found
# and the remover clears: c2pa, iptc, history. A class no file carries is not
# offered. Nothing is ticked to begin with. Prints the ticked classes on one
# line, ready for --only: "c2pa,iptc". Reads only; writes no image.
#
#   --recursive   also read subfolders. Give it here and to the write, or to
#                 neither.
#   --list        open no window. Print the offered classes, one per line,
#                 class then what it is, and exit 0. For when the user asks
#                 to answer by typing.
#
# The window is a macOS one, opened through osascript, so it appears whatever
# AI tool or terminal started this script. The script waits until the window
# is closed.
#
# Exit codes: 0 the ticked classes were printed (or, with --list, the offered
# ones); 1 no file carries a mark the remover clears, or there were no
# images; 2 usage; 3 exiftool is missing, from the scan before the window
# opens; 5 no window can be opened here (not macOS, or no screen session):
# the offered classes are printed as --list prints them, ask which; 6 the
# user cancelled or ticked nothing.
set -eu
LC_ALL=C; export LC_ALL
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
. "$SCRIPT_DIR/lib/common.sh"

usage() {
    echo "usage: pick-marks.sh <source> [--recursive] [--list]" >&2
    exit 2
}

src=""; rec=0; list=0
while [ $# -gt 0 ]; do
    case "$1" in
        --recursive) rec=1; shift ;;
        --list)      list=1; shift ;;
        -*)          usage ;;
        *) if [ -z "$src" ]; then src="$1"; else usage; fi; shift ;;
    esac
done
[ -n "$src" ] || usage

work_new
trap work_clean EXIT

# The scan decides what is offered, so the window and a write agree on what
# a class is. Its "clearable:" line counts the files a write would copy.
rc=0
if [ "$rec" = 1 ]; then
    bash "$SCRIPT_DIR/ai-attribution-remover.sh" --scan "$src" --recursive > "$WORK/scan" 2> "$WORK/err" || rc=$?
else
    bash "$SCRIPT_DIR/ai-attribution-remover.sh" --scan "$src" > "$WORK/scan" 2> "$WORK/err" || rc=$?
fi
line="$(grep '^clearable: ' "$WORK/scan" | head -1 || true)"
if [ -z "$line" ]; then
    # No scan result: usage, a missing tool, or no images. Pass on what the
    # scan said and its exit code.
    cat "$WORK/scan" "$WORK/err" >&2
    [ "$rc" != 0 ] || rc=1
    exit "$rc"
fi
field() { printf '%s\n' "$line" | sed -n "s/^clearable: c2pa \([0-9][0-9]*\), iptc \([0-9][0-9]*\), history \([0-9][0-9]*\)\$/\\$1/p"; }
n_c2pa="$(field 1)"; n_iptc="$(field 2)"; n_history="$(field 3)"
if [ -z "$n_c2pa" ] || [ -z "$n_iptc" ] || [ -z "$n_history" ]; then
    echo "pick-marks: could not read the scan result: $line" >&2
    exit 1
fi
if [ "$rc" != 0 ]; then
    echo "pick-marks: some files could not be read; a write reports them as failed" >&2
fi
if [ "$n_c2pa$n_iptc$n_history" = "000" ]; then
    echo "pick-marks: no file carries a mark the remover clears; there is nothing to choose" >&2
    exit 1
fi

files() { if [ "$1" = 1 ]; then printf '1 file'; else printf '%s files' "$1"; fi; }

# One row per offered class: the class, a tab, what the user reads.
: > "$WORK/rows"
if [ "$n_c2pa" -gt 0 ]; then
    printf 'c2pa\tContent Credentials, %s. Facebook and Instagram read it. The whole local record goes.\n' "$(files "$n_c2pa")" >> "$WORK/rows"
fi
if [ "$n_iptc" -gt 0 ]; then
    printf 'iptc\tIPTC digital source type, %s. Facebook and Instagram read it. The generative value is deleted.\n' "$(files "$n_iptc")" >> "$WORK/rows"
fi
if [ "$n_history" -gt 0 ]; then
    printf 'history\tTool history, %s. Facebook does not read it. Clears the creator-tool, history and software fields.\n' "$(files "$n_history")" >> "$WORK/rows"
fi

print_rows() {
    while IFS="$tab" read -r key label <&3; do
        printf '%-8s %s\n' "$key" "$label"
    done 3< "$WORK/rows"
}
tab="$(printf '\t')"

if [ "$list" = 1 ]; then
    print_rows
    exit 0
fi

no_window() {
    print_rows
    echo "pick-marks: $1; show the classes above and ask which to clear" >&2
    exit 5
}
if [ "$(uname -s 2>/dev/null)" != Darwin ] || ! have osascript; then
    no_window "no checkbox window is available on this system"
fi

keys=""
set --
while IFS="$tab" read -r key label <&3; do
    if [ -z "$keys" ]; then keys="$key"; else keys="$keys,$key"; fi
    set -- "$@" "$label"
done 3< "$WORK/rows"

cat > "$WORK/pick.js" <<'JS'
ObjC.import('Cocoa');
function run(argv) {
    var title = argv[0], message = argv[1], preset = argv[2];
    var keys = argv[3].split(','), items = argv.slice(4);
    var app = $.NSApplication.sharedApplication;
    app.setActivationPolicy($.NSApplicationActivationPolicyAccessory);
    var rowH = 26, width = 760;
    var view = $.NSView.alloc.initWithFrame($.NSMakeRect(0, 0, width, items.length * rowH));
    var boxes = [];
    for (var i = 0; i < items.length; i++) {
        var b = $.NSButton.alloc.initWithFrame($.NSMakeRect(4, (items.length - 1 - i) * rowH, width - 8, rowH));
        b.setButtonType($.NSSwitchButton);
        b.title = $(items[i]);
        view.addSubview(b);
        boxes.push(b);
    }
    var alert = $.NSAlert.alloc.init;
    alert.messageText = $(title);
    alert.informativeText = $(message);
    alert.addButtonWithTitle($('Clear ticked marks'));
    alert.addButtonWithTitle($('Cancel'));
    alert.accessoryView = view;
    if (preset !== '') {
        // test hook: tick the named classes that are offered and skip
        // showing the window
        preset.split(',').forEach(function (k) {
            var at = keys.indexOf(k);
            if (at >= 0) boxes[at].state = 1;
        });
    } else {
        app.activateIgnoringOtherApps(true);
        if (alert.runModal !== $.NSAlertFirstButtonReturn) return 'CANCELLED';
    }
    var picked = [];
    for (var j = 0; j < boxes.length; j++) if (boxes[j].state == 1) picked.push(keys[j]);
    return picked.join(',');
}
JS

title="Choose the marks to clear"
message="One choice for every file in $(basename "$src"). Nothing is ticked to begin with. A file with none of the ticked marks gets no copy. Originals are never changed. A Content Credentials record sent to Adobe's cloud is not in the file and stays. The Firefly retouch note is not a choice."
reply="$(osascript -l JavaScript "$WORK/pick.js" "$title" "$message" "${AI_ATTRIBUTION_PICK_TEST:-}" "$keys" "$@" 2>"$WORK/err")" || {
    no_window "the window could not be opened ($(head -1 "$WORK/err"))"
}
if [ "$reply" = CANCELLED ]; then echo "pick-marks: cancelled; nothing was chosen" >&2; exit 6; fi
if [ -z "$reply" ]; then echo "pick-marks: nothing was ticked" >&2; exit 6; fi
printf '%s\n' "$reply"
