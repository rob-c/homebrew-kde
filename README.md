# homebrew-kde — KDE Dolphin, fully working on macOS

A tap that installs **Dolphin 23.08.2** on Apple Silicon Macs with the
complete Kubuntu feature set: tabs, split view, terminal panel (konsolepart),
inline archive browsing + Compress/Extract (Ark), full-text search (Baloo
ported to FSEvents), the Breeze Dark/Light look, thumbnails, KIO slaves
(trash, sftp, fish, mtp, ...), VCS plugins, and more.

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/rob-c/homebrew-kde/main/install.sh | bash
```

or: `brew tap rob-c/kde https://github.com/rob-c/homebrew-kde` then
`brew install rob-c/kde/dolphin`.

## Requirements

- Apple Silicon Mac, macOS 13+
- [Homebrew](https://brew.sh)
- Xcode Command Line Tools (`xcode-select --install`)

## What's in here

| Piece | Why it exists |
| --- | --- |
| `Formula/kf5-*.rb` (46) | The KF5 5.111 framework stack, rebuilt to work around homebrew-core's KF6/Qt6 migration (ki18n, karchive, kdoctools, qca-qt5 were rewritten) |
| `Formula/dolphin.rb`, `konsole.rb`, `ark.rb`, `kio-extras.rb` | The apps, wired to the local KF5 formulas, baloo and baloo-widgets |
| `Formula/kf5-baloo.rb` | Baloo with a patch that replaces Linux inotify with a macOS FSEvents implementation (daemon + baloosearch/tags/timeline slaves) |
| `Formula/breeze.rb` | The Plasma Breeze widget style + color schemes (built Qt5, decorations off) |
| `Formula/kde-platformtheme.rb` | A small QPlatformTheme plugin that gives KDE apps the kdeglobals palette and Breeze style — the missing piece vs. Linux, where plasma-integration does this |
| `install.sh` | Everything the machine needs beyond `brew install`: D-Bus on a fixed socket, Baloo + appearance-sync LaunchAgents, Application Support symlinks, app icons, LSEnvironment in the app bundles, the 'Open in Dolphin' Finder helper |
| `patches/` | The FSEvents shim source, the platform-theme plugin source, the generated .icns icons, and the two kio-extras worker patches (`kio-extras-smb-auth.patch`, `kio-extras-nfs-port.patch`) that `Formula/kio-extras.rb` applies at build time |

## After installing or reinstalling kio-extras

`brew reinstall kde-mac/kde/kio-extras` can finish without linking the workers
into the prefix, and then every `nfs:/`, `smb:/` and `archive:/` URL fails with
`Unknown protocol`. Run this once after any rebuild:

```bash
brew link --overwrite kde-mac/kde/kio-extras
export DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib
export XDG_DATA_DIRS=/opt/homebrew/share
export QT_PLUGIN_PATH="/opt/homebrew/lib/qt5/plugins:/opt/homebrew/opt/qt@5/plugins"
kbuildsycoca5 --noincremental
pkill -f 'libexec/kf5/kiod5'; pkill -f kioslave5
```

`lib/qt5/plugins/kf5/kio/` should then hold 22 workers. The SMB worker tries an
anonymous session first and prompts for credentials only when the server
refuses it; the NFS worker honours the port in `nfs://host:port/export` instead
of insisting on a local portmapper.

## Using Dolphin instead of Finder

- Pin `~/Applications/KDE/dolphin.app` to the Dock.
- Drag `Open in Dolphin.app` onto the Finder toolbar: one click opens the
  current Finder selection in Dolphin.
- macOS does not allow replacing Finder as the app that opens folder
  double-clicks — that's a Finder hard-wiring, not something this tap can
  change.

## Known limits

- PackageKit and KUserFeedback integrations are Linux-only and not built.
- RAR creation needs the proprietary `rar` tool (extraction works via
  libarchive).

## License

The formulas and scripts here are MIT-licensed; the packaged KDE software
carries its own (GPL/LGPL) licenses.
