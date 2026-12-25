# Dockerfile - every tool that the examples need, and the host side of Cuttlefish.
#
#   docker build -t android-lab - < Dockerfile     (cuttlefish/cvd.sh does it when needed)
FROM debian:13
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update -qq && apt-get install -y -qq --no-install-recommends ca-certificates curl >/dev/null \
 && curl -fsSL https://us-apt.pkg.dev/doc/repo-signing-key.gpg -o /etc/apt/keyrings/cf.asc \
 && echo "deb [signed-by=/etc/apt/keyrings/cf.asc] https://us-apt.pkg.dev/projects/android-cuttlefish-artifacts android-cuttlefish main" \
        > /etc/apt/sources.list.d/cf.list \
 && apt-get update -qq && apt-get install -y -qq --no-install-recommends \
        cuttlefish-base kmod iproute2 iptables procps unzip zip xxd bc make git gcc g++ libc6-dev \
        openjdk-21-jdk-headless apksigner adb fastboot checkpolicy erofs-utils f2fs-tools \
        android-sdk-libsparse-utils mkbootimg device-tree-compiler gawk m4 python3 >/dev/null
