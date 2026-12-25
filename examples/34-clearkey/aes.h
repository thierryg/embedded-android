/*
 * aes.h - AES-128, encryption of one block, in the plainest form (FIPS 197).
 *
 * It exists because the NDK has no cryptographic library. It is slow and its duration depends
 * on the data: good for a test, never for a product, where BoringSSL or Keystore do the work.
 */
#pragma once
#include <stdint.h>
#include <string.h>

/* Multiply by x in the field GF(2^8). */
static uint8_t aes_xtime(uint8_t a) { return (uint8_t)(a << 1 ^ (a >> 7) * 0x1b); }

/* The substitution box, computed: inverse in the field, then an affine transformation. */
static uint8_t aes_sbox(uint8_t a)
{
    uint8_t inverse = 0, b;

    for (int i = 1; a && i < 256; i++) {        /* look for i such that a * i = 1 */
        uint8_t product = 0, x = a;
        for (int bit = i; bit; bit >>= 1, x = aes_xtime(x))
            if (bit & 1)
                product ^= x;
        if (product == 1)
            inverse = (uint8_t)i;
    }
    b = inverse;
    for (int i = 0; i < 4; i++) {
        inverse = (uint8_t)(inverse << 1 | inverse >> 7);
        b ^= inverse;
    }
    return b ^ 0x63;
}

/* The box as a table, filled at the first call. */
static const uint8_t *aes_table(void)
{
    static uint8_t table[256];

    if (table[0] != 0x63)
        for (int i = 255; i >= 0; i--)
            table[i] = aes_sbox((uint8_t)i);
    return table;
}

/* Expand the key to the 11 round keys. */
static void aes128_expand(const uint8_t key[16], uint8_t w[176])
{
    const uint8_t *s = aes_table();
    uint8_t rcon = 1;

    memcpy(w, key, 16);
    for (int i = 16; i < 176; i += 4) {
        uint8_t t[4];
        memcpy(t, w + i - 4, 4);
        if (i % 16 == 0) {
            uint8_t first = t[0];
            t[0] = s[t[1]] ^ rcon;
            t[1] = s[t[2]];
            t[2] = s[t[3]];
            t[3] = s[first];
            rcon = aes_xtime(rcon);
        }
        for (int k = 0; k < 4; k++)
            w[i + k] = w[i + k - 16] ^ t[k];
    }
}

/* Encrypt one block. */
static void aes128_encrypt(const uint8_t w[176], const uint8_t in[16], uint8_t out[16])
{
    const uint8_t *s = aes_table();
    uint8_t b[16], c[16];

    for (int i = 0; i < 16; i++)
        b[i] = in[i] ^ w[i];
    for (int round = 1; round <= 10; round++) {
        for (int i = 0; i < 16; i++)                        /* SubBytes and ShiftRows */
            c[i] = s[b[(i + 4 * (i % 4)) % 16]];
        for (int i = 0; i < 16 && round < 10; i += 4) {     /* MixColumns, not in the last round */
            uint8_t all = c[i] ^ c[i + 1] ^ c[i + 2] ^ c[i + 3], first = c[i];
            for (int k = 0; k < 3; k++)
                c[i + k] ^= all ^ aes_xtime(c[i + k] ^ c[i + k + 1]);
            c[i + 3] ^= all ^ aes_xtime(c[i + 3] ^ first);
        }
        for (int i = 0; i < 16; i++)
            b[i] = c[i] ^ w[16 * round + i];
    }
    memcpy(out, b, 16);
}
