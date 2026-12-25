# Makefile - the opal service, compiled outside the tree of Android.
#
#   bin/org.example.opal.jar        the API: IOpalManager and OpalManager (shared library)
#   bin/opal-service.jar            the service, loaded by system_server
#   bin/libopal_service_jni.so      its native half
#   bin/OpalOverlay.apk             the overlay that names the class of the service
#   bin/OpalResources.apk           the package that declares the permission
#   bin/OpalDemo.apk                an application
#
#   make check          the service in a process of its own, on the first virtual device
#   make check-system   the service in system_server, on the second one (3 to 4 minutes)
include ../common.mk

JAR   := $(TOOLS)/sdk/module-lib/android.jar
RUN   := $(abspath ../container.sh)
W     := $(AA_WORK)/build/30-system-service
D8    := java -cp $(TOOLS)/r8.jar com.android.tools.r8.D8 --release --min-api 35 --lib $(JAR)
JAVA  := javac -nowarn -source 17 -target 17 -Xlint:-options -cp
DIRS  := aidl framework service demo resources overlay
SRC   := $(shell find $(DIRS) -type f)
JARS  := org.example.opal.jar opal-service.jar libopal_service_jni.so
APKS  := OpalOverlay.apk OpalResources.apk OpalDemo.apk
OUT   := $(addprefix bin/,$(JARS) $(APKS))

all: $(OUT)

$(OUT) &: $(SRC) Makefile | $(NDK)/source.properties
	@mkdir -p bin $(addprefix $(W)/,gen hidden api impl app dex)
	cp -r $(DIRS) $(W)/
	@# the interface: AIDL to Java
	cd $(W) && $(TOOLS)/bin/aidl --lang=java --min_sdk_version=35 -I aidl -o gen \
	    $$(find aidl -name '*.aidl') && sed -i '/@android.annotation.Hide$$/d' $$(find gen -name '*.java')
	@# the stubs of the hidden classes, the library, the service, the application
	cd $(W) && $(RUN) sh -ec '\
	    $(JAVA) $(JAR) -d hidden $$(find service/stubs -name "*.java"); \
	    $(JAVA) hidden:$(JAR) -d api $$(find gen framework -name "*.java"); \
	    $(JAVA) hidden:$(JAR):api -d impl $$(find service/src -name "*.java"); \
	    $(JAVA) $(JAR):api -d app $$(find demo/src -name "*.java"); \
	    $(D8) --output org.example.opal.jar $$(find api -name "*.class"); \
	    $(D8) --classpath hidden --output opal-service.jar $$(find api impl -name "*.class"); \
	    $(D8) --classpath api --output dex $$(find app -name "*.class")'
	$(NCXX) -O2 -g -Wall -Wextra -shared -fPIC -Wl,-z,max-page-size=16384 \
	    -o $(W)/libopal_service_jni.so service/jni/opal_jni.cpp -llog
	@# the three packages: resources, then code, alignment, signature
	cd $(W) && for p in Overlay:overlay Resources:resources Demo:demo; do \
	    n=Opal$${p%:*}; d=$${p#*:}; r=; \
	    if [ -d $$d/res ]; then $(TOOLS)/bin/aapt2 compile --dir $$d/res -o $$d.zip; r=$$d.zip; fi; \
	    $(TOOLS)/bin/aapt2 link -I $(JAR) --no-resource-removal \
	        --manifest $$d/AndroidManifest.xml -o $$n.tmp.apk $$r || exit 1; \
	    [ $$d != demo ] || (cd dex && zip -q ../$$n.tmp.apk classes.dex); \
	    LD_LIBRARY_PATH=$(TOOLS)/lib64 $(TOOLS)/bin/zipalign -f 4 $$n.tmp.apk $$n.aligned.apk || exit 1; \
	done
	@[ -f $(TOOLS)/test.jks ] || $(RUN) keytool -genkeypair -keystore $(TOOLS)/test.jks -storepass android \
	    -alias test -keyalg EC -validity 10000 -dname "CN=Test key of the examples" 2>/dev/null
	cd $(W) && $(RUN) sh -ec 'for n in OpalOverlay OpalResources OpalDemo; do \
	    apksigner sign --ks $(TOOLS)/test.jks --ks-pass pass:android --v4-signing-enabled false \
	        --out $$n.apk $$n.aligned.apk; done'
	cd $(W) && cp $(JARS) $(APKS) $(CURDIR)/bin/
	touch $(OUT)

check-system: all
	@./check-system.sh

.PHONY: check-system
