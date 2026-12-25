# Makefile - Kotlin and Java in one program, compiled step by step by build.sh.
include ../common.mk

RUN  := $(abspath ../container.sh)
B    := $(AA_WORK)/build/04e-kotlin
COR  := $(TOOLS)/maven/kotlinx-coroutines-core-jvm-1.11.0.jar
SUM  := d1d75aa01dffbb4d1c520e67e4c4e7f5f6174718e7cb4632412503f2f0e604fa
SRC  := $(shell find src -type f)

all: bin/kt-d8.jar

# The library of coroutines is not part of the language: one file of Maven Central.
$(COR):
	@mkdir -p $(dir $@)
	curl -fsSL -o $@.part https://repo1.maven.org/maven2/org/jetbrains/kotlinx/kotlinx-coroutines-core-jvm/1.11.0/$(notdir $@)
	echo "$(SUM)  $@.part" | sha256sum -c --quiet
	mv $@.part $@

bin/kt-d8.jar: $(SRC) build.sh keep.txt $(COR) | $(NDK)/source.properties
	@mkdir -p bin $(B)
	cp -r src build.sh keep.txt $(B)/
	cd $(B) && $(RUN) bash build.sh $(TOOLS) $(COR) > build.txt
	cat $(B)/build.txt
	cp $(B)/kt-d8.jar $(B)/kt-r8.jar $(B)/build.txt bin/
