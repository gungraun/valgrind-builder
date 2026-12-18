<!-- spell-checker: ignore Brunner lbmacos cachegrind destdir gungraun lbzip libc libexec memcheck realpath shellcheck sourceware -->

# AGENTS.md

## Project Overview

`valgrind-builder` builds minimal, prebuilt Valgrind tarballs for GitHub
Actions CI and [`gungraun/setup-gungraun`](https://github.com/gungraun/setup-gungraun).
It targets Ubuntu and FreeBSD (`x86_64`) and macOS (`aarch64` and `x86_64`)
only (Valgrind is \*nix-only). Ubuntu and FreeBSD retain up to the
**5 most recent major/minor Valgrind series** (multiple patch releases in the same
series count as one series). macOS builds a single pinned commit of the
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
- `prepare.sh` — Ubuntu/Debian prerequisite installer used by Linux CI jobs.
  FreeBSD prerequisites are installed inline via `pkg` in the workflows.
- `.github/workflows/build_and_test.yml` — CI verification on push (`main`,
  `develop`) and PRs to `main`. Builds every matrix entry, installs to the real
  prefix, and smoke-tests Valgrind
- `.github/workflows/release.yml` — Tag-triggered release pipeline that creates a
  draft GitHub Release from `CHANGELOG.md`, packages tarballs +
  `.sha256` files, and uploads them.
- `README.md` — Consumer install instructions and OS/version Build table.
- `CHANGELOG.md` — Keep a Changelog history; passed verbatim to `gh release create`.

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
  cannot execute directly. Run `valgrind --tool=cachegrind ls -la` and
  `valgrind --tool=memcheck ls -la` (requires `libc6-dbg` on Debian/Ubuntu) in
  CI or an isolated container.

### macOS Build

`build_valgrind_macos.sh` only runs on macOS; the `build_macos` CI jobs on
`macos-26` and `macos-26-intel` are the only way to verify it. They install to
`/usr/local` and smoke-test `memcheck` and `cachegrind`.

### Linting and Validation

Run these after editing scripts or Markdown:

```sh
sh -n build_valgrind.sh build_valgrind_macos.sh prepare.sh
shellcheck build_valgrind.sh build_valgrind_macos.sh prepare.sh
markdownlint *.md
```

## Common Maintenance Workflows

Workflow matrices are duplicated across `build_and_test.yml`, `release.yml`, and
`README.md`. Keep every location synchronized.

### Bumping or Dropping a Valgrind Version

1. Update `matrix.valgrind` in **all 4 matrix blocks**:
    - `.github/workflows/build_and_test.yml` (`build_ubuntu` and `build_freebsd`)
    - `.github/workflows/release.yml` (`build_linux` and `build_freebsd`)
2. Enforce the **5 major/minor series** cap: when adding a new major/minor series,
   drop the oldest series and prune any matching FreeBSD `exclude` entries (e.g.
   versions incompatible with FreeBSD 15.0) in both workflows.
3. Update the default `VALGRIND_VERSION` in `build_valgrind.sh` to match the latest
   version.
4. Update the `README.md` Build table (and the Installation snippet example when
   cutting a release) and record the change in `CHANGELOG.md`.

### Bumping the macOS Fork Pin

1. Pick a new commit on the fork's `main` branch that passes the fork's CI and
   look up the version it reports (`v_major_ver`, `v_minor_ver`,
   `v_micro_ver`, `v_suffix_ver` in `configure.ac`).
2. Update the fork SHA and the label version (the newest upstream version in
   the Linux matrix) in **all 3 places**: the defaults in
   `build_valgrind_macos.sh` and the `build_macos` matrix in
   `.github/workflows/build_and_test.yml` and `.github/workflows/release.yml`.
3. Update the `README.md` Build table and macOS table (label, full fork SHA,
   reported `valgrind --version`) and record the full SHA in `CHANGELOG.md`.

### Adding or Removing an OS Version

1. Update `matrix.os` (`build_ubuntu` / `build_linux`, kept sorted oldest to newest)
   or `matrix.freebsd` (`build_freebsd`) in both `.github/workflows/build_and_test.yml`
   and `.github/workflows/release.yml`.
2. Add `exclude` entries in both workflows for any Valgrind versions that fail to
   build or pass smoke tests out of the box on that OS.
3. Update the `README.md` Build table and `CHANGELOG.md`.

### Cutting a Release

1. Move release notes from `## [Unreleased]` to `## [<valgrind-ver>-<rev>] - YYYY-MM-DD`
   in `CHANGELOG.md` and update the `README.md` Installation example tag/version.
2. Push an annotated or lightweight tag on `main` matching
   `v[0-9]+.[0-9]+.[0-9]+-[0-9]+` (e.g. `v3.28.0-1`, where `-<rev>` is the
   `valgrind-builder` rebuild counter for that Valgrind version).
3. `.github/workflows/release.yml` creates a **draft** release using `CHANGELOG.md`
   as its body, builds all matrix targets, and uploads `<archive>` + `<archive>.sha256`.
4. **Idempotent retries**: each matrix job checks `gh release view` and skips
   building/uploading if its exact archive already exists on the draft release, so
   re-running failed jobs only rebuilds missing assets.
5. Publish the draft release manually on GitHub after verifying all assets.

## Build and Packaging Invariants

These interfaces are consumed downstream by `gungraun/setup-gungraun` — treat them
as a stable contract:

- **Archive naming**:
    - Linux: `valgrind-<ver>-x86_64-<ID>-<VERSION_ID>.tar.gz` (derived at runtime
      from `/etc/os-release`, decoupling the artifact suffix from the GitHub
      runner label) plus `.sha256`.
    - FreeBSD: `valgrind-<ver>-x86_64-freebsd-<freebsd-ver>.tar.gz` plus `.sha256`.
    - macOS: `valgrind-<ver>_<sha8>-<arch>-macos-<major>.tar.gz` plus `.sha256`,
      where `<ver>` is the label version, `<sha8>` the first 8 characters of the
      fork commit, `<arch>` is `aarch64` (`uname -m` = `arm64`) or `x86_64`,
      and `<major>` comes from `sw_vers -productVersion`. Use `_`, never `+`
      (GitHub rewrites `+` in asset names).
- **Tarball layout and `--prefix`**:
    - Linux configures `--enable-tls --prefix=/usr`; FreeBSD configures
      `--enable-tls --prefix=/usr/local --enable-only64bit`; macOS configures
      `--enable-tls --prefix=/usr/local` (SIP keeps the rest of `/usr`
      read-only).
    - Archives pack `usr/` relative to `DESTDIR` so consumers extract directly to
      `/` (`sudo tar xzf <archive> -C /`).
    - If `--prefix` ever changes, update `build_valgrind.sh`, the doc-strip path
      and `tar` root in `release.yml`, the smoke-test binary paths in
      `build_and_test.yml`, and the `README.md` Build table together.
- **Minimal footprint**: compile and install with `BUILD_DOCS=none` and delete
  `<prefix>/share/{man,doc}` before archiving.

## Code Style and Conventions

- **Shell scripts**: POSIX `/bin/sh` (`#!/bin/sh -eux` or `-ex`), 2-space indent,
  LF, UTF-8, trailing newline, 80-char target width (`.editorconfig`),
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
