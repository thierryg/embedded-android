# vendor/example/opal/legacy/Android.mk - modules as they were written before Soong
LOCAL_PATH := $(call my-dir)

include $(CLEAR_VARS)
LOCAL_MODULE := opal-ping
LOCAL_MODULE_TAGS := optional
LOCAL_SRC_FILES := opal_ping.c
LOCAL_CFLAGS := -Wall -Werror
LOCAL_SHARED_LIBRARIES := liblog libcutils
LOCAL_VENDOR_MODULE := true
ifeq ($(TARGET_ARCH),arm64)
LOCAL_CFLAGS += -DOPAL_FAST
endif
include $(BUILD_EXECUTABLE)

include $(CLEAR_VARS)
LOCAL_PACKAGE_NAME := OpalLegacy
LOCAL_SRC_FILES := $(call all-java-files-under, src)
LOCAL_CERTIFICATE := platform
LOCAL_PRIVILEGED_MODULE := true
LOCAL_SDK_VERSION := system_current
include $(BUILD_PACKAGE)

include $(CLEAR_VARS)
LOCAL_MODULE := opal-legacy.conf
LOCAL_MODULE_CLASS := ETC
LOCAL_MODULE_PATH := $(TARGET_OUT_VENDOR)/etc/opal
LOCAL_SRC_FILES := opal-legacy.conf
include $(BUILD_PREBUILT)
