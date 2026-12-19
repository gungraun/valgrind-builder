#!/bin/sh
# spell-checker: ignore cachegrind gmake lbzip libc memcheck ncpu ncpus COPYFILE
#
# Shared steps of the build jobs in .github/workflows/build.yml.
#
# Usage: ci/ci.sh <command>
#
# Commands:
#   prepare       Install the build prerequisites
#   build         Build valgrind with build_valgrind.sh (Linux, FreeBSD) or
#                 build_valgrind_macos.sh (macOS)
#   package       Install into a staging root and pack dist/<archive> and
#                 dist/<archive>.sha256
#   smoke-test    Extract dist/<archive> to / and run valgrind
#   asset-exists  Write exists=true|false to $GITHUB_OUTPUT, depending on
#                 whether <archive> is already an asset of the release
#   upload        Upload dist/<archive> and its .sha256 to the release
#
# Environment:
#   VALGRIND_VERSION  The valgrind version (required)
#   FORK_SHA          The full valgrind-macos fork commit (required on macOS)
#   OS_LABEL          Overrides the detected OS part of the archive name, for
#                     example freebsd-14.3 when running on the Linux host of
#                     the FreeBSD VM
#   RELEASE           The release tag (asset-exists, upload)

set -eux

usage() {
  echo "Usage: $0 prepare|build|package|smoke-test|asset-exists|upload" >&2
  exit 2
}

case "${1:-}" in
prepare | build | package | smoke-test | asset-exists | upload) ;;
*) usage ;;
esac

: "${VALGRIND_VERSION:?}"

cd "$(dirname "$0")/.."
dist="$(pwd)/dist"

case "$(uname -s)" in
Linux)
  platform=linux
  prefix=/usr
  make="make"
  ncpus="$(nproc)"
  ;;
FreeBSD)
  platform=freebsd
  prefix=/usr/local
  make="gmake"
  ncpus="$(sysctl -n hw.ncpu)"
  ;;
Darwin)
  platform=macos
  prefix=/usr/local
  make="make"
  ncpus="$(sysctl -n hw.ncpu)"
  : "${FORK_SHA:?}"
  ;;
*)
  echo "Unknown OS: $(uname -s)" >&2
  exit 1
  ;;
esac

case "$(uname -m)" in
x86_64 | amd64) arch=x86_64 ;;
arm64 | aarch64) arch=aarch64 ;;
*)
  echo "Unknown architecture: $(uname -m)" >&2
  exit 1
  ;;
esac

if [ -z "${OS_LABEL:-}" ]; then
  case "$platform" in
  linux)
    # shellcheck disable=SC1091
    OS_LABEL="$(. /etc/os-release && echo "${ID}-${VERSION_ID}")"
    ;;
  freebsd) OS_LABEL="freebsd-$(freebsd-version -u | cut -d- -f1)" ;;
  macos) OS_LABEL="macos-$(sw_vers -productVersion | cut -d. -f1)" ;;
  esac
fi

# The archive names are a contract with gungraun/setup-gungraun. macOS builds
# carry the first 8 characters of the fork commit after the label version.
label="${VALGRIND_VERSION}"
if [ -n "${FORK_SHA:-}" ]; then
  label="${label}_$(echo "$FORK_SHA" | cut -c1-8)"
fi
archive="valgrind-${label}-${arch}-${OS_LABEL}.tar.gz"

sha256() {
  if [ "$platform" = macos ]; then
    shasum -a 256 "$1"
  else
    sha256sum "$1"
  fi
}

prepare() {
  case "$platform" in
  linux)
    sudo apt-get update
    sudo apt-get install --assume-yes --no-install-recommends \
      wget lbzip2 libc6-dbg
    ;;
  freebsd)
    sudo pkg install -y wget autoconf automake gcc git bzip2 gmake
    ;;
  macos) ;; # build_valgrind_macos.sh builds its own autotools
  esac
}

build() {
  case "$platform" in
  linux | freebsd) ./build_valgrind.sh "$VALGRIND_VERSION" "$platform" ;;
  macos) ./build_valgrind_macos.sh "$VALGRIND_VERSION" "$FORK_SHA" ;;
  esac
}

package() {
  root="$(pwd)/build/root"
  rm -rf "$root" "$dist"
  mkdir -p "$root" "$dist"

  "$make" -C "build/valgrind-${VALGRIND_VERSION}" -j"$ncpus" install \
    BUILD_DOCS=none DESTDIR="$root"
  rm -rf "${root}${prefix}/share/man" "${root}${prefix}/share/doc"

  # Pack only the prefix, so extracting to / doesn't touch the metadata of
  # /usr, which SIP keeps read-only on macOS. Root owns the entries, so a
  # root extraction doesn't hand the prefix directories to the runner's uid.
  case "$platform" in
  linux) owner="--owner=0 --group=0 --numeric-owner" ;;
  *) owner="--uid 0 --gid 0" ;; # bsdtar
  esac

  cd "$dist"
  # COPYFILE_DISABLE keeps macOS metadata files (._*) out of the archive
  # shellcheck disable=SC2086
  COPYFILE_DISABLE=1 tar czf "$archive" $owner -C "$root" "${prefix#/}"
  sha256 "$archive" >"${archive}.sha256"

  du -h "$archive"
  tar tzf "$archive"
}

# Valgrind looks up its helpers under the compiled-in --prefix, so test the
# archive the way consumers install it
smoke_test() {
  sudo tar xzf "${dist}/${archive}" -C /

  "${prefix}/bin/valgrind" --version
  "${prefix}/bin/valgrind" --tool=memcheck ls -la
  "${prefix}/bin/valgrind" --tool=cachegrind ls -la
}

asset_exists() {
  : "${RELEASE:?}" "${GITHUB_OUTPUT:?}"

  assets="$(gh release view "$RELEASE" --json assets --jq '.assets[].name')"
  if printf '%s\n' "$assets" | grep -Fqx "$archive"; then
    echo "Archive '${archive}' already exists in release '${RELEASE}'"
    exists=true
  else
    exists=false
  fi
  echo "exists=${exists}" >>"$GITHUB_OUTPUT"
}

upload() {
  : "${RELEASE:?}"

  cd "$dist"
  gh release upload "$RELEASE" "$archive" "${archive}.sha256"
}

case "$1" in
prepare) prepare ;;
build) build ;;
package) package ;;
smoke-test) smoke_test ;;
asset-exists) asset_exists ;;
upload) upload ;;
esac
