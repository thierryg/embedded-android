# Makefile - the test program, with the GoogleTest of the NDK.
PROGS := OpalProductTest
include ../common.mk
GTEST := $(NDK)/sources/third_party/googletest
CFLAGS_EXTRA := -I$(GTEST)/include -I$(GTEST)
EXTRA_SRCS := $(GTEST)/src/gtest-all.cc
LDLIBS := -llog
