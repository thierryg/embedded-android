# Makefile - the product partition of a small product: overlays, configuration files, boot
# animation, and the kiosk of ../31-kiosk.
#
#   make                 bin/OpalFrameworkOverlay.apk, bin/OpalSettingsOverlay.apk
#   make check           the XML files and the overlays, without a device
#   make check-product   everything, on the second virtual device (about 4 minutes)
include ../common.mk

JAR := $(TOOLS)/sdk/module-lib/android.jar
RUN := $(abspath ../container.sh)
W   := $(AA_WORK)/build/31-product
SRC := $(shell find framework-overlay settings-overlay -type f)
OUT := bin/OpalFrameworkOverlay.apk bin/OpalSettingsOverlay.apk

all: $(OUT)

# An overlay is a package without code: resources, alignment, signature.
$(OUT) &: $(SRC) Makefile
	@mkdir -p bin $(W)
	cp -r framework-overlay settings-overlay $(W)/
	cd $(W) && for p in Framework:framework-overlay Settings:settings-overlay; do \
	    n=Opal$${p%:*}Overlay; d=$${p#*:}; \
	    $(TOOLS)/bin/aapt2 compile --dir $$d/res -o $$d.zip && \
	    $(TOOLS)/bin/aapt2 link -I $(JAR) --no-resource-removal \
	        --manifest $$d/AndroidManifest.xml -o $$n.tmp.apk $$d.zip && \
	    LD_LIBRARY_PATH=$(TOOLS)/lib64 $(TOOLS)/bin/zipalign -f 4 $$n.tmp.apk $$n.aligned.apk || exit 1; \
	done
	@[ -f $(TOOLS)/test.jks ] || $(RUN) keytool -genkeypair -keystore $(TOOLS)/test.jks -storepass android \
	    -alias test -keyalg EC -validity 10000 -dname "CN=Test key of the examples" 2>/dev/null
	cd $(W) && $(RUN) sh -ec 'for n in OpalFrameworkOverlay OpalSettingsOverlay; do \
	    apksigner sign --ks $(TOOLS)/test.jks --ks-pass pass:android --v4-signing-enabled false \
	        --out $$n.apk $$n.aligned.apk; done'
	cd $(W) && cp $(notdir $(OUT)) $(CURDIR)/bin/

check-product: all
	$(MAKE) -C ../31-kiosk
	$(MAKE) -C ../31-bootanimation
	@./check-product.sh

.PHONY: check-product
