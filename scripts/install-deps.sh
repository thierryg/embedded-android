#!/bin/sh
# install-deps.sh - install everything needed to build the examples and the book.
#
# Supported: Debian, Ubuntu, Linux Mint, Fedora, Red Hat Enterprise Linux
# (and its rebuilds: Rocky, AlmaLinux, CentOS Stream) and Gentoo.
#
# Usage: install-deps.sh [--dry-run] [--examples] [--book]
#   --examples   only the container engine, adb, fastboot, and the small tools of the examples
#   --book       only the tools needed to build the PDF
#   (default: both)
set -eu

DRY=0 WANT_EX=0 WANT_BOOK=0
for arg in "$@"; do
    case $arg in
        --dry-run)  DRY=1 ;;
        --examples) WANT_EX=1 ;;
        --book)     WANT_BOOK=1 ;;
        -h|--help)  sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "unknown option: $arg (try --help)" >&2; exit 2 ;;
    esac
done
[ $WANT_EX$WANT_BOOK = 00 ] && WANT_EX=1 WANT_BOOK=1

# --- privileges -------------------------------------------------------------
SUDO=
if [ "$(id -u)" -ne 0 ]; then
    if command -v sudo >/dev/null 2>&1; then SUDO=sudo
    elif command -v doas >/dev/null 2>&1; then SUDO=doas
    elif [ $DRY -eq 0 ]; then echo "run as root, or install sudo" >&2; exit 1
    fi
fi
run() {
    echo "+ $*"
    [ $DRY -eq 1 ] || "$@"
}
as_root() { run $SUDO "$@"; }

# --- distribution detection -------------------------------------------------
OS_RELEASE=${OS_RELEASE:-/etc/os-release}
[ -r "$OS_RELEASE" ] || { echo "cannot read $OS_RELEASE" >&2; exit 1; }
# shellcheck disable=SC1090
. "$OS_RELEASE"
ID=${ID:-unknown} ID_LIKE=${ID_LIKE:-}
case " $ID $ID_LIKE " in
    *" debian "*|*" ubuntu "*|*" linuxmint "*) FAMILY=apt ;;
    *" gentoo "*)                              FAMILY=portage ;;
    *" fedora "*|*" rhel "*|*" centos "*)      FAMILY=dnf ;;
    *) echo "unsupported distribution: $ID" >&2; exit 1 ;;
esac
echo "Detected: ${PRETTY_NAME:-$ID} (package family: $FAMILY)"

# --- Debian, Ubuntu, Mint ---------------------------------------------------
install_apt() {
    ex="build-essential git curl ca-certificates openssl file bc gawk python3 xxd unzip zip
        docker.io adb fastboot openjdk-21-jdk-headless apksigner usbutils
        android-sdk-libsparse-utils mkbootimg erofs-utils f2fs-tools e2fsprogs
        device-tree-compiler checkpolicy m4 scrcpy repo"
    book="pandoc graphviz gnuplot-nox texlive-latex-base texlive-latex-recommended
        texlive-latex-extra texlive-luatex texlive-fonts-recommended
        texlive-fonts-extra lmodern tex-gyre fonts-texgyre fonts-dejavu poppler-utils make"
    pkgs=
    [ $WANT_EX   -eq 1 ] && pkgs="$pkgs $ex"
    [ $WANT_BOOK -eq 1 ] && pkgs="$pkgs $book"
    as_root apt-get update
    found="" missing=""
    for p in $pkgs; do
        if [ $DRY -eq 1 ] || [ -n "$(apt-cache madison "$p" 2>/dev/null)" ]
        then found="$found $p"; else missing="$missing $p"; fi
    done
    # shellcheck disable=SC2086
    as_root env DEBIAN_FRONTEND=noninteractive \
        apt-get install -y --no-install-recommends $found
    [ -z "$missing" ] || echo "Not available on this release (skipped):$missing"
}

# --- Fedora, RHEL and rebuilds ----------------------------------------------
install_dnf() {
    ex="gcc gcc-c++ make git curl ca-certificates openssl file bc gawk diffutils python3
        vim-common xxd unzip zip moby-engine docker-cli android-tools java-21-openjdk-devel usbutils
        erofs-utils f2fs-tools e2fsprogs dtc checkpolicy m4 glibc-static"
    book="pandoc graphviz gnuplot texlive-scheme-basic texlive-luatex texlive-luaotfload
        texlive-collection-latexrecommended texlive-collection-fontsrecommended
        texlive-tex-gyre texlive-tcolorbox texlive-framed texlive-float texlive-selnolig texlive-fvextra texlive-titlesec
        texlive-enumitem texlive-needspace texlive-natbib
        texlive-makeindex texlive-bibtex texlive-newunicodechar texlive-xurl
        texlive-lm dejavu-sans-fonts dejavu-sans-mono-fonts poppler-utils make"
    pkgs=
    [ $WANT_EX   -eq 1 ] && pkgs="$pkgs $ex"
    [ $WANT_BOOK -eq 1 ] && pkgs="$pkgs $book"
    # RHEL keeps many -devel packages in CodeReady Builder and pandoc in EPEL.
    if [ "$ID" != fedora ]; then
        major=${VERSION_ID%%.*}
        as_root dnf install -y dnf-plugins-core
        if [ "$ID" = rhel ] && command -v subscription-manager >/dev/null 2>&1; then
            as_root subscription-manager repos --enable \
                "codeready-builder-for-rhel-$major-$(uname -m)-rpms" || true
        else
            as_root dnf config-manager --set-enabled crb ||
                as_root dnf config-manager --set-enabled powertools || true
        fi
        as_root dnf install -y \
            "https://dl.fedoraproject.org/pub/epel/epel-release-latest-$major.noarch.rpm" || true
    fi
    # dnf5 and dnf4 spell "ignore what does not exist" differently.
    if dnf --version 2>/dev/null | grep -q '^dnf5'; then skip=--skip-unavailable
    else skip=--setopt=strict=0; fi
    # shellcheck disable=SC2086
    as_root dnf install -y "$skip" $pkgs
}

# --- Gentoo -----------------------------------------------------------------
install_portage() {
    ex="sys-devel/bc dev-vcs/git net-misc/curl dev-libs/openssl sys-apps/file sys-apps/gawk
        dev-lang/python dev-util/xxd app-arch/unzip app-arch/zip app-containers/docker
        app-containers/docker-cli dev-util/android-tools dev-java/openjdk-bin sys-apps/usbutils
        sys-fs/erofs-utils sys-fs/f2fs-tools sys-fs/e2fsprogs sys-apps/dtc sys-apps/checkpolicy sys-devel/m4"
    book="app-text/pandoc-bin media-gfx/graphviz sci-visualization/gnuplot
        dev-texlive/texlive-luatex
        dev-texlive/texlive-latexrecommended dev-texlive/texlive-latexextra
        dev-texlive/texlive-fontsrecommended dev-texlive/texlive-fontsextra
        media-fonts/dejavu app-text/poppler"
    pkgs=
    [ $WANT_EX   -eq 1 ] && pkgs="$pkgs $ex"
    [ $WANT_BOOK -eq 1 ] && pkgs="$pkgs $book"
    # shellcheck disable=SC2086
    as_root emerge --noreplace --keep-going --autounmask=y \
        --autounmask-continue=y $pkgs
}

install_$FAMILY
if [ $WANT_EX -eq 1 ]; then
    [ -w /dev/kvm ] || echo "Note: the virtual device needs /dev/kvm: add your user to the group kvm."
    docker info >/dev/null 2>&1 ||
        echo "Note: start the service docker, and add your user to the group docker (or use rootless docker)."
    echo "The compilers of Android are not packages: examples/toolchain.sh downloads them the first time."
    echo "The tools that a distribution lacks are in the container of examples/Dockerfile."
fi
echo "Done."
