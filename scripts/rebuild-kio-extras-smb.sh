#!/bin/bash
# Rebuild kio-extras' smb:/ worker with the macOS auth fix and install it.
#
# Why this exists: `brew reinstall kio-extras` drops the fix, so the working
# smb.so has to be rebuilt from source + patched. The patch makes SMB usable
# on macOS in two ways:
#   1. one anonymous session is attempted before giving up (a stock macOS KIO
#      worker sends the local UNIX user name, which most servers reject with
#      NT_STATUS_NO_SUCH_USER -> ENOENT -> "file does not exist"),
#   2. access-denied on stat() raises the KDE credential dialog instead of
#      failing silently, then retries the stat with the new credentials.
#
# Usage:  scripts/rebuild-kio-extras-smb.sh
#         SKIP_CONFIGURE=1 scripts/rebuild-kio-extras-smb.sh   # patch+rebuild only
#
# Prereqs: kio-extras source tree at $SRC (git checkout of kio-extras 23.08.2),
#          cmake/ninja, and codesign. Set SRC to elsewhere if you keep it
#          another place.
set -euo pipefail

SRC=${SRC:-/tmp/kioex-src}
PATCH=${PATCH:-$(cd "$(dirname "$0")/.." && pwd)/patches/kio-extras-smb-auth.patch}
CELLAR=/opt/homebrew/Cellar/kio-extras/23.08.2
PLUGIN=$CELLAR/lib/qt5/plugins/kf5/kio/smb.so
TARGETS="kio_smb kded-smbwatcher"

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
    # Plain /opt/homebrew as prefix fails: Qt5Config.cmake is only found when
    # the qt@5 and kf5-kio keg prefixes are listed explicitly.
    cmake -G Ninja -B "$SRC/build" -S "$SRC" \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_PREFIX_PATH="/opt/homebrew;/opt/homebrew/opt/qt@5;/opt/homebrew/opt/kf5-kio" \
        -DCMAKE_INSTALL_PREFIX="$CELLAR" \
        -DCMAKE_INSTALL_RPATH="/opt/homebrew/lib"
fi

echo "== 3/5 build $TARGETS"
cmake --build "$SRC/build" --target $TARGETS -j 8

echo "== 4/5 install + re-sign"
cp "$SRC/build/bin/kf5/kio/smb.so" "$PLUGIN"
chmod u+w "$PLUGIN"
# Mandatory: a plain cp leaves an ad-hoc linker signature that macOS SIGKILLs
# on dlopen ("Code Signature Invalid"), crashing every KIO client.
codesign --force -s - "$PLUGIN"
codesign --verify --verbose=1 "$PLUGIN"
ls -l "$PLUGIN"

echo "== 5/5 drop stale credential state"
# A running kiod5 keeps the old password cache and makes the first operations
# after a plugin swap stall for ~30 s. Cheap to restart, so always restart.
pkill -f 'libexec/kf5/kiod5' || true
pkill -f 'kioslave5' || true
echo "done - open a new smb:/ location in Dolphin"
