# Makefile - a wake lock taken by a native program, and an application with a job and alarms.
PROGS :=
APP   := opalpower
include ../common.mk
include ../19-aidl-service/binder.mk

GEN   := $(AA_WORK)/build/28-power
NAMES := ISystemSuspend IWakeLock WakeLockType

all: bin/wakelock

# --stability vintf: the interface is between partitions, its hash and version are in the code.
$(GEN)/done: $(NAMES:%=hal/android/system/suspend/%.aidl) | $(BINDER_STUB)
	mkdir -p $(GEN)
	$(AIDL) --lang=ndk --structured --stability vintf --min_sdk_version=35 -I hal -h $(GEN) -o $(GEN) $^
	$(call BINDER_FIX,$(GEN))
	touch $@

bin/wakelock: wakelock.cpp $(GEN)/done
	@mkdir -p bin
	$(NCXX) $(CXXFLAGS) $(BINDER_FLAGS) -I$(GEN) -o $@ $< $(NAMES:%=$(GEN)/android/system/suspend/%.cpp) \
	    $(BINDER_STUB)
