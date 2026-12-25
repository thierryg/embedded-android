/*
 * meter.cpp - the same calculation in a native program that runs for ever, to be debugged with lldb.
 */
#include <unistd.h>

#include <cstdio>
#include <vector>

struct Meter {
    int sum = 0;
    int count = 0;
    std::vector<int> samples{100, 120, 140, 160};

    /* Add one measurement. */
    void add(int value) {
        sum += value;
        count++;
    }

    /* Return the average of the measurements: 130 is expected. */
    __attribute__((noinline)) int average() {
        sum = count = 0;
        for (size_t i = 1; i < samples.size(); i++) add(samples[i]);
        return sum / count;                    // the breakpoint
    }
};

/* Print the average every second. */
int main() {
    Meter meter;
    for (;;) {
        printf("average %d\n", meter.average());
        fflush(stdout);
        sleep(1);
    }
}
