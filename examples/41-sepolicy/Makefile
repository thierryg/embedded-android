# Makefile - nothing to compile: the scripts use the policy of the device and the tools of the build.
#
#   make policy      copy the policy of the device to $AA_WORK/sepolicy
#   make opal        compile it with the domain opald, and check every "neverallow"
include ../common.mk

policy:
	./fetch.sh
opal:
	./compile.sh aosp/device/example/opal/sepolicy/private/opald.te
.PHONY: policy opal
