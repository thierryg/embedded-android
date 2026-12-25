/*
 * logtail.c - print the last lines of the log with functions that the NDK does not offer.
 *
 * android_logger_list_*() are exported by /system/lib64/liblog.so for modules and vendor
 * code (tags systemapi and llndk). The stub of the NDK leaves them out, so this program
 * links only with a stub made from liblog.map.txt with the option --systemapi.
 */
#include <android/log.h>
#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/types.h>

/* Copy of system/logging/liblog/include/log/log_read.h, which is not in the NDK. */
struct logger_entry {
    uint16_t len, hdr_size;
    int32_t pid;
    uint32_t tid, sec, nsec, lid, uid;
};
union log_msg {
    unsigned char buf[5 * 1024 + 1];
    struct logger_entry entry;
} __attribute__((aligned(4)));
struct logger_list;
struct logger_list *android_logger_list_open(log_id_t id, int mode, unsigned int tail, pid_t pid);
int android_logger_list_read(struct logger_list *list, union log_msg *msg);
void android_logger_list_free(struct logger_list *list);
#define ANDROID_LOG_NONBLOCK 0x00000800

/* Print the last lines of the buffer "main": priority, tag, and text of each. */
int main(int argc, char **argv)
{
    unsigned int tail = argc > 1 ? strtoul(argv[1], NULL, 10) : 5;
    struct logger_list *list = android_logger_list_open(LOG_ID_MAIN, ANDROID_LOG_NONBLOCK, tail, 0);
    if (!list) {
        perror("android_logger_list_open");
        return 1;
    }
    union log_msg msg;
    int lines = 0;
    while (android_logger_list_read(list, &msg) > 0) {
        /* payload: one byte of priority, the tag, a zero, the text, a zero */
        const char *payload = (const char *)msg.buf + msg.entry.hdr_size;
        const char *tag = payload + 1;
        int size = msg.entry.len - 1, used = 0;
        while (used < size && tag[used])
            used++;
        printf("%c/%.*s(%d): %.60s\n", "??VDIWEFS"[payload[0] & 7], used, tag, msg.entry.pid,
               used < size ? tag + used + 1 : "");
        lines++;
    }
    android_logger_list_free(list);
    fprintf(stderr, "%d lines read\n", lines);
    return 0;
}
