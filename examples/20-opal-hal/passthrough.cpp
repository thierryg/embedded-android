/*
 * passthrough.cpp - load a HAL that has no process: the gralloc mapper, a library of the vendor.
 *
 * Usage: passthrough
 *
 * A process that draws maps the graphic buffers many times per second: a transaction for each
 * would cost too much. The mapper is therefore loaded in the process of the caller, in the
 * linker namespace "sphal". The manifest of the vendor gives the name of the library.
 */
#include <android/binder_manager.h>
#include <dlfcn.h>

#include <cstdio>
#include <string>
#include <vector>

/* The first field of the table of functions, android/hardware/graphics/mapper/IMapper.h. */
struct Mapper {
    unsigned version;
};

int main() {
    std::vector<std::string> instances;

    /* [snippet:passthrough] */
    AServiceManager_forEachDeclaredInstance("mapper", &instances,
                                            [](const char* name, void* list) {
        static_cast<std::vector<std::string>*>(list)->push_back(name);
    });
    for (const std::string& name : instances) {
        /* Loads /vendor/lib64/hw/mapper.NAME.so, if the manifest declares mapper/NAME. */
        void* library =
                AServiceManager_openDeclaredPassthroughHal("mapper", name.c_str(), RTLD_NOW);
        printf("mapper/%s: %s\n", name.c_str(), library ? "loaded in this process" : dlerror());
        if (!library) continue;
        auto load = reinterpret_cast<int (*)(Mapper**)>(dlsym(library, "AIMapper_loadIMapper"));
        Mapper* mapper = nullptr;
        if (load && load(&mapper) == 0) printf("  version %u\n", mapper->version);
    }
    /* [/snippet] */
    return instances.empty();
}
