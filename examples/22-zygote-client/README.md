# 22-zygote-client - speak to the zygote

`zygotectl.py` and `zygotectl.sh` send requests to `/dev/socket/zygote`: the number of the
process, the list of ABIs, or a new process. The two programs have the same options and the
same output. They need a userdebug build, because the zygote answers to the user `system` only.

```
export ADB="../cuttlefish/cvd.sh adb"     # or: adb
./zygotectl.sh pid
./zygotectl.sh -x fork android.app.ActivityThread      # print the message, do not send it
./zygotectl.sh fork android.app.ActivityThread
```

The new process runs `ActivityThread.main()`, like every application, and registers with the
activity manager. The activity manager did not ask for this process, so it kills it at once:
`No pending application record for pid N ... dropping process`.

**Use a device that nobody else uses.** The zygote is made for one client, system_server:

- after a fork, it watches the newest connection only. A client that forks and leaves blocks
  the next request of system_server, and no application can start any more. The two programs
  end a fork with a second request that brings the zygote back to its normal loop;
- a message with a wrong count of lines stops the zygote, and the whole framework restarts.

`make check` compares the messages of the two programs. To send them too, use a second device:
`CVD_NUM=2 ZYGOTE_TEST=1 make check`.
