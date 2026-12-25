# Makefile - serve is a program for this machine; ota.sh talks to the device.
#
#   make packages    $AA_WORK/ota/full.zip and incremental.zip, for the virtual device
HOST_PROGS := serve
include ../common.mk

packages:
	./make-packages.sh
.PHONY: packages
