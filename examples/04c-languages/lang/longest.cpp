// longest.cpp: C++20 with the ranges of the standard library, linked statically (-static-libstdc++).
#include <jni.h>
#include <algorithm>
#include <ranges>

namespace {
// The number of steps from n to 1.
jlong steps(jlong n) {
    jlong count = 0;
    for (; n != 1; count++) n = n % 2 == 0 ? n / 2 : 3 * n + 1;
    return count;
}
}  // namespace

// Returns start * 1000 + steps for the longest chain that starts below limit.
extern "C" JNIEXPORT jlong JNICALL
Java_org_example_polyglot_Natives_cpp(JNIEnv*, jclass, jint limit) {
    // each start becomes start * 1000 + steps; the comparison looks at the steps only
    auto packed = std::views::iota(jlong{1}, jlong{limit})
                | std::views::transform([](jlong start) { return start * 1000 + steps(start); });
    return std::ranges::max(packed, {}, [](jlong value) { return value % 1000; });
}
