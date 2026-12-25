/* opal_ping.c - a program that only writes in the log */
#define LOG_TAG "opal-ping"
#include <log/log.h>

/* Write one line and leave. */
int main(void)
{
    ALOGI("ping");
    return 0;
}
