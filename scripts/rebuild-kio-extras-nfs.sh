#!/bin/bash
# Rebuild kio-extras' nfs:/ worker with the macOS port + fail-fast fix and install it.
#
# Why this exists: stock kio-extras 23.08.2 ignores the port in an
# `nfs://host:port/export` URL - kio_nfs.cpp parses the URL, drops the port and
# always asks the local portmapper, so the only way to reach a server was to own
# port 111 (root on macOS) or hope for rpcbind on the loopback. That makes a
# plain user-space NFS server unreachable and makes an unreachable host freeze
# the file view for ~22 s. The patch does three things:
#   1. NFSSlave::setHost() keeps the URL port and the NFSProtocol dials it
#      directly (port 0 keeps the old portmapper path),
#   2. a 3 s TCP probe of port 111 runs before the portmapper attempt, and each
#      RPC call is bounded (CLSET_TIMEOUT 10 s) so a dead host errors out fast,
#   3. the NFS version loop stops on a connection error instead of replaying the
#      whole wait for NFSv2, and capability probes (NULL) use a 5 s timeout.
#
# Usage:  scripts/rebuild-kio-extras-nfs.sh
#         SKIP_CONFIGURE=1 scripts/rebuild-kio-extras-nfs.sh   # patch+rebuild only
#
# Prereqs: kio-extras source tree at $SRC (git checkout of kio-extras 23.08.2),
#          cmake/ninja, codesign. The kio-extras-smb-auth patch may sit in the
#          same tree; this script touches nothing under smb/.
set -euo pipefail

SRC=${SRC:-/tmp/kioex-src}
PATCH=${PATCH:-$(cd "$(dirname "$0")/.." && pwd)/patches/kio-extras-nfs-port.patch}
CELLAR=/opt/homebrew/Cellar/kio-extras/23.08.2
PLUGINDIR=$CELLAR/lib/qt5/plugins/kf5/kio
PLUGIN=$PLUGINDIR/nfs.so
TARGETS="kio_nfs"

[ -d "$SRC/.git" ] || { echo "no git checkout at $SRC"; exit 1; }
[ -f "$PATCH" ] || { echo "no patch at $PATCH"; exit 1; }

echo "== 1/5 apply patch"
if git -C "$SRC" apply --check "$PATCH" 2>/dev/null; then
    git -C "$SRC" apply "$PATCH"
    echo "   applied"
elif git -C "$SRC" apply --check --reverse "$PATCH" 2>/dev/null; then
    echo "   already applied"
else
    echo "   patch neither applies nor is already applied - tree is dirty, stopping"
    exit 1
fi

echo "== 2/5 configure"
if [ "${SKIP_CONFIGURE:-0}" != "1" ] || [ ! -f "$SRC/build/build.ninja" ]; then
    # Homebrew ships no umbrella KF5Config.cmake; each framework keg prefix has
    # to be listed, and Qt5Config.cmake only resolves via the qt@5 keg.
    cmake -G Ninja -B "$SRC/build" -S "$SRC" \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_PREFIX_PATH="/opt/homebrew;/opt/homebrew/opt/qt@5;/opt/homebrew/opt/kf5-kio" \
        -DCMAKE_INSTALL_PREFIX="$CELLAR" \
        -DCMAKE_INSTALL_RPATH="/opt/homebrew/lib"
fi

echo "== 3/5 build $TARGETS"
cmake --build "$SRC/build" --target $TARGETS -j 8

echo "== 4/5 install + re-sign"
# The kio plugin dir is root-owned perms after a brew install; unlock once.
chmod u+w "$PLUGINDIR" 2>/dev/null || true
[ -f "$PLUGIN" ] && chmod u+w "$PLUGIN" || true
cp "$SRC/build/bin/nfs.so" "$PLUGIN"
chmod u+w "$PLUGIN"
# Mandatory: a plain cp leaves an ad-hoc linker signature that macOS SIGKILLs
# on dlopen ("Code Signature Invalid"), which shows up as a crashed kioslave5
# and an "Unknown error" in Dolphin.
codesign --force -s - "$PLUGIN"
codesign --verify --verbose=1 "$PLUGIN"
ls -l "$PLUGIN"

echo "== 5/5 drop stale worker state"
# kiod5 keeps the old plugin loaded; without this the first operation after a
# swap can stall for ~30 s or silently use the previous code.
pkill -f 'libexec/kf5/kiod5' || true
pkill -f 'kioslave5' || true

echo "done - open a new nfs://host:port/export location in Dolphin"
