/* main.c - a program that uses libgreet */
#include <stdio.h>
#include "greet.h"

/* Greet the person named on the command line. */
int main(int argc, char **argv)
{
    puts(greet(argc > 1 ? argv[1] : "Android"));
    return 0;
}
