<!--
Added for new features.
Changed for changes in existing functionality.
Deprecated for soon-to-be removed features.
Removed for now removed features.
Fixed for any bug fixes.
Security in case of vulnerabilities.
-->

# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](http://keepachangelog.com/en/1.0.0/).

## [Unreleased]

## [3.28.1-2] - 2026-12-19

### Added

- ([#10]) Add macOS builds for `macos-26` (`aarch64`) and `macos-26-intel`
  (`x86_64`) built from the [LouisBrunner/valgrind-macos][valgrind-macos] fork
  commit `3d5d572ebb82cdf3de5e77241fa0c0da2a9ddc00`, labeled `3.28.1_3d5d572e`
  (`valgrind --version` reports `3.29.0.GIT-lbmacos`)

### Changed

- ([#10]) Archives pack only the install prefix (`usr/` on Linux, `usr/local/`
  on FreeBSD and macOS) with entries owned by root, so `sudo tar xzf … -C /` no
  longer touches `/usr` (read-only under SIP on macOS) or hands the prefix
  directories to the build user

[#10]: https://github.com/gungraun/valgrind-builder/pull/10

## [3.28.1-1] - 2026-12-14

### Changed

- Bump valgrind version 3.28.0 -> 3.28.1

## [3.28.0-1] - 2026-11-24

### Added

- Add valgrind builds for `ubuntu-26.04`

### Changed

- Bump valgrind version 3.27.1 -> 3.28.0

### Removed

- Remove valgrind `3.23.0` builds (5 major/minor versions maximum)

## [3.27.1-1] - 2026-05-21

### Changed

- Bump valgrind version 3.27.0 -> 3.27.1

## [3.27.0-1] - 2026-04-21

The valgrind-builder version number beginning with this release follows the
version number of valgrind with a suffix indicating the valgrind-builder build.

### Changed

- Updated valgrind-builder build to include new valgrind release `3.27.0`
- There is now a maximum of 5 major/minor valgrind builds for each
  valgrind-builder release

## [0.1.1] - 2026-03-02

### Changed

- Rebuild due to updated glibc version in ubuntu runners

## [0.1.0] - 2026-02-15

### Added

- Initial release

[valgrind-macos]: https://github.com/LouisBrunner/valgrind-macos
