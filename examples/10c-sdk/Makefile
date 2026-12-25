# Makefile - an SDK with our own API, a program compiled against it, and the real library.
#
#   bin/opal-stubs.jar   what a partner receives      bin/opal.jar     the real library, in DEX
#   bin/client.jar       the program of the partner, in DEX
# android-opal.jar, the extended android.jar (44 MB), stays in $(AA_WORK)/build/10c-sdk.
include ../common.mk
OUT  := $(AA_WORK)/build/10c-sdk
RUN  := $(abspath $(HERE)container.sh)
JARS := $(TOOLS)/metalava/metalava-1.0.0-alpha16.jar

all: bin/opal-stubs.jar bin/client.jar bin/opal.jar

$(JARS): metalava.lock | $(NDK)/source.properties
	./fetch-metalava.sh
	@touch $@

bin/opal-stubs.jar: mksdk.sh $(wildcard api/*.txt) $(shell find src/lib -type f) $(JARS)
	@mkdir -p bin
	./mksdk.sh build
	cp $(OUT)/opal-stubs.jar $@

# $(call compile,NAME,SOURCES,CLASS PATH): javac, then D8. The class files stay in the /tmp of
# the container, which disappears with it.
define compile
	@mkdir -p bin $(OUT)/$1
	cp -r $2/. $(OUT)/$1/
	cd $(OUT)/$1 && $(RUN) sh -ec 'mkdir /tmp/classes; \
	    javac -nowarn -source 17 -target 17 -Xlint:-options -cp $3 -d /tmp/classes $$(find org -name "*.java"); \
	    java -cp $(TOOLS)/r8.jar com.android.tools.r8.D8 --release --min-api 35 --lib $3 \
	        --output $(OUT)/$1.jar $$(find /tmp/classes -name "*.class")'
	cp $(OUT)/$1.jar $@
endef

# The partner compiles against the extended SDK only; the library, against the module API.
bin/client.jar: $(shell find src/client -type f) bin/opal-stubs.jar
	$(call compile,client,src/client,$(OUT)/android-opal.jar)
bin/opal.jar: $(shell find src/lib -type f) | $(JARS)
	$(call compile,opal,src/lib,$(TOOLS)/sdk/module-lib/android.jar)
