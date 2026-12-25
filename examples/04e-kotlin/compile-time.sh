#!/bin/bash
# compile-time.sh - compile the same classes written in Java and in Kotlin, and compare the time.
#
# Usage: compile-time.sh [CLASSES [RUNS]]     default 300 classes, best of 3 runs
#
# Each class has two fields, their accessors, equals(), hashCode(), a loop, and a call to the previous
# class. Run it through ../container.sh, or on a machine with a JDK; TOOLS has kotlinc and r8.jar.
set -euo pipefail
count=${1:-300} runs=${2:-3}
tools=${TOOLS:-$AA_WORK/tools}
work=$(mktemp -d "${TMPDIR:-/tmp}/kt-time.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/java" "$work/kotlin"
for ((i = 0; i < count; i++)); do
    previous=$((i > 0 ? i - 1 : 0))
    cat > "$work/java/J$i.java" <<END
public final class J$i {
    private final int id;
    private final String name;
    public J$i(int id, String name) { this.id = id; this.name = name; }
    public int getId() { return id; }
    public String getName() { return name; }
    @Override public boolean equals(Object o) {
        return o instanceof J$i other && other.id == id && other.name.equals(name);
    }
    @Override public int hashCode() { return 31 * id + name.hashCode(); }
    public int sum(int n) {
        int s = 0;
        for (int i = 0; i < n; i++) if (i % 3 == 0) s += i;
        return s + (n > 0 ? new J$previous(n - 1, name).sum(n - 1) : 0);
    }
}
END
    cat > "$work/kotlin/K$i.kt" <<END
data class K$i(val id: Int, val name: String) {
    fun sum(n: Int): Int {
        var s = 0
        for (i in 0 until n) if (i % 3 == 0) s += i
        return s + if (n > 0) K$previous(n - 1, name).sum(n - 1) else 0
    }
}
END
done
# best COMMAND...: the shortest duration in milliseconds.
best() {
    local least=999999 start t r
    for ((r = 0; r < runs; r++)); do
        rm -rf "$work/out"; mkdir "$work/out"
        start=$(date +%s%N); "$@" > /dev/null 2>&1; t=$((($(date +%s%N) - start) / 1000000))
        least=$((t < least ? t : least))
    done
    echo $least
}
lines() { cat "$work/$1"/* | wc -l; }
size() { find "$work/out" -name '*.class' -exec cat {} + | wc -c; }
j=$(best javac -d "$work/out" "$work"/java/*.java); js=$(size)
k=$(best "$tools/kotlinc/bin/kotlinc" -nowarn -d "$work/out" "$work"/kotlin/*.kt); ks=$(size)
echo "javac   $count classes, $(lines java) lines: $j ms, $js bytes of .class"
echo "kotlinc $count classes, $(lines kotlin) lines: $k ms, $ks bytes of .class"
echo 'fun f() = 1' > "$work/one.kt"; echo 'class One { int f() { return 1; } }' > "$work/One.java"
echo "one line: javac $(best javac -d "$work/out" "$work/One.java") ms," \
     "kotlinc $(best "$tools/kotlinc/bin/kotlinc" -d "$work/out" "$work/one.kt") ms"
