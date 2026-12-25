#!/bin/bash
# t33f.sh - play a generated WAV file with tinyplay and read the ALSA stream status
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/33-aaudio-tone; . ../lib.sh
python3 -c "
import wave,math,struct
w=wave.open('$AA_WORK/build/t.wav','wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(48000)
w.writeframes(b''.join(struct.pack('<hh',*(2*[int(2000*math.sin(i*2*math.pi*440/48000))])) for i in range(48000)))"
push $AA_WORK/build/t.wav
sh_root "tinyplay $T/t.wav -D 0 -d 0 -p 1024 -n 4 & sleep 0.4; cat /proc/asound/card0/pcm0p/sub0/status /proc/asound/card0/pcm0p/sub0/hw_params; ls /proc/asound/card0 /proc/asound/card0/pcm0p; wait"
sh_user "rm $T/t.wav"
