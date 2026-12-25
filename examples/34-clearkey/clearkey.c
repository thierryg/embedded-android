/*
 * clearkey.c - play an encrypted video with MediaDrm and the ClearKey scheme.
 *
 * The program takes an MP4 file with one H.264 track (../34-mediacodec makes one), encrypts
 * each sample in memory as the scheme "cenc" does (AES-128 in counter mode, the first bytes
 * stay clear), then plays the role of a player and of a license server:
 *   1. it opens a session in the DRM plugin and gets a key request from the initialization data;
 *   2. the "server" answers with a key, in the JSON format of ClearKey;
 *   3. it connects the session to the decoder with a MediaCrypto, and queues encrypted samples.
 * The key never passes through the decoder. With -n the license is not provided, with -c the
 * samples are not encrypted: the checksum of the pictures must be the same as without option.
 *
 * Usage: clearkey [-n | -c] FILE.mp4
 */
#include <dlfcn.h>
#include <fcntl.h>
#include <media/NdkMediaCodec.h>
#include <media/NdkMediaCrypto.h>
#include <media/NdkMediaDrm.h>
#include <media/NdkMediaExtractor.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "aes.h"

enum { CLEAR = 96 };        /* bytes at the beginning of a sample that stay readable */

static const uint8_t clearkey_uuid[16] = { 0xe2, 0x71, 0x9d, 0x58, 0xa9, 0x85, 0xb3, 0xc9,
                                           0x78, 0x1a, 0xb0, 0x30, 0xaf, 0x78, 0xd3, 0x0e };
static uint32_t checksum = 2166136261u;     /* FNV-1a of the decoded pictures */
static uint8_t key_id[16] = "book-example-key", key[16] = "0123456789abcdef";

/* Stop with a message when a call fails. */
static void check(media_status_t status, const char *what)
{
    if (status == AMEDIA_OK)
        return;
    fprintf(stderr, "clearkey: %s: error %d\n", what, status);
    exit(1);
}

/* Base64 in its "URL" variant without padding, the one of the ClearKey format. */
static const char *base64url(const uint8_t *in, int n, char *out)
{
    static const char digit[] =
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
    char *p = out;

    for (int i = 0; i < n; i += 3) {
        uint32_t v = in[i] << 16 | (i + 1 < n ? in[i + 1] << 8 : 0) |
                     (i + 2 < n ? in[i + 2] : 0);
        for (int k = 0; k < (i + 2 < n ? 4 : n - i + 1); k++)
            *p++ = digit[v >> (18 - 6 * k) & 63];
    }
    *p = 0;
    return out;
}

/* Encrypt a buffer in place: the counter block is the vector of the sample, then a counter. */
static void encrypt_ctr(uint8_t *data, size_t size, const uint8_t iv[16])
{
    uint8_t round_keys[176], counter[16], stream[16];

    aes128_expand(key, round_keys);
    memcpy(counter, iv, 16);
    for (size_t i = 0; i < size; i++) {
        if (i % 16 == 0) {
            aes128_encrypt(round_keys, counter, stream);
            for (int k = 15; k >= 8 && ++counter[k] == 0; k--)
                ;
        }
        data[i] ^= stream[i % 16];
    }
}

/* [snippet:license] */
/* Get a key request from the plugin, and give it the answer that a license server would send. */
static void get_license(AMediaDrm *drm, const AMediaDrmSessionId *session, int refuse)
{
    /* the "pssh" box of the file: identifier of the scheme, then the list of the keys */
    uint8_t pssh[52] = { 0, 0, 0, 52, 'p', 's', 's', 'h', 1, 0, 0, 0,
                         0x10, 0x77, 0xef, 0xec, 0xc0, 0xb2, 0x4d, 0x02,
                         0xac, 0xe3, 0x3c, 0x1e, 0x52, 0xe2, 0xfb, 0x4b, 0, 0, 0, 1 };
    const uint8_t *request;
    size_t size;
    char id64[32], key64[32], answer[256];
    AMediaDrmKeySetId keys;

    memcpy(pssh + 32, key_id, 16);
    check(AMediaDrm_getKeyRequest(drm, session, pssh, sizeof(pssh), "video/mp4",
                                  KEY_TYPE_STREAMING, NULL, 0, &request, &size),
          "getKeyRequest");
    printf("request  %.*s\n", (int)size, request);
    if (refuse)
        return;
    snprintf(answer, sizeof(answer),
             "{\"keys\":[{\"kty\":\"oct\",\"kid\":\"%s\",\"k\":\"%s\"}]}",
             base64url(key_id, 16, id64), base64url(key, 16, key64));
    printf("answer   %s\n", answer);
    check(AMediaDrm_provideKeyResponse(drm, session, (uint8_t *)answer, strlen(answer), &keys),
          "provideKeyResponse");
}
/* [/snippet] */

/* Start the Binder threads: the codec and the DRM plugin call this process back. */
static void start_binder_threads(void)
{
    void (*start)(void) = (void (*)(void))
        dlsym(dlopen("libbinder_ndk.so", RTLD_NOW), "ABinderProcess_startThreadPool");

    if (start)
        start();
}

/* Decode the track; every sample is encrypted before the decoder sees it. */
static int play(AMediaExtractor *ex, AMediaCodec *codec, int in_clear)
{
    int count = 0, frames = 0, eos = 0;

    for (int end = 0; !end;) {
        ssize_t i = eos ? -1 : AMediaCodec_dequeueInputBuffer(codec, 10000);
        if (i >= 0) {
            size_t room;
            uint8_t *data = AMediaCodec_getInputBuffer(codec, i, &room);
            ssize_t n = AMediaExtractor_readSampleData(ex, data, room);
            int64_t pts = AMediaExtractor_getSampleTime(ex);

            if (n < 0) {
                AMediaCodec_queueInputBuffer(codec, i, 0, 0, 0,
                                             AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM);
                eos = 1;
                continue;
            }
            if (in_clear) {
                AMediaCodec_queueInputBuffer(codec, i, 0, n, pts, 0);
                AMediaExtractor_advance(ex);
                continue;
            }
            /* [snippet:secure] */
            uint8_t iv[16] = { [7] = (uint8_t)count++ };        /* one vector per sample */
            size_t clear = n < CLEAR ? n : CLEAR, secret = n - clear;   /* one subsample */
            encrypt_ctr(data + clear, secret, iv);
            AMediaCodecCryptoInfo *info = AMediaCodecCryptoInfo_new(
                1, key_id, iv, AMEDIACODECRYPTOINFO_MODE_AES_CTR, &clear, &secret);
            media_status_t status =
                AMediaCodec_queueSecureInputBuffer(codec, i, 0, info, pts, 0);
            /* [/snippet] */
            AMediaCodecCryptoInfo_delete(info);
            if (status != AMEDIA_OK) {
                printf("the sample was refused: error %d\n", status);
                return frames;
            }
            AMediaExtractor_advance(ex);
        }
        AMediaCodecBufferInfo info;
        ssize_t o = AMediaCodec_dequeueOutputBuffer(codec, &info, 10000);
        if (o >= 0) {
            const uint8_t *data = AMediaCodec_getOutputBuffer(codec, o, NULL);
            for (int k = 0; k < info.size; k++)
                checksum = (checksum ^ data[info.offset + k]) * 16777619u;
            frames += info.size > 0;
            end = info.flags & AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM;
            AMediaCodec_releaseOutputBuffer(codec, o, false);
        }
    }
    return frames;
}

int main(int argc, char **argv)
{
    int refuse = argc > 1 && !strcmp(argv[1], "-n");
    int in_clear = argc > 1 && !strcmp(argv[1], "-c"), fd;
    const char *vendor, *version, *mime;
    AMediaExtractor *ex = AMediaExtractor_new();
    AMediaDrmSessionId session;

    if (argc < 2 || (fd = open(argv[argc - 1], O_RDONLY)) < 0) {
        fprintf(stderr, "usage: clearkey [-n | -c] FILE.mp4\n");
        return 2;
    }
    start_binder_threads();
    check(AMediaExtractor_setDataSourceFd(ex, fd, 0, lseek64(fd, 0, SEEK_END)), "extractor");
    AMediaExtractor_selectTrack(ex, 0);
    AMediaFormat *format = AMediaExtractor_getTrackFormat(ex, 0);
    AMediaFormat_getString(format, AMEDIAFORMAT_KEY_MIME, &mime);

    AMediaDrm *drm = AMediaDrm_createByUUID(clearkey_uuid);
    if (!drm)
        check(AMEDIA_ERROR_UNSUPPORTED, "no ClearKey plugin");
    AMediaDrm_getPropertyString(drm, PROPERTY_VENDOR, &vendor);
    AMediaDrm_getPropertyString(drm, PROPERTY_VERSION, &version);
    printf("plugin   %s, version %s\n", vendor, version);
    check(AMediaDrm_openSession(drm, &session), "openSession");
    get_license(drm, &session, refuse);

    /* [snippet:crypto] */
    AMediaCrypto *crypto = AMediaCrypto_new(clearkey_uuid, session.ptr, session.length);
    printf("secure decoder required: %s\n",
           AMediaCrypto_requiresSecureDecoderComponent(mime) ? "yes" : "no");
    AMediaCodec *codec = AMediaCodec_createDecoderByType(mime);
    check(AMediaCodec_configure(codec, format, NULL, crypto, 0), "configure");
    /* [/snippet] */
    check(AMediaCodec_start(codec), "start");
    int frames = play(ex, codec, in_clear);
    printf("decoded  %d frames, checksum %08x\n", frames, checksum);

    AMediaCodec_stop(codec);
    AMediaCodec_delete(codec);
    AMediaCrypto_delete(crypto);
    AMediaDrm_closeSession(drm, &session);
    AMediaDrm_release(drm);
    AMediaExtractor_delete(ex);
    return 0;
}
