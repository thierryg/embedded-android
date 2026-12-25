/*
 * fmq.h - a Fast Message Queue without libfmq: the layout of the shared memory and the futex.
 *
 * A synchronized queue is a ring in shared memory with one writer and one reader. Its
 * descriptor lists "grantors", areas of the memory: 0 the read counter, 1 the write counter
 * (both count bytes since the creation, they never go back), 2 the data, and 3 a word used as
 * a futex when the queue can block. Bit 0 of this word means "not full", bit 1 "not empty".
 */
#pragma once
#include <atomic>
#include <climits>
#include <cstdint>
#include <cstring>
#include <linux/futex.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <unistd.h>

/* [snippet:fmq] */
template <typename T> class Queue {
    enum : uint32_t { NOT_FULL = 1, NOT_EMPTY = 2 };
    std::atomic<uint64_t> *mRead = nullptr, *mWrite = nullptr;
    std::atomic<uint32_t> *mWord = nullptr;
    uint8_t *mData = nullptr;
    size_t mSize = 0;

    /* Set a bit of the event word, and wake the peer if the bit was clear. */
    void wake(uint32_t bit) {
        if (mWord && !(mWord->fetch_or(bit) & bit))
            syscall(__NR_futex, mWord, FUTEX_WAKE_BITSET, INT_MAX, nullptr, nullptr, bit);
    }
    /* Consume a bit of the event word; sleep if it is not set. */
    void wait(uint32_t bit) {
        uint32_t old = mWord->fetch_and(~bit);
        if (!(old & bit))
            syscall(__NR_futex, mWord, FUTEX_WAIT_BITSET, old & ~bit, nullptr, nullptr, bit);
    }

/* What the two sides call. */
public:
    /* Map the areas described by an MQDescriptor received from the peer. */
    template <typename Descriptor> bool map(const Descriptor &d) {
        uint8_t *area[4] = {};
        for (size_t i = 0; i < d.grantors.size() && i < 4; i++) {
            const auto &g = d.grantors[i];
            off_t page = g.offset & ~(getpagesize() - 1), rest = g.offset - page;
            void *p = mmap(nullptr, rest + g.extent, PROT_READ | PROT_WRITE, MAP_SHARED,
                           d.handle.fds[g.fdIndex].get(), page);
            if (p == MAP_FAILED)
                return false;
            area[i] = static_cast<uint8_t *>(p) + rest;
        }
        mRead = reinterpret_cast<std::atomic<uint64_t> *>(area[0]);
        mWrite = reinterpret_cast<std::atomic<uint64_t> *>(area[1]);
        mData = area[2];
        mSize = d.grantors[2].extent;
        mWord = reinterpret_cast<std::atomic<uint32_t> *>(area[3]);
        return true;
    }
    size_t capacity() const { return mSize / sizeof(T); }
    size_t freeItems() const { return (mSize - (mWrite->load() - mRead->load())) / sizeof(T); }

    /* Copy n items to the ring; false when there is not enough room. */
    bool write(const T *items, size_t n) {
        const uint8_t *from = reinterpret_cast<const uint8_t *>(items);
        uint64_t w = mWrite->load(std::memory_order_relaxed);
        if (freeItems() < n)
            return false;
        for (size_t i = 0; i < n * sizeof(T); i++)
            mData[(w + i) % mSize] = from[i];
        mWrite->store(w + n * sizeof(T), std::memory_order_release);
        wake(NOT_EMPTY);
        return true;
    }
    /* Copy one item from the ring, and sleep as long as there is none. */
    void readBlocking(T *item) {
        uint64_t r = mRead->load(std::memory_order_relaxed);
        while (mWrite->load(std::memory_order_acquire) - r < sizeof(T))
            wait(NOT_EMPTY);
        for (size_t i = 0; i < sizeof(T); i++)
            reinterpret_cast<uint8_t *>(item)[i] = mData[(r + i) % mSize];
        mRead->store(r + sizeof(T), std::memory_order_release);
        wake(NOT_FULL);
    }
};
/* [/snippet] */
