<!-- spell-checker: ignore libc memcheck gungraun lbmacos Brunner -->

# valgrind-builder

Continuous builds of Valgrind for the GitHub CI and
[gungraun/setup-gungraun][setup-gungraun].

## Goals

The goal of this project is to provide builds for the most recent Valgrind
versions up to the latest 5 major/minor versions. The builds are meant for the
GitHub CI and kept minimal, simple and fast to install.

Valgrind is a \*nix only tool, so there won't be any builds for Windows.

Upstream Valgrind doesn't support recent macOS versions or Apple silicon
(arm64). The macOS builds are therefore built from a pinned commit of the
[LouisBrunner/valgrind-macos][valgrind-macos] fork (see [macOS](#macos)).

## Installation

Installation: Download the tarball of a valgrind-builder release and extract it
in the root directory. Do not install somewhere else. Valgrind doesn't like it
to be installed in other places than the `--prefix` directory.

For example to install the valgrind-builder release (here `v3.28.1-2`) for
Valgrind `3.28.1` on a `ubuntu-26.04` runner in a github workflow

```yaml
- name: Download and install Valgrind
  run: |
      wget https://github.com/gungraun/valgrind-builder/releases/download/v3.28.1-1/valgrind-3.28.1-x86_64-ubuntu-26.04.tar.gz
      sudo tar xzf valgrind-3.28.1-x86_64-ubuntu-26.04.tar.gz -C /
      sudo apt-get update && sudo apt-get install --assume-yes --no-install-recommends libc6-dbg
```

On linux runners you also need to install the debug symbols for `libc` (in
debian based distributions the `libc6-dbg` package) or else Valgrind's
`memcheck` won't work.

## Build and tarball

A Valgrind version is selected for an OS if Valgrind can be build and run
without errors out of the box. Usually, it's best to use the latest Valgrind
version.

Other build details:

- No documentation included in the tarball to minimize the installation
- Valgrind is built with link time optimizations if possible to speed up
  Valgrind execution by up to 10%

Build table:

| OS      | OS version | available Valgrind versions                                                  | install prefix | features         |
| ------- | ---------- | ---------------------------------------------------------------------------- | -------------- | ---------------- |
| Ubuntu  | 22.04      | 3.24.0<br>3.25.0<br>3.25.1<br>3.26.0<br>3.27.0<br>3.27.1<br>3.28.0<br>3.28.1 | /usr           | lto, tls         |
| Ubuntu  | 24.04      | 3.24.0<br>3.25.0<br>3.25.1<br>3.26.0<br>3.27.0<br>3.27.1<br>3.28.0<br>3.28.1 | /usr           | lto, tls         |
| Ubuntu  | 26.04      | 3.24.0<br>3.25.0<br>3.25.1<br>3.26.0<br>3.27.0<br>3.27.1<br>3.28.0<br>3.28.1 | /usr           | lto, tls         |
| FreeBSD | 14.0       | 3.24.0<br>3.25.0<br>3.25.1<br>3.26.0<br>3.27.0<br>3.27.1<br>3.28.0<br>3.28.1 | /usr/local     | tls, 64-bit only |
| FreeBSD | 14.1       | 3.24.0<br>3.25.0<br>3.25.1<br>3.26.0<br>3.27.0<br>3.27.1<br>3.28.0<br>3.28.1 | /usr/local     | tls, 64-bit only |
| FreeBSD | 14.2       | 3.24.0<br>3.25.0<br>3.25.1<br>3.26.0<br>3.27.0<br>3.27.1<br>3.28.0<br>3.28.1 | /usr/local     | tls, 64-bit only |
| FreeBSD | 14.3       | 3.24.0<br>3.25.0<br>3.25.1<br>3.26.0<br>3.27.0<br>3.27.1<br>3.28.0<br>3.28.1 | /usr/local     | tls, 64-bit only |
| FreeBSD | 15.0       | 3.26.0<br>3.27.0<br>3.27.1<br>3.28.0<br>3.28.1                               | /usr/local     | tls, 64-bit only |
| macOS   | 26         | 3.28.1 (fork commit `3d5d572e`)                                              | /usr/local     | tls, aarch64     |
| macOS   | 26         | 3.28.1 (fork commit `3d5d572e`)                                              | /usr/local     | tls, x86_64      |

Tarballs are named `valgrind-<version>-<arch>-<os>-<os-version>.tar.gz` with
`<arch>` being `x86_64` or `aarch64`.

### macOS

The macOS tarballs are built on the `macos-26` (arm64) and `macos-26-intel`
(x86_64) GitHub runners from a single pinned commit of the fork's `main` branch
per release. The fork follows the upstream `master` branch and has no releases,
so the tarball is labeled with the latest upstream Valgrind version built in
this project plus the first 8 characters of the fork commit:
`valgrind-<version>_<sha8>-<arch>-macos-<major>.tar.gz`, for example
`valgrind-3.28.1_3d5d572e-aarch64-macos-26.tar.gz`.

| label            | fork commit                                | `valgrind --version`          |
| ---------------- | ------------------------------------------ | ----------------------------- |
| 3.28.1\_3d5d572e | `3d5d572ebb82cdf3de5e77241fa0c0da2a9ddc00` | `valgrind-3.29.0.GIT-lbmacos` |

Note that `valgrind --version` reports the version of the fork's source tree,
which is ahead of the label because the fork merges upstream `master`.

To install for example on a `macos-26` runner:

```yaml
- name: Download and install Valgrind
  run: |
      wget https://github.com/gungraun/valgrind-builder/releases/download/v3.28.1-2/valgrind-3.28.1_3d5d572e-aarch64-macos-26.tar.gz
      sudo tar xzf valgrind-3.28.1_3d5d572e-aarch64-macos-26.tar.gz -C /
```

[setup-gungraun]: https://github.com/gungraun/setup-gungraun
[valgrind-macos]: https://github.com/LouisBrunner/valgrind-macos
