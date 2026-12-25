# 24-process-states - the importance of a process, seen from the kernel

An application with one component of each kind (activity, service, receiver, provider), and
`adjwatch.sh`, which prints each change of three files: `oom_score_adj`, the cpuset, and
`cgroup.freeze`. `scenario.sh` starts and stops the components while it watches.

    make check                       # about 50 s; needs root for the cgroup files

The components accept two extras that are not in the test: `--ei block 40000` blocks the main
thread, to cause an ANR after 5 s (15 s on a virtual device):

    adb shell am start -n 'org.example.states/.Life$Screen' --ei block 40000
    adb shell input tap 300 600
    adb shell dumpsys activity exit-info org.example.states

The test needs the screen for itself during 50 seconds: another program that opens an activity
at the same moment changes which process is the "previous" one, and some checks then fail.
