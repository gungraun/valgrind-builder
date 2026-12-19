<!-- spell-checker: ignore Brunner gungraun shellcheck -->

# valgrind-builder Knowledge Base

## Overview

Builds minimal, prebuilt Valgrind tarballs for GitHub Actions CI, consumed by
[`gungraun/setup-gungraun`](https://github.com/gungraun/setup-gungraun).
Ubuntu and FreeBSD build upstream Valgrind and keep the 5 most recent
major/minor series (patch releases of one series count as one). macOS builds
one pinned commit of the
[LouisBrunner/valgrind-macos](https://github.com/LouisBrunner/valgrind-macos)
fork per release, because upstream supports neither recent macOS nor arm64; the
5-series cap does not apply there.

## Where To Look

- The build matrices exist only in `.github/workflows/build.yml`.
- `ci/ci.sh` owns everything the build jobs share: prerequisites, archive
  names, `--prefix`-dependent paths, packaging, smoke test, upload.
- `build_valgrind.sh` (Linux, FreeBSD) and `build_valgrind_macos.sh` (macOS)
  only download and compile. They never install or archive.

## Contract With setup-gungraun

- Archive names and tarball layout are consumed downstream. Changing either is
  a breaking change; the names are computed in `ci/ci.sh`.
- Consumers extract with `tar -C /`, so the tarball holds only the install
  prefix, root-owned. On macOS never pack `usr/`: SIP rejects restoring its
  metadata.
- Never use `+` in an asset name; GitHub rewrites it.

## Change Together

These facts are duplicated on purpose; editing one without the others breaks
the build or misleads consumers.

- Valgrind or OS matrices in `build.yml`, the `README.md` Build table and
  `CHANGELOG.md`. A new major/minor series drops the oldest one, with its
  FreeBSD `exclude` entries.
- The default `VALGRIND_VERSION` in `build_valgrind.sh` and the latest version
  in the matrices.
- The macOS fork SHA and label version, in the defaults of
  `build_valgrind_macos.sh` and the `macos` matrix, plus the `README.md` macOS
  table and the full SHA in `CHANGELOG.md`.
- `--prefix` in a build script, `prefix` in `ci/ci.sh`, and the `README.md`
  Build table.
- The step lists of the `ubuntu` and `macos` jobs in `build.yml`.

## Conventions

- Shell is POSIX `/bin/sh`, not bash, and ShellCheck-clean. Silence a check only
  with a targeted `# shellcheck disable=` where the flagged pattern is intended.
- Markdown nests lists with 4 spaces; raw HTML is limited to what `MD033`
  allows in `.markdownlint.json`.
- Keep the `spell-checker: ignore` headers current in new or edited files.
- Conventional Commits with a capitalized imperative subject and no trailing
  period.

## Anti-Patterns

- Do not run `ci/ci.sh smoke-test` on a developer machine: it `sudo`-extracts
  the archive into `/`. Valgrind finds its helpers under the compiled-in prefix,
  so a staged install root cannot run it either; test in CI or a container.
- Do not use Homebrew in the macOS build; it builds its own pinned GNU tools,
  each with a SHA-256 that a version bump must update.

## Commands

No task runner exists. After editing scripts or Markdown:

```sh
sh -n build_valgrind.sh build_valgrind_macos.sh ci/ci.sh
shellcheck build_valgrind.sh build_valgrind_macos.sh ci/ci.sh
markdownlint *.md
```

## Notes

- Remove `build/` before a local rebuild: plain `wget` saves `sha512.sum.1`
  instead of overwriting `sha512.sum`, and the checksum check then fails.
- `build_valgrind_macos.sh` only runs on macOS, so the `macos` CI jobs are the
  only verification.
- The `freebsd` job compiles inside a VM, but the asset check and upload run on
  the Linux host. That is why `OS_LABEL` is passed in, and why `build/` is
  deleted before the sync back.
- Releases: a tag matching the pattern in `release.yml` creates a draft release
  from `CHANGELOG.md`, and `build.yml` uploads the archives. Publish the draft
  by hand. A rerun skips archives already on the draft.
