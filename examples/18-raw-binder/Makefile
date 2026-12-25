# Makefile - programs that use the Binder driver directly, compiled with the NDK.
PROGS := sm server client states world
EXTRA_SRCS := rawbinder.c
include ../common.mk

$(PROGS:%=bin/%): rawbinder.h proto.h
