#!/usr/bin/env python3
"""zygotectl.py - speak the protocol of the zygote socket (ZygoteConnection.java) by hand.

  zygotectl.py pid                        ask for the process number of the zygote
  zygotectl.py abi                        ask for the list of ABIs that it serves
  zygotectl.py fork [-u UID] [-n NAME] [-s SEINFO] CLASS [ARGUMENT...]
                                          ask for a new process that runs CLASS.main()
  zygotectl.py -x COMMAND...              print the message in place of sending it

A request is text: the number of arguments, then one argument per line. The answers are
binary. The socket belongs to root:system, and the zygote accepts one peer only, the user
"system": the message goes through "su system nc -U", which needs a userdebug build.
Use it on a device that nobody else uses: a wrong message stops the zygote, and Android with it.
ADB gives the adb command (default: adb).
"""
import os
import shlex
import struct
import subprocess
import sys

SOCKET = "/dev/socket/zygote"


# [encode]
def encode(arguments):
    """Return the message for a list of arguments."""
    return "".join(f"{line}\n" for line in [len(arguments), *arguments]).encode()
# [/encode]


# [snippet:fork]
def fork_arguments(words):
    """Turn the options of the command line into arguments of ZygoteArguments.java."""
    options = {"-u": "99900", "-n": "org.example.fork", "-s": "default:targetSdkVersion=36"}
    while words and words[0] in options:
        options[words[0]] = words[1]
        words = words[2:]
    if not words:
        sys.exit(__doc__)
    return ["--runtime-args", f"--setuid={options['-u']}", f"--setgid={options['-u']}",
            "--runtime-flags=0", "--target-sdk-version=36", f"--nice-name={options['-n']}",
            f"--seinfo={options['-s']}", *words]
# [/snippet]


def send(message, leave_loop):
    """Send a message to the socket and return the bytes of the answer.

    After a fork, the zygote stays in a native loop that watches the newest connection only.
    If this client left now, the next request of system_server would wait for ever. A second
    request on the same connection, which is not a fork, brings the zygote back to its loop
    in Java. The pause is needed: the zygote reads one message at a time and drops the rest.
    """
    def escape(data):
        return "".join(f"\\{byte:03o}" for byte in data)

    leave = f"; sleep 0.5; printf '{escape(encode(['--get-pid']))}'" if leave_loop else ""
    command = (f"{{ printf '{escape(message)}'{leave}; }} | "
               f"su system timeout 3 nc -U {SOCKET} | xxd -p")
    adb = shlex.split(os.environ.get("ADB", "adb"))
    reply = subprocess.run([*adb, "shell", command], capture_output=True, text=True, check=True,
                           stdin=subprocess.DEVNULL).stdout
    return bytes.fromhex("".join(reply.split()))


def main(words):
    """Build the message of the command, send it, print the decoded answer."""
    dry = words[:1] == ["-x"]
    words = words[dry:]
    commands = {"pid": ["--get-pid"], "abi": ["--query-abi-list"]}
    if not words or words[0] not in (*commands, "fork"):
        sys.exit(__doc__)
    message = encode(commands.get(words[0]) or fork_arguments(words[1:]))
    if dry:
        print(message.decode(), end="")
        return
    reply = send(message, words[0] == "fork")
    if len(reply) < 4:
        sys.exit("no answer: is the peer allowed?")
    number = struct.unpack(">i", reply[:4])[0]
    if words[0] == "fork":
        print(f"pid {number} wrapper {reply[4]}")
    else:  # a string: its length, then its characters
        print(f"{words[0]} {reply[4:4 + number].decode()}")


if __name__ == "__main__":
    main(sys.argv[1:])
