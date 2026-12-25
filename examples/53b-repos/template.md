# The Git Repositories of AOSP {#app-repos}

This appendix lists the repositories of `android.googlesource.com` in December 2026. The server has @server@ public repositories. The manifest of the branch `android-latest-release` (Android 17 QPR2) uses @projects@ of them. The first section lists these @projects@ projects by directory of the source tree. The second section lists the other @rest@ repositories by position on the server. [Chapter 53](#ch-roms) explains which ones are alive, and [chapter 5](#ch-source) explains the manifest.

The script `examples/53b-repos/repos.py` wrote both lists. These commands write them again from the server:

```sh
./repos.py fetch server server.txt
./repos.py fetch platform/manifest:android-latest-release manifest.xml
./repos.py appendix manifest.xml server.txt template.md groups.txt > 92-aosp-repositories.md
```

## The projects of the manifest {#sec-repos-manifest}

A name is the path in the source tree, without its first directory. The repository on the server is `platform/PATH`, or `PATH` for `device/`, `kernel/`, and `trusty/`. When the rule does not apply, the name on the server follows in parentheses. For example, the project `build/make` is the repository `platform/build`:

```sh
git clone -b android-latest-release https://android.googlesource.com/platform/build
```

@tree-groups@

## The other repositories of the server {#sec-repos-server}

These repositories are not in the platform manifest. Other manifests use some of them: the kernel, Android Studio, AndroidX, the NDK, the emulator, and Trusty. Most of the others are history: old devices, old versions of prebuilt files, and external projects that the platform no longer needs. A name in this list says nothing about its state. Look at the date of the last commit of the branch that you need.

@server-groups@
