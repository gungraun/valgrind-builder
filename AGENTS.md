<!-- spell-checker: ignore Brunner lbmacos cachegrind destdir gungraun lbzip libc libexec memcheck realpath shellcheck sourceware -->

# AGENTS.md

## Project Overview

`valgrind-builder` builds minimal, prebuilt Valgrind tarballs for GitHub Actions
CI and [`gungraun/setup-gungraun`](https://github.com/gungraun/setup-gungraun).
It targets Ubuntu and FreeBSD (`x86_64`) and macOS (`aarch64` and `x86_64`) only
(Valgrind is \*nix-only). Ubuntu and FreeBSD retain up to the **5 most recent
major/minor Valgrind series** (multiple patch releases in the same series count
as one series). macOS builds a single pinned commit of the
[LouisBrunner/valgrind-macos](https://github.com/LouisBrunner/valgrind-macos)
fork per release, because upstream Valgrind supports neither recent macOS nor
arm64; the 5-series cap doesn't apply to macOS.

### Repository Layout

- `build_valgrind.sh` — POSIX `/bin/sh` script that downloads Valgrind, verifies
  its SHA-512 checksum, runs `./autogen.sh` and `./configure`, and compiles
  Valgrind. Does **not** install or archive.
- `build_valgrind_macos.sh` — POSIX `/bin/sh` script for macOS (args
  `<label-version> <fork-sha>`). Builds pinned GNU m4, autoconf and automake
  (SHA-256 verified) into `build/tools`, shallow-fetches the pinned fork commit
  into `build/valgrind-<label-version>`, runs `./autogen.sh`, `./configure` and
  compiles. Does **not** install or archive. No Homebrew.
- `ci/ci.sh` — POSIX `/bin/sh` CI-only helper with the steps shared by every
  build job: `prepare | build | package | smoke-test | asset-exists | upload`.
  Detects the platform with `uname` and owns the prerequisites, the archive
  name, `--prefix`-dependent paths and packaging. Inputs come from the
  environment (`VALGRIND_VERSION`, `FORK_SHA` on macOS, optional `OS_LABEL`,
  `RELEASE`). Archives land in `dist/`.
- `.github/workflows/build.yml` — Reusable (`workflow_call`) workflow holding
  the only copy of the `ubuntu`, `freebsd` and `macos` matrices. Input
  `release`: empty packages and smoke-tests the archive; a tag skips archives
  already on the draft release and uploads the rest without smoke-testing.
- `.github/workflows/build_and_test.yml` — CI verification on push (`main`,
  `develop`) and PRs to `main`; calls `build.yml` without `release`.
- `.github/workflows/release.yml` — Tag-triggered release pipeline that creates
  a draft GitHub Release from `CHANGELOG.md`, then calls `build.yml` with the
  tag.
- `README.md` — Consumer install instructions and OS/version Build table.
- `CHANGELOG.md` — Keep a Changelog history; passed verbatim to `gh release
create`.

## Setup, Build, and Verification Commands

### Local Build (Linux)

Always pass both arguments explicitly (`build_valgrind.sh`'s default version can lag
behind the latest matrix version):

```sh
./build_valgrind.sh <version> linux
```

To verify staged installation without modifying host `/usr`:

```sh
mkdir -p build/root
make -C "build/valgrind-<version>" -j"$(nproc)" install BUILD_DOCS=none DESTDIR="$(realpath build/root)"
```

Build gotchas:

- **Clean stale `build/` before rebuilding**: `build_valgrind.sh` downloads into
  `build/` using plain `wget`, which saves `sha512.sum.1` instead of overwriting
  an existing `sha512.sum`. Remove `build/` (or `build/sha512.sum` and the
  target version's files) before building a new version locally.
- **Smoke-test only from the real `--prefix`**: Valgrind embeds `--prefix` at
  compile time and looks up helpers under `/usr/libexec/valgrind` (Linux) or
  `/usr/local/libexec/valgrind` (FreeBSD), so binaries inside a staged `DESTDIR`
  cannot execute directly. `ci/ci.sh smoke-test` extracts the archive to `/` and
  runs `--version`, `memcheck` and `cachegrind` (`memcheck` requires `libc6-dbg`
  on Debian/Ubuntu); run it only in CI or an isolated container.

### macOS Build

`build_valgrind_macos.sh` only runs on macOS; the `macos` CI jobs on `macos-26`
and `macos-26-intel` are the only way to verify it. They package the build and
smoke-test the extracted archive under `/usr/local`.

### Linting and Validation

Run these after editing scripts, workflows or Markdown:

```sh
sh -n build_valgrind.sh build_valgrind_macos.sh ci/ci.sh
shellcheck build_valgrind.sh build_valgrind_macos.sh ci/ci.sh
actionlint
markdownlint *.md
```

`actionlint` doesn't know the `ubuntu-26.04` runner label yet; ignore that
`runner-label` error.

## Common Maintenance Workflows

The build matrices live only in `.github/workflows/build.yml`; the `README.md`
Build table mirrors them. Keep both synchronized.

### Bumping or Dropping a Valgrind Version

1. Update `matrix.valgrind` in the `ubuntu` and `freebsd` jobs of
   `.github/workflows/build.yml`.
2. Enforce the **5 major/minor series** cap: when adding a new major/minor
   series, drop the oldest series and prune any matching FreeBSD `exclude`
   entries (e.g. versions incompatible with FreeBSD 15.0).
3. Update the default `VALGRIND_VERSION` in `build_valgrind.sh` to match the
   latest version.
4. Update the `README.md` Build table (and the Installation snippet example when
   cutting a release) and record the change in `CHANGELOG.md`.

### Bumping the macOS Fork Pin

1. Pick a new commit on the fork's `main` branch that passes the fork's CI and
   look up the version it reports (`v_major_ver`, `v_minor_ver`, `v_micro_ver`,
   `v_suffix_ver` in `configure.ac`).
2. Update the fork SHA and the label version (the newest upstream version in the
   Linux matrix) in **both places**: the defaults in `build_valgrind_macos.sh`
   and the `macos` matrix in `.github/workflows/build.yml`.
3. Update the `README.md` Build table and macOS table (label, full fork SHA,
   reported `valgrind --version`) and record the full SHA in `CHANGELOG.md`.

### Adding or Removing an OS Version

1. Update `matrix.os` (`ubuntu` or `macos`, kept sorted oldest to newest) or
   `matrix.freebsd` (`freebsd`) in `.github/workflows/build.yml`.
2. Add `exclude` entries for any Valgrind versions that fail to build or pass
   smoke tests out of the box on that OS.
3. Update the `README.md` Build table and `CHANGELOG.md`.

### Cutting a Release

1. Move release notes from `## [Unreleased]` to
   `## [<valgrind-ver>-<rev>] - YYYY-MM-DD` in `CHANGELOG.md` and update the
   `README.md` Installation example tag/version.
2. Push an annotated or lightweight tag on `main` matching
   `v[0-9]+.[0-9]+.[0-9]+-[0-9]+` (e.g. `v3.28.0-1`, where `-<rev>` is the
   `valgrind-builder` rebuild counter for that Valgrind version).
3. `.github/workflows/release.yml` creates a **draft** release using
   `CHANGELOG.md` as its body, then `build.yml` builds all matrix targets and
   uploads `<archive>` + `<archive>.sha256`. Release builds aren't smoke-tested
   again; the CI run on `main` already tested the same matrix.
4. **Idempotent retries**: each matrix job runs `ci/ci.sh asset-exists` and
   skips building/uploading if its exact archive already exists on the draft
   release, so re-running failed jobs only rebuilds missing assets.
5. Publish the draft release manually on GitHub after verifying all assets.

## Build and Packaging Invariants

These interfaces are consumed downstream by `gungraun/setup-gungraun` — treat
them as a stable contract:

- **Archive naming** (computed in `ci/ci.sh`):
    - Linux: `valgrind-<ver>-x86_64-<ID>-<VERSION_ID>.tar.gz` (derived at
      runtime from `/etc/os-release`, decoupling the artifact suffix from the
      GitHub runner label) plus `.sha256`.
    - FreeBSD: `valgrind-<ver>-x86_64-freebsd-<freebsd-ver>.tar.gz` plus
      `.sha256`.
    - macOS: `valgrind-<ver>_<sha8>-<arch>-macos-<major>.tar.gz` plus `.sha256`,
      where `<ver>` is the label version, `<sha8>` the first 8 characters of the
      fork commit, `<arch>` is `aarch64` (`uname -m` = `arm64`) or `x86_64`, and
      `<major>` comes from `sw_vers -productVersion`. Use `_`, never `+` (GitHub
      rewrites `+` in asset names).
- **Tarball layout and `--prefix`**:
    - Linux configures `--enable-tls --prefix=/usr`; FreeBSD configures
      `--enable-tls --prefix=/usr/local --enable-only64bit`; macOS configures
      `--enable-tls --prefix=/usr/local` (SIP keeps the rest of `/usr`
      read-only).
    - Archives pack only the prefix (`usr/` or `usr/local/`) relative to
      `DESTDIR`, with root-owned entries, so consumers extract directly to `/`
      (`sudo tar xzf <archive> -C /`). Never pack `usr/` on macOS: SIP rejects
      restoring its metadata and the extraction fails.
    - If `--prefix` ever changes, update `build_valgrind.sh` or
      `build_valgrind_macos.sh`, the matching `prefix` in `ci/ci.sh` (doc-strip
      and smoke-test paths), and the `README.md` Build table together.
- **Minimal footprint**: compile and install with `BUILD_DOCS=none` and delete
  `<prefix>/share/{man,doc}` before archiving.

## Code Style and Conventions

- **Shell scripts**: POSIX `/bin/sh` (`#!/bin/sh -eux` or `-ex`), 2-space
  indent, LF, UTF-8, trailing newline, 80-char target width (`.editorconfig`),
  ShellCheck-clean. Use targeted `# shellcheck disable=SC2086` / `SC1091`
  directives when word splitting or dynamic sourcing is intentional.
- **Markdown**: 4-space nested list indentation (enforced by `.editorconfig` and
  `MD007` in `.markdownlint.json`). Only `h1`, `div`, `a`, `br`, `img` are
  permitted as raw HTML (`MD033`); wrap placeholder tokens like `<version>` in
  backticks.
- **Spell-checker headers**: maintain `# spell-checker: ignore ...` (shell/YAML)
  and `<!-- spell-checker: ignore ... -->` (Markdown) lines for technical terms.
- **Commits & dependencies**: use Conventional Commits (`feat:`, `fix(ci):`,
  `chore:`, `docs:`, `release:`) with a capitalized imperative subject and no
  trailing period. GitHub Actions updates are automated via Renovate
  (`renovate.json`).
