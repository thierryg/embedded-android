/*
 * hot.cpp - a program that spends its time in functions that we know, to verify a profiler.
 *
 *   hot SECONDS
 *
 * It parses lines of text, sorts the values, and computes a checksum, again and again.
 */
#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>

#define NOINLINE __attribute__((noinline))

/* Convert one line, "led17=214;blink", into a number. */
NOINLINE int parse_line(const std::string& line) {
    size_t at = line.find('=');
    int value = 0;
    for (size_t i = at + 1; i < line.size() && line[i] != ';'; i++) value = value * 10 + (line[i] - '0');
    return value + (line.find("blink") != std::string::npos ? 1000 : 0);
}

/* Create the lines and parse them. */
NOINLINE std::vector<int> read_values(int count) {
    std::vector<int> values;
    for (int i = 0; i < count; i++) {
        std::string line = "led" + std::to_string(i) + "=" + std::to_string(i * 7919 % 256) + ";blink";
        values.push_back(parse_line(line));
    }
    return values;
}

/* The comparison that std::sort calls. */
NOINLINE bool darker(int a, int b) { return a % 256 < b % 256; }

/* Sort the values by brightness. */
NOINLINE void sort_values(std::vector<int>* values) { std::sort(values->begin(), values->end(), darker); }

/* A checksum of the result: a loop without a call. */
NOINLINE unsigned checksum(const std::vector<int>& values) {
    unsigned sum = 1;
    for (int round = 0; round < 40; round++)
        for (int value : values) sum = (sum << 5 | sum >> 27) ^ static_cast<unsigned>(value);
    return sum;
}

/* One complete round of work. */
NOINLINE unsigned update() {
    std::vector<int> values = read_values(4000);
    sort_values(&values);
    return checksum(values);
}

/* Work during the given number of seconds. */
int main(int argc, char** argv) {
    auto end = std::chrono::steady_clock::now() + std::chrono::seconds(argc > 1 ? atoi(argv[1]) : 3);
    unsigned sum = 0, rounds = 0;
    while (std::chrono::steady_clock::now() < end) {
        sum = sum * 31 + update();
        rounds++;
    }
    printf("%u rounds, checksum %08x\n", rounds, sum);
}
