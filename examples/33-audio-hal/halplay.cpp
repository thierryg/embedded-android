/*
 * halplay.cpp - do what AudioFlinger does: play a sound by talking to the audio HAL directly.
 *
 * The program gets the service android.hardware.audio.core.IModule/default, lists its ports
 * and routes, configures one mix port and one device port, connects them with a patch, opens
 * the output stream, and drives its state machine through the command and reply queues. The
 * samples go through a third queue. After openOutputStream() no Binder call is needed.
 *
 * Usage: halplay [-l] [-t MILLISECONDS]      -l: only list the ports and the routes
 */
#include <aidl/android/hardware/audio/core/IModule.h>
#include <aidl/android/media/audio/common/AudioOutputFlags.h>
#include <dlfcn.h>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>
#include "fmq.h"

using namespace aidl::android::hardware::audio::core;
using namespace aidl::android::media::audio::common;
using Command = StreamDescriptor::Command;
using Reply = StreamDescriptor::Reply;
using ndk::ScopedAStatus;

/* The generated servers mark their objects as stable for vendors. This is a client: nothing to do. */
extern "C" void AIBinder_markVintfStability(AIBinder *) {}

/* Get a service. AServiceManager_getService() is not in the NDK: look it up at run time. */
static ndk::SpAIBinder get_service(const char *name)
{
    void *lib = dlopen("libbinder_ndk.so", RTLD_NOW);
    auto get = reinterpret_cast<AIBinder *(*)(const char *)>(dlsym(lib, "AServiceManager_getService"));

    return ndk::SpAIBinder(get ? get(name) : nullptr);
}

/* Stop when a call to the HAL failed. */
static void check(const ScopedAStatus &status, const char *what)
{
    if (status.isOk())
        return;
    fprintf(stderr, "halplay: %s: %s\n", what, status.getDescription().c_str());
    exit(1);
}

/* Describe one port on one line. */
static void print_port(const AudioPort &p)
{
    bool device = p.ext.getTag() == AudioPortExt::device;
    std::string more;

    if (device)
        more = toString(p.ext.get<AudioPortExt::device>().device.type.type);
    else if (p.flags.getTag() == AudioIoFlags::output)
        more = "output, flags " + std::to_string(p.flags.get<AudioIoFlags::output>());
    else
        more = "input, flags " + std::to_string(p.flags.get<AudioIoFlags::input>());
    printf("%3d  %-6s  %-22s %s\n", p.id, device ? "device" : "mix", p.name.c_str(), more.c_str());
}

/* List the ports, and the routes that connect them. */
static void list(const std::shared_ptr<IModule> &module, const std::vector<AudioPort> &ports)
{
    std::vector<AudioRoute> routes;

    for (const auto &p : ports)
        print_port(p);
    check(module->getAudioRoutes(&routes), "getAudioRoutes");
    for (const auto &r : routes) {
        printf("route");
        for (int id : r.sourcePortIds)
            printf(" %d", id);
        printf(" -> %d\n", r.sinkPortId);
    }
}

/* The three queues of a stream. */
struct Stream {
    Queue<Command> command;
    Queue<Reply> reply;
    Queue<int8_t> data;

    /* [snippet:send] */
    /* Send one command, wait for its reply, and show the state of the stream. */
    Reply send(const Command &c, bool show = true)
    {
        Reply r;

        command.write(&c, 1);
        reply.readBlocking(&r);
        if (show)
            printf("%-18s status %d, state %-8s %6lld frames heard, latency %d ms\n",
                   toString(c.getTag()).c_str(), r.status, toString(r.state).c_str(),
                   (long long)r.observable.frames, r.latencyMs);
        return r;
    }
    /* [/snippet] */
};

/* Apply a port configuration, after the correction that the HAL proposes if it refuses it. */
static int configure(const std::shared_ptr<IModule> &module, AudioPortConfig wanted)
{
    AudioPortConfig suggested;
    bool applied = false;

    check(module->setAudioPortConfig(wanted, &suggested, &applied), "setAudioPortConfig");
    if (!applied) {
        check(module->setAudioPortConfig(suggested, &wanted, &applied), "setAudioPortConfig");
        suggested = wanted;
    }
    return applied ? suggested.id : 0;
}

int main(int argc, char **argv)
{
    int ms = 500, opt;
    bool only_list = false;

    while ((opt = getopt(argc, argv, "lt:")) != -1) {
        if (opt == 'l') only_list = true;
        else if (opt == 't') ms = atoi(optarg);
        else return 2;
    }
    auto module = IModule::fromBinder(get_service("android.hardware.audio.core.IModule/default"));
    if (!module) {
        fprintf(stderr, "halplay: no audio HAL (run as root)\n");
        return 1;
    }
    std::vector<AudioPort> ports;
    check(module->getAudioPorts(&ports), "getAudioPorts");
    if (only_list) {
        list(module, ports);
        return 0;
    }

    /* [snippet:open] */
    /* 1. the first plain output (flags 0 or PRIMARY), and the loudspeaker */
    const AudioPort *mix = nullptr, *device = nullptr;
    for (const auto &p : ports) {
        if (p.ext.getTag() == AudioPortExt::device) {
            const auto &type = p.ext.get<AudioPortExt::device>().device.type.type;
            if (type == AudioDeviceType::OUT_SPEAKER) device = &p;
        } else if (!mix && p.flags.getTag() == AudioIoFlags::output &&
                   p.flags.get<AudioIoFlags::output>() <= 1 << (int)AudioOutputFlags::PRIMARY) {
            mix = &p;
        }
    }
    if (!mix || !device) return 1;

    /* 2. configurations: format of the stream, and device */
    AudioPortConfig stream_config, device_config;
    stream_config.portId = mix->id;
    stream_config.sampleRate = Int{48000};
    stream_config.channelMask =
        AudioChannelLayout::make<AudioChannelLayout::layoutMask>(AudioChannelLayout::LAYOUT_STEREO);
    stream_config.format = AudioFormatDescription{AudioFormatType::PCM, PcmType::INT_16_BIT, ""};
    stream_config.flags = mix->flags;
    stream_config.ext = mix->ext;
    device_config.portId = device->id;
    device_config.ext = device->ext;
    int source = configure(module, stream_config), sink = configure(module, device_config);

    /* 3. the patch connects them: here the HAL switches the hardware */
    AudioPatch patch, applied;
    patch.sourcePortConfigIds = {source};
    patch.sinkPortConfigIds = {sink};
    check(module->setAudioPatch(patch, &applied), "setAudioPatch");

    /* 4. open the stream: the reply contains the descriptors of the queues */
    IModule::OpenOutputStreamArguments args;
    IModule::OpenOutputStreamReturn opened;
    args.portConfigId = source;
    args.bufferSizeFrames = applied.minimumStreamBufferSizeFrames;
    check(module->openOutputStream(args, &opened), "openOutputStream");
    /* [/snippet] */

    Stream s;
    if (opened.desc.audio.getTag() != StreamDescriptor::AudioBuffer::fmq ||
        !s.command.map(opened.desc.command) || !s.reply.map(opened.desc.reply) ||
        !s.data.map(opened.desc.audio.get<StreamDescriptor::AudioBuffer::fmq>())) {
        fprintf(stderr, "halplay: cannot map the queues\n");
        return 1;
    }
    int frame = opened.desc.frameSizeBytes, burst = s.data.capacity() / frame / 2;
    printf("\"%s\" to \"%s\": %d bytes per frame, queue of %zu bytes, bursts of %d frames\n",
           mix->name.c_str(), device->name.c_str(), frame, s.data.capacity(), burst);

    /* [snippet:play] */
    /* 5. the state machine: STANDBY, IDLE, ACTIVE, DRAINING, IDLE, STANDBY */
    std::vector<int16_t> pcm(burst * 2);
    double phase = 0;
    int bursts = ms * 48 / burst;
    s.send(Command::make<Command::getStatus>(Void{}));
    bool started = s.send(Command::make<Command::start>(Void{})).status == 0;
    if (!started)
        fprintf(stderr, "halplay: the stream does not start; is another program playing?\n");
    for (int i = 0; started && i < bursts; i++) {
        for (int k = 0; k < burst; k++, phase += 2 * M_PI * 440 / 48000)
            pcm[2 * k] = pcm[2 * k + 1] = static_cast<int16_t>(2000 * sin(phase));
        s.data.write(reinterpret_cast<int8_t *>(pcm.data()), burst * frame);
        s.send(Command::make<Command::burst>(burst * frame), i == 0 || i == bursts - 1);
    }
    s.send(Command::make<Command::drain>(StreamDescriptor::DrainMode::DRAIN_ALL));
    for (int i = 0; started && i < 400; i++) { /* 2 s at most: after an error, no IDLE */
        if (s.send(Command::make<Command::getStatus>(Void{}), false).state ==
            StreamDescriptor::State::IDLE)
            break;
        usleep(5000);
    }
    s.send(Command::make<Command::getStatus>(Void{}));
    s.send(Command::make<Command::standby>(Void{}));
    /* [/snippet] */

    std::shared_ptr<IStreamCommon> common;
    check(opened.stream->getStreamCommon(&common), "getStreamCommon");
    check(common->close(), "close");
    check(module->resetAudioPatch(applied.id), "resetAudioPatch");
    check(module->resetAudioPortConfig(source), "resetAudioPortConfig");
    return started ? 0 : 1;
}
