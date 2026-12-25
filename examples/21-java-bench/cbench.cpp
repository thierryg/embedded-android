// cbench.cpp - the five loops of Main.java in C++, for the comparison.
//
//   cbench ROUNDS   prints for each loop: name, first round, median of the rounds (us), result
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

#include <algorithm>
#include <memory>
#include <vector>

// Arithmetic on registers: a linear congruential generator.
static int64_t arith() {
    uint32_t x = 1;
    int64_t sum = 0;
    for (int i = 0; i < 1000000; i++) {
        x = x * 1103515245u + 12345u;
        sum += (x >> 16) & 0x7fff;
    }
    return sum;
}

// Array accesses, without bounds checks here: the sieve of Eratosthenes.
static int64_t sieve() {
    std::vector<uint8_t> composite(500000);
    int64_t primes = 0;
    for (int i = 2; i < (int)composite.size(); i++) {
        if (composite[i]) continue;
        primes++;
        for (int j = i * 2; j < (int)composite.size(); j += i) composite[j] = 1;
    }
    return primes;
}

// Floating point: the product of two matrices of 96 x 96.
static int64_t matrix() {
    const int n = 96;
    std::vector<double> a(n * n), b(n * n), c(n * n);
    for (int i = 0; i < n * n; i++) {
        a[i] = i % 7;
        b[i] = i % 11;
    }
    for (int i = 0; i < n; i++)
        for (int k = 0; k < n; k++) {
            double v = a[i * n + k];
            for (int j = 0; j < n; j++) c[i * n + j] += v * b[k * n + j];
        }
    double sum = 0;
    for (double v : c) sum += v;
    return (int64_t)sum;
}

// What the loop of calls() calls, and its three implementations.
struct Shape {
    virtual ~Shape() = default;
    virtual int area(int side) const = 0;
};
struct Square : Shape {
    // the first implementation
    int area(int side) const override { return side * side; }
};
struct Stripe : Shape {
    // the second one
    int area(int side) const override { return side * 3; }
};
struct Triangle : Shape {
    // the third one
    int area(int side) const override { return side * side / 2; }
};

// Virtual calls with three possible targets.
static int64_t calls() {
    std::unique_ptr<Shape> shapes[] = {std::make_unique<Square>(), std::make_unique<Stripe>(),
                                       std::make_unique<Triangle>()};
    int64_t sum = 0;
    for (int i = 0; i < 600000; i++) sum += shapes[i % 3]->area(i & 255);
    return sum;
}

struct Node {
    int value;
    Node* next;
};

// Allocation: lists of 1000 objects, freed one by one.
static int64_t objects() {
    int64_t sum = 0;
    for (int list = 0; list < 200; list++) {
        Node* head = nullptr;
        for (int i = 0; i < 1000; i++) head = new Node{i + list, head};
        for (Node* n = head; n;) {
            Node* next = n->next;
            sum += n->value;
            delete n;
            n = next;
        }
    }
    return sum;
}

// Time in nanoseconds, from the clock that System.nanoTime() reads.
static int64_t now() {
    timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec * 1000000000LL + t.tv_nsec;
}

// Runs one loop several times and prints its line.
static void run(const char* name, int rounds, int64_t (*function)()) {
    int64_t (*volatile loop)() = function;  // volatile: the compiler must really call it each time
    std::vector<int64_t> us(rounds);
    int64_t result = 0;
    for (int i = 0; i < rounds; i++) {
        int64_t start = now();
        result = loop();
        us[i] = (now() - start) / 1000;
    }
    int64_t first = us[0];
    std::sort(us.begin(), us.end());
    printf("%s %lld %lld %lld\n", name, (long long)first, (long long)us[rounds / 2], (long long)result);
}

// Entry point.
int main(int argc, char** argv) {
    int rounds = argc > 1 ? std::max(1, atoi(argv[1])) : 15;
    run("arith", rounds, arith);
    run("sieve", rounds, sieve);
    run("matrix", rounds, matrix);
    run("calls", rounds, calls);
    run("objects", rounds, objects);
}
