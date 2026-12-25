# app.mk - build an APK with the tools that Gradle and Soong call, one visible step each.
#
#   APP       name of the package file         SDK   public (default), system or module-lib
#   KOTLIN=1  also compile src/**/*.kt         KEY   key of apksigner (default: a test key);
#                                              $(TOOLS)/platform.p12 is the key of the platform
#   CLASSPATH_EXTRA  other .jar files to compile against, separated by ":"
# Sources: AndroidManifest.xml, res/, assets/, src/**/*.java, aidl/**/*.aidl, jni/*.c, jni/*.cpp
#
# The steps run in $(AA_WORK)/build/$(APP), which the container can always see, and the
# result is copied to bin/.
SDK   ?= public
JAR   := $(TOOLS)/sdk/$(SDK)/android.jar
RUN   := $(abspath $(HERE)container.sh)
INPUT := $(wildcard AndroidManifest.xml res assets src aidl jni)
FILES := $(shell find $(INPUT) -type f 2>/dev/null)
JNI   := $(wildcard jni/*.c jni/*.cpp)
A     := $(AA_WORK)/build/$(APP)

bin/$(APP).apk: $(FILES) | $(NDK)/source.properties
	@mkdir -p bin $(A)
	cd $(A) && rm -rf src aidl jni res assets gen classes dex lib *.apk *.zip
	cp -r $(INPUT) $(A)/
	cd $(A) && mkdir -p gen classes dex lib/$(ABI)
	@# 1. resources: compile, link, and generate R.java
	$(if $(wildcard res),cd $(A) && $(TOOLS)/bin/aapt2 compile --dir res -o res.zip)
	cd $(A) && $(TOOLS)/bin/aapt2 link -I $(JAR) --manifest AndroidManifest.xml --java gen \
	    --auto-add-overlay $(if $(wildcard assets),-A assets) -o app.apk $(if $(wildcard res),res.zip)
	@# 2. interfaces: AIDL to Java
	$(if $(wildcard aidl),cd $(A) && $(TOOLS)/bin/aidl --lang=java --min_sdk_version=35 -I aidl -o gen \
	    $$(find aidl -name '*.aidl') && sed -i '/@android.annotation.Hide$$/d' $$(find gen -name '*.java'))
	@# 3. and 4. sources to class files, then to DEX, in one container
	cd $(A) && $(RUN) sh -ec '\
	    $(if $(KOTLIN),$(TOOLS)/kotlinc/bin/kotlinc -nowarn -jvm-target 17 -cp $(JAR):$(CLASSPATH_EXTRA) \
	        -d classes src gen;) \
	    f=$$(find src gen -name "*.java"); [ -z "$$f" ] || javac -nowarn -source 17 -target 17 -Xlint:-options \
	        -cp $(JAR):classes:$(CLASSPATH_EXTRA) -d classes $$f; \
	    java -cp $(TOOLS)/r8.jar com.android.tools.r8.D8 --release --min-api 35 --lib $(JAR) --output dex \
	        $(if $(KOTLIN),$(TOOLS)/kotlinc/lib/kotlin-stdlib.jar) $$(find classes -name "*.class")'
	@# 5. native library
	$(if $(JNI),cd $(A) && $(NCXX) -O2 -g -ffile-prefix-map=$(CURDIR)=. -ffile-prefix-map=$(TOOLS)=tools -Wall $(CFLAGS_EXTRA) -shared -fPIC -Wl$(comma)-z$(comma)max-page-size=16384 \
	    -o lib/$(ABI)/lib$(APP).so $(JNI) $(LDLIBS))
	@# 6. package, align, sign
	cd $(A)/dex && zip -q ../app.apk *.dex
	$(if $(JNI),cd $(A) && zip -q -0 app.apk lib/$(ABI)/lib$(APP).so)
	cd $(A) && LD_LIBRARY_PATH=$(TOOLS)/lib64 $(TOOLS)/bin/zipalign -P 16 -f 4 app.apk aligned.apk
	@[ -f $(TOOLS)/test.jks ] || $(RUN) keytool -genkeypair -keystore $(TOOLS)/test.jks -storepass android \
	    -alias test -keyalg EC -validity 10000 -dname "CN=Test key of the examples" 2>/dev/null
	cd $(A) && $(RUN) apksigner sign --ks $(or $(KEY),$(TOOLS)/test.jks) --ks-pass pass:android \
	    --v4-signing-enabled false --out signed.apk aligned.apk
	cp $(A)/signed.apk $@

comma := ,
