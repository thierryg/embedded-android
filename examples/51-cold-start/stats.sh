#!/bin/bash
# stats.sh - median, dispersion and confidence interval of measurements, and a comparison.
#
# Usage: stats.sh [FILE]           FILE: one measurement per line, "ROUND NAME VALUE"
#
# Same output as stats.py. The interval contains the true median with a probability of 95%. The
# other names are compared with the first one round by round.
export LC_ALL=C
[ "$1" = -h ] && { sed -n '2,7s/^# \{0,1\}//p' "$0"; exit; }

# Print one line "NUMBER KIND NAME VALUE" per measurement (KIND m), and per difference of two
# measurements of one round (KIND d); then sort the values and calculate.
awk 'NF == 3 {
        if (!($2 in order)) { order[$2] = ++n; name[n] = $2 }
        if (!(($1, $2) in value)) { round[++m] = $1; of[m] = $2 }
        value[$1, $2] = $3
    }
    END {
        for (i = 1; i <= m; i++) {
            here = value[round[i], of[i]]
            print order[of[i]], "m", of[i], here
            if (of[i] != name[1] && ((round[i], name[1]) in value))
                print n + order[of[i]], "d", of[i], name[1], here - value[round[i], name[1]]
        }
    }' ${1:+"$1"} | sort -k1,1n -k5,5n -k4,4n | awk '
# Calculate low and high, the limits of the 95% interval of the median. "term" is the binomial
# coefficient (n, rank) divided by 2^n. Return 0 if the list is too short.
function interval(    rank, tail, term) {
    rank = 0; tail = term = 0.5 ^ n
    while (tail <= 0.025) { term = term * (n - rank) / (rank + 1); rank++; tail += term }
    if (!rank) return 0
    low = v[rank]; high = v[n - rank + 1]
    return 1
}
# Return a quantile of the sorted list v, with a linear interpolation.
function quantile(q,    position, i) {
    position = (n - 1) * q; i = int(position)
    return v[i + 1] + (v[i + 2 > n ? n : i + 2] - v[i + 1]) * (position - i)
}
# Print the line of the list that ends, and forget it.
function finish(    i, sum, known) {
    if (!n) return
    known = interval()
    if (kind == "m") {
        for (i = 1; i <= n; i++) sum += v[i]
        printf "%-12s %3d %7.0f %7.0f %6.0f %7.0f ", name, n, v[1], quantile(0.5), sum / n, v[n]
        printf "%7.0f   ", quantile(0.75) - quantile(0.25)
        if (known) printf "%.0f to %.0f\n", low, high
        else print "needs 6 values"
    } else {
        printf "%s: %+.0f in %d rounds, ", name, quantile(0.5), n
        if (known) printf "95%% interval %+.0f to %+.0f: ", low, high
        if (!known) print "needs 6 rounds"
        else print low <= 0 && high >= 0 ? "no conclusion" : "a real difference"
    }
    n = 0
}
BEGIN {
    printf "%-12s   n     min  median   mean     max     IQR   ", ""
    print "95% interval of the median"
}
$1 != group { finish(); group = $1; kind = $2; name = kind == "m" ? $3 : $3 " - " $4 }
{ v[++n] = $NF }
END { finish() }'
