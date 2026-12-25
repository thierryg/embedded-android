# Makefile - a target package and its overlay, two APK files that only contain resources
include ../common.mk

RUN := $(abspath $(HERE)container.sh)
JAR := $(TOOLS)/sdk/public/android.jar
B   := $(AA_WORK)/build/08-products

all: bin/panel.apk bin/garnet.apk

# The steps that Soong takes for a runtime_resource_overlay: compile, link, align, sign
bin/%.apk: rro/%/AndroidManifest.xml $(wildcard rro/*/res/values/*.xml) | $(NDK)/source.properties
	@mkdir -p bin $(B)
	$(TOOLS)/bin/aapt2 compile --dir rro/$*/res -o $(B)/$*.zip
	$(TOOLS)/bin/aapt2 link -I $(JAR) --manifest $< --no-resource-deduping -o $(B)/$*.raw.apk $(B)/$*.zip
	LD_LIBRARY_PATH=$(TOOLS)/lib64 $(TOOLS)/bin/zipalign -f 4 $(B)/$*.raw.apk $(B)/$*.aligned.apk
	@[ -f $(TOOLS)/test.jks ] || $(RUN) keytool -genkeypair -keystore $(TOOLS)/test.jks -storepass android \
	    -alias test -keyalg EC -validity 10000 -dname "CN=Test key of the examples" 2>/dev/null
	$(RUN) apksigner sign --ks $(TOOLS)/test.jks --ks-pass pass:android --v4-signing-enabled false \
	    --out $(B)/$*.apk $(B)/$*.aligned.apk
	cp $(B)/$*.apk $@
