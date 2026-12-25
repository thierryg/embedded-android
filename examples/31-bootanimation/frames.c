/*
 * frames.c - draw the frames of a boot animation: part0 opens a ring, part1 turns it for ever.
 *
 *   frames DIRECTORY WIDTH HEIGHT
 *
 * It writes desc.txt and PNG files in DIRECTORY. The PNG encoder is complete and has no
 * dependency: 16 colors, 4 bits per pixel, and "stored" blocks instead of compressed ones. A
 * real product would run pngquant and zopflipng on frames that a designer made.
 */
#include <errno.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

#define FPS     30
#define PART0   30 /* one second, played once */
#define PART1   30 /* one second, repeated until the end of the boot */
#define SPOT    0.25

static int width, height;

/* Prints the error and stops. */
static void die(const char *what)
{
    fprintf(stderr, "frames: %s: %s\n", what, strerror(errno));
    exit(1);
}

/* Stores a 32-bit number with the most significant byte first. */
static uint8_t *be32(uint8_t *p, uint32_t v)
{
    p[0] = v >> 24, p[1] = v >> 16, p[2] = v >> 8, p[3] = v;
    return p + 4;
}

/* CRC-32 of a chunk, one bit at a time. */
static uint32_t crc32(const uint8_t *p, size_t n)
{
    uint32_t c = ~0u;

    while (n--) {
        c ^= *p++;
        for (int k = 0; k < 8; k++)
            c = c & 1 ? 0xedb88320 ^ c >> 1 : c >> 1;
    }
    return ~c;
}

/* Writes one chunk of a PNG file: length, type, data, CRC of the type and the data. */
static void chunk(FILE *f, const char *type, const uint8_t *data, size_t n)
{
    uint8_t *b = malloc(n + 12);

    be32(b, n);
    memcpy(b + 4, type, 4);
    if (n)
        memcpy(b + 8, data, n);
    be32(b + 8 + n, crc32(b + 4, n + 4));
    if (fwrite(b, 1, n + 12, f) != n + 12)
        die("write");
    free(b);
}

/* Writes an image of 16 colors; pixels has one byte (0 to 15) per pixel. */
static void png(const char *path, const uint8_t *pixels)
{
    size_t row = 1 + (width + 1) / 2, n = row * height, out = 0;
    uint8_t *raw = calloc(1, n), *z = malloc(n + n / 65535 * 5 + 16);
    uint8_t head[13] = {0}, palette[48];
    uint32_t a = 1, b = 0;
    FILE *f = fopen(path, "wb");

    if (!f || !raw || !z)
        die(path);
    for (int y = 0; y < height; y++) /* each row starts with a filter byte, 0 here */
        for (int x = 0; x < width; x++)
            raw[y * row + 1 + x / 2] |= pixels[y * width + x] << (x & 1 ? 0 : 4);
    z[out++] = 0x78, z[out++] = 0x01; /* header of zlib, then blocks "stored" */
    for (size_t i = 0; i < n; i += 65535) {
        size_t len = n - i < 65535 ? n - i : 65535;

        z[out++] = i + len == n;
        z[out++] = len, z[out++] = len >> 8, z[out++] = ~len, z[out++] = ~len >> 8;
        memcpy(z + out, raw + i, len);
        out += len;
    }
    for (size_t i = 0; i < n; i++)
        a = (a + raw[i]) % 65521, b = (b + a) % 65521;
    out = be32(z + out, b << 16 | a) - z;
    be32(head, width), be32(head + 4, height);
    head[8] = 4, head[9] = 3; /* 4 bits per pixel, indexed colors */
    for (int i = 0; i < 16; i++) /* from black to the green of the ring */
        palette[3 * i] = 4 * i, palette[3 * i + 1] = 15 * i, palette[3 * i + 2] = 9 * i;
    fwrite("\x89PNG\r\n\x1a\n", 1, 8, f);
    chunk(f, "IHDR", head, sizeof(head));
    chunk(f, "PLTE", palette, sizeof(palette));
    chunk(f, "IDAT", z, out);
    chunk(f, "IEND", NULL, 0);
    if (fclose(f))
        die(path);
    free(raw), free(z);
}

/* Draws the ring: "open" is the visible part (0 to 1), "turn" the position of the bright spot. */
static void ring(uint8_t *pixels, double open, double turn)
{
    double size = width < height ? width : height;

    for (int y = 0; y < height; y++)
        for (int x = 0; x < width; x++) {
            double dx = x - (width - 1) / 2.0, dy = y - (height - 1) / 2.0;
            double r = hypot(dx, dy) / size, angle = atan2(dx, -dy) / (2 * M_PI);
            double edge = 6 - fabs(r - 0.40) * 150; /* soft edges, about 2 pixels */
            double light;

            angle -= floor(angle);
            light = fmod(turn - angle + 2, 1.0); /* distance behind the spot */
            light = angle <= open ? (light < SPOT ? 1 - 0.6 * light / SPOT : 0.4) : 0;
            edge = edge < 0 ? 0 : edge > 1 ? 1 : edge;
            pixels[y * width + x] = (uint8_t)(15 * edge * light + 0.5);
        }
}

int main(int argc, char **argv)
{
    char path[4096];
    uint8_t *pixels;
    FILE *f;

    if (argc != 4 || (width = atoi(argv[2])) <= 0 || (height = atoi(argv[3])) <= 0) {
        fprintf(stderr, "usage: frames DIRECTORY WIDTH HEIGHT\n");
        return 2;
    }
    pixels = malloc((size_t)width * height);
    for (int i = -1; i < 2; i++) {
        snprintf(path, sizeof(path), i < 0 ? "%s" : "%s/part%d", argv[1], i);
        if (mkdir(path, 0777) && errno != EEXIST)
            die(path);
    }
    for (int i = 0; i < PART0 + PART1; i++) {
        int second = i >= PART0;
        double t = second ? (double)(i - PART0) / PART1 : (double)i / PART0;

        ring(pixels, second ? 1 : t, t);
        snprintf(path, sizeof(path), "%s/part%d/%04d.png", argv[1], second, i - second * PART0);
        png(path, pixels);
    }
    snprintf(path, sizeof(path), "%s/desc.txt", argv[1]);
    f = fopen(path, "w");
    if (!f)
        die(path);
    /* c: always complete, once. f: loop, and fade out in 10 frames when the boot ends. */
    fprintf(f, "%d %d %d\nc 1 0 part0 #000000\nf 0 0 part1 10 #000000\n", width, height, FPS);
    return fclose(f) ? 1 : 0;
}
