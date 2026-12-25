// vault.cpp - the program that runs inside the virtual machine: it keeps a code and never gives it.
//
// Commands, one per line, on vsock port 7000: "put CODE", "try CODE", "info".
// After three wrong tries, the code is erased. The state is in the encrypted storage of the VM:
// nothing outside the VM can set the counter back... except by giving an old copy of the disk.
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <linux/vm_sockets.h>  // after sys/socket.h
#include <sys/utsname.h>
#include <unistd.h>

#include <string>

// [snippet:api]
// The functions of libvm_payload.so that we use (vm_payload.h is not in the NDK).
extern "C" {
void AVmPayload_notifyPayloadReady();
void AVmPayload_getVmInstanceSecret(const void* id, size_t id_size, void* secret, size_t size);
const char* AVmPayload_getEncryptedStoragePath();
bool AVmPayload_isNewInstance();
}
// [/snippet]

struct State {
    char code[32];
    int wrong;
};
static std::string path;  // of the state, in the encrypted storage

// load: read the state; an empty one if there is no file
static State load() {
    State state = {};
    if (FILE* f = fopen(path.c_str(), "re")) {
        if (fread(&state, sizeof state, 1, f) != 1) state = {};
        fclose(f);
    }
    return state;
}

// save: write the state and wait until it is on the disk
static void save(const State& state) {
    if (FILE* f = fopen(path.c_str(), "we")) {
        fwrite(&state, sizeof state, 1, f);
        fflush(f);
        fsync(fileno(f));
        fclose(f);
    }
}

// first_line: the first line of a small file, for "info"
static std::string first_line(const char* name) {
    char line[128] = "?";
    if (FILE* f = fopen(name, "re")) {
        if (!fgets(line, sizeof line, f)) line[0] = 0;
        fclose(f);
    }
    line[strcspn(line, "\n")] = 0;
    return line;
}

// info: what the program sees around it, and four bytes of its secret, to compare two starts
static std::string info() {
    utsname u;
    uname(&u);
    unsigned char s[32];
    AVmPayload_getVmInstanceSecret("opal.v1", 7, s, sizeof s);
    char text[400];
    snprintf(text, sizeof text, "Linux %s, uid %d, %s, %s, %s instance, secret %02x%02x%02x%02x...",
             u.release, getuid(), first_line("/proc/self/attr/current").c_str(),
             first_line("/proc/meminfo").c_str(), AVmPayload_isNewInstance() ? "new" : "known",
             s[0], s[1], s[2], s[3]);
    return text;
}

// [snippet:command]
// answer: execute one command; the code itself is never in an answer
static std::string answer(const std::string& line) {
    State state = load();
    if (line.starts_with("put ")) {
        state = {};
        line.copy(state.code, sizeof state.code - 1, 4);
        save(state);
        return "stored";
    }
    if (line.starts_with("try ")) {
        if (!state.code[0]) return "empty";
        if (line.substr(4) == state.code) {
            state.wrong = 0;
            save(state);
            return "yes";
        }
        if (++state.wrong >= 3) state = {};
        save(state);  // before the answer: a power cut must not give a free try
        return state.code[0] ? "no, wrong tries: " + std::to_string(state.wrong) : "no, erased";
    }
    return line == "info" ? info() : "?";
}
// [/snippet]

// [snippet:main]
// AVmPayload_main: entry point, called by microdroid_launcher after dlopen()
extern "C" int AVmPayload_main() {
    path = std::string(AVmPayload_getEncryptedStoragePath()) + "/vault";
    int listener = socket(AF_VSOCK, SOCK_STREAM | SOCK_CLOEXEC, 0);
    sockaddr_vm address = {};
    address.svm_family = AF_VSOCK;
    address.svm_port = 7000;
    address.svm_cid = VMADDR_CID_ANY;
    if (bind(listener, reinterpret_cast<sockaddr*>(&address), sizeof address) || listen(listener, 1)) {
        perror("vault: vsock");
        return 1;
    }
    printf("vault: ready\n");  // goes to the log of the VM
    fflush(stdout);
    AVmPayload_notifyPayloadReady();  // onPayloadReady() in the application
    for (;;) {
        FILE* client = fdopen(accept4(listener, nullptr, nullptr, SOCK_CLOEXEC), "r+e");
        char line[128];
        while (client && fgets(line, sizeof line, client)) {
            line[strcspn(line, "\r\n")] = 0;
            fseek(client, 0, SEEK_CUR);  // between a read and a write on the same stream
            fprintf(client, "%s\n", answer(line).c_str());
            fflush(client);
        }
        if (client) fclose(client);
    }
}
// [/snippet]
