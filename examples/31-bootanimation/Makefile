# Makefile - the frames of a boot animation, and the archive that /system/bin/bootanimation plays.
# The images are stretched to the whole panel: give them its ratio (here 720x1348, divided by 2).
HOST_PROGS := frames
LDLIBS     := -lm
SIZE       := 360 674
include ../common.mk

all: bin/bootanimation.zip

bin/bootanimation.zip: bin/frames bootanim.py Makefile
	bin/frames bin/pieces $(SIZE)
	./bootanim.py pack bin/pieces $@
