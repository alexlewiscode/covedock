# Usage: awk -f Scripts/summarize-profile.awk trace.csv
BEGIN { FS = "," }
function seconds(s, parts) {
    split(s, parts, ":")
    return parts[1] * 60 + parts[2]
}
NR == 1 {
    if ($0 != "utc,state,cpu_percent,rss_kib,cpu_time") exit 1
    next
}
{
    if (NF != 5 || $4 !~ /^[0-9]+$/ || $5 !~ /^[0-9]+:[0-9]+[.][0-9]+$/) {
        invalid = 1
        exit 1
    }
    if (NR == 2) {
        state = $2
        first = seconds($5)
        low = $4
        start = $1
    }
    if (state != $2 || seconds($5) < last) {
        invalid = 1
        exit 1
    }
    if ($4 < low) low = $4
    if ($4 > high) high = $4
    last = seconds($5)
}
END {
    if (invalid || NR < 3) exit 1
    printf "%s | %s | %s | %d | %.2f | %.1f–%.1f\n", state, start, $1, NR-1, last-first, low/1024, high/1024
}
