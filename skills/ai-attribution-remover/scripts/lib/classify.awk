# classify.awk - what an "exiftool -a -G1 -s" dump says about AI attribution.
#
# Usage: LC_ALL=C awk -f classify.awk <dump>
#
# Prints one "key=value" line for each thing it finds, and nothing else:
#   c2pa_any=1     a C2PA Content Credentials record is in the file
#   c2pa_ai=1      that record states generative AI: one of the three
#                  generative source types, or an Adobe generative tool
#   c2pa_alg=1     that record names an algorithmic source type that is not
#                  generative (algorithmicMedia, algorithmicallyEnhanced)
#   c2pa_topaz=1   that record names Topaz as what made or changed the file
#   dst_value=...  every XMP DigitalSourceType value, comma separated
#   dst_ai=...     one line for each XMP DigitalSourceType that is generative
#   dst_alg=...    one line for each that is algorithmic and not generative
#   ai=1           AISystemUsed or AIPromptInformation is set
#   prov=1         a Provenance tag is set
#   topaz=1        a tool-history tag names Topaz Photo or Topaz Gigapixel
#   noted=1        Lightroom's Firefly fill note is set
#   error=...      exiftool could not read the file
#
# The generative source types are the three that IPTC and C2PA class as
# generative AI: trainedAlgorithmicMedia, compositeWithTrainedAlgorithmicMedia
# and compositeSynthetic. algorithmicMedia and algorithmicallyEnhanced are
# kept apart, because neither standard puts them in that group. A skill
# decides for itself what to do with each key.
#
# Inside a Content Credentials record, a tool name counts only in a field
# that says what made or changed the picture: the actions, the software
# agent, the claim generator and the digital source type. A title, a
# caption or an author can hold the word "firefly" or "topaz" and say
# nothing about how the file was made. In a Lightroom Classic export the
# software agent is "Adobe Remove Object" and an action parameter holds
# "Uses GenAI".
#
# exiftool prints a record's CBOR boxes under the group CBOR and its JSON
# boxes under the group JSON. A JSON line counts only when the file holds a
# C2PA record, which is settled at the end.
#
# Run it in the C locale. Metadata is bytes, and not always valid UTF-8.
#
# Every skill that carries this file carries the same text. scripts/check.sh
# compares the copies.

function gen_source(v) { return v ~ /trainedalgorithmicmedia|compositesynthetic/ }
function alg_source(v) { return v ~ /algorithmicmedia|algorithmicallyenhanced/ && !gen_source(v) }
function gen_tool(v)   { return v ~ /firefly|remove object|uses genai/ }
function says_how(t)   { return t ~ /action|softwareagent|generator|digitalsourcetype/ }

substr($0, 1, 1) != "[" { next }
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
    if (group == "ExifTool" && tag == "Error") {
        if (error == "") error = value
        next
    }
    if (index(value, "(Binary data") > 0) next
    lv = tolower(value)
    lt = tolower(tag)

    if (group == "JUMBF") {
        if (index(lv, "c2pa") > 0) c2pa_any = 1
        if (gen_source(lv) || gen_tool(lv)) { c2pa_any = 1; c2pa_ai = 1 }
        if (alg_source(lv)) { c2pa_any = 1; c2pa_alg = 1 }
        if (index(lv, "topaz") > 0) { c2pa_any = 1; c2pa_topaz = 1 }
    } else if (group == "CBOR") {
        if (index(lv, "c2pa") > 0 || index(lt, "digitalsourcetype") > 0) c2pa_any = 1
        if (says_how(lt)) {
            if (gen_source(lv) || gen_tool(lv)) { c2pa_any = 1; c2pa_ai = 1 }
            if (alg_source(lv)) { c2pa_any = 1; c2pa_alg = 1 }
            if (index(lv, "topaz") > 0) { c2pa_any = 1; c2pa_topaz = 1 }
        }
    } else if (group == "JSON") {
        if (says_how(lt)) {
            if (gen_source(lv) || gen_tool(lv)) json_ai = 1
            if (alg_source(lv)) json_alg = 1
            if (index(lv, "topaz") > 0) json_topaz = 1
        }
    }

    if (tag == "DigitalSourceType" && group ~ /^XMP/) {
        dst_value = (dst_value == "" ? value : dst_value ", " value)
        if (gen_source(lv) && !(value in seen)) { seen[value] = 1; dst_ai[++n_dst_ai] = value }
        if (alg_source(lv) && !(value in seen)) { seen[value] = 1; dst_alg[++n_dst_alg] = value }
    }
    if (tag == "AISystemUsed" || tag == "AIPromptInformation") ai = 1
    if (tag == "Provenance") prov = 1
    if ((tag == "CreatorTool" || tag == "HistorySoftwareAgent" || tag == "Software") && lv ~ /topaz photo|topaz gigapixel/) topaz = 1
    # Lightroom Classic 15.5.1 writes crs:RemoveAreas; crs:RetouchAreas is the older name.
    if (tag ~ /^(Remove|Retouch)Areas?Fill_method$/ && index(lv, "firefly") > 0) noted = 1
}
END {
    if (c2pa_any) {
        if (json_ai) c2pa_ai = 1
        if (json_alg) c2pa_alg = 1
        if (json_topaz) c2pa_topaz = 1
    }
    if (c2pa_any) print "c2pa_any=1"
    if (c2pa_ai) print "c2pa_ai=1"
    if (c2pa_alg) print "c2pa_alg=1"
    if (c2pa_topaz) print "c2pa_topaz=1"
    if (dst_value != "") print "dst_value=" dst_value
    for (i = 1; i <= n_dst_ai; i++) print "dst_ai=" dst_ai[i]
    for (i = 1; i <= n_dst_alg; i++) print "dst_alg=" dst_alg[i]
    if (ai) print "ai=1"
    if (prov) print "prov=1"
    if (topaz) print "topaz=1"
    if (noted) print "noted=1"
    if (error != "") print "error=" error
}
