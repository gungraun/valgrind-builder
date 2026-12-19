#!/bin/sh -eux
# spell-checker: ignore autogen ncpu ncpus lbmacos Brunner

# Build Valgrind on macOS from a pinned commit of the
# LouisBrunner/valgrind-macos fork. Upstream Valgrind doesn't support recent
# macOS versions or arm64.
#
# The first argument is the upstream Valgrind version the fork commit is
# labeled with, the second argument is the full commit SHA of the fork.

VALGRIND_VERSION="${1:-3.28.1}"
FORK_SHA="${2:-3d5d572ebb82cdf3de5e77241fa0c0da2a9ddc00}"
FORK_URL="https://github.com/LouisBrunner/valgrind-macos.git"
BUILD_DIR="$(pwd)/build"
TOOLS_DIR="${BUILD_DIR}/tools"
SRC_DIR="${BUILD_DIR}/valgrind-${VALGRIND_VERSION}"

# The GNU autotools needed by autogen.sh. The runner images don't ship them and
# Apple's m4 is too old for autoconf.
M4_VERSION="1.4.21"
M4_SHA256="38ae59f7a30bf9c108193cc5c25fbb06014f21e230c7ede2eff614f7b7c37ed8"
AUTOCONF_VERSION="2.73"
AUTOCONF_SHA256="259ddfa3bddc799cfb81489cc0f17dfdf1bd6d1505dda53c0f45ff60d6a4f9a7"
AUTOMAKE_VERSION="1.20"
AUTOMAKE_SHA256="00c0e397a3c0096b1b9167eb4a5ecb87a66fe50888d939c4e02111e603936570"

ncpus=$(sysctl -n hw.ncpu)

# Download, verify, build and install a GNU tool into TOOLS_DIR
#
# $1: name, $2: version, $3: SHA-256 of the tarball
build_tool() {
  tarball="$1-$2.tar.gz"

  cd "${BUILD_DIR}"
  # ftpmirror.gnu.org redirects to a nearby mirror; fall back to the main
  # server. The SHA-256 check below verifies whichever answered.
  for url in "https://ftpmirror.gnu.org/gnu/$1/${tarball}" \
    "https://ftp.gnu.org/gnu/$1/${tarball}"; do
    if curl -fsSL --retry 3 --connect-timeout 30 -o "${tarball}" "${url}"; then
      break
    fi
  done
  echo "$3  ${tarball}" | shasum -a 256 -c -

  tar xzf "${tarball}"
  cd "$1-$2"
  ./configure --prefix="${TOOLS_DIR}"
  make -j"${ncpus}"
  make install
}

mkdir -p "${BUILD_DIR}"

PATH="${TOOLS_DIR}/bin:${PATH}"
export PATH

build_tool m4 "${M4_VERSION}" "${M4_SHA256}"
build_tool autoconf "${AUTOCONF_VERSION}" "${AUTOCONF_SHA256}"
build_tool automake "${AUTOMAKE_VERSION}" "${AUTOMAKE_SHA256}"

mkdir -p "${SRC_DIR}"
cd "${SRC_DIR}"
git init -q
git remote add origin "${FORK_URL}"
git fetch --depth 1 origin "${FORK_SHA}"
git checkout -q FETCH_HEAD
test "$(git rev-parse HEAD)" = "${FORK_SHA}"

./autogen.sh
./configure --enable-tls --prefix=/usr/local

make -j"${ncpus}" BUILD_DOCS=none
