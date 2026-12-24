#!/bin/bash
# install-dolphin.sh — install KDE Dolphin (23.08.2, full Kubuntu feature set) on macOS.
# Idempotent: safe to re-run. Requires Homebrew + Xcode CLT on an arm64 Mac.
set -euo pipefail

HOMEBREW_PREFIX="$(brew --prefix)"
TAP_NAME="rob-c/kde"
TAP_DIR="$HOMEBREW_PREFIX/Library/Taps/rob-c/homebrew-kde"
SOCKET_DIR="$HOMEBREW_PREFIX/var/run/dbus"
SOCKET="unix:path=$SOCKET_DIR/session-bus-socket"
AS="$HOME/Library/Application Support"
KDE_APPS="$HOME/Applications/KDE"
UID_N="$(id -u)"

echo "==> 1/8: Tap and install (bottled where available; first run builds from source)"
brew tap "$TAP_NAME" https://github.com/rob-c/homebrew-kde
brew install "$TAP_NAME/dolphin" "$TAP_NAME/ark" "$TAP_NAME/konsole" \
             "$TAP_NAME/breeze" "$TAP_NAME/kde-platformtheme" 2>/dev/null \
  || brew install "$TAP_NAME/dolphin" "$TAP_NAME/ark" "$TAP_NAME/konsole" \
                  "$TAP_NAME/breeze" "$TAP_NAME/kde-platformtheme"

echo "==> 2/8: Data directories (QStandardPaths on macOS needs these)"
mkdir -p "$AS"
for d in kf5 kservices5 kservicetypes5 config.kcfg metainfo kxmlgui5 kpackage \
         icons solid dolphin konsole ark mime color-schemes share; do
  [ -e "/opt/homebrew/share/$d" ] && ln -sfn "/opt/homebrew/share/$d" "$AS/$d"
done
mkdir -p "$HOME/.local/bin"

echo "==> 3/8: D-Bus session bus on a fixed socket (shell/GUI apps can address it)"
mkdir -p "$SOCKET_DIR"
brew install dbus 2>/dev/null || true
brew services stop dbus 2>/dev/null || true
cat > "$HOME/Library/LaunchAgents/org.freedesktop.dbus.session.fixed.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>org.freedesktop.dbus.session.fixed</string>
  <key>ProgramArguments</key>
  <array>
    <string>$HOMEBREW_PREFIX/opt/dbus/bin/dbus-daemon</string>
    <string>--session</string>
    <string>--address=$SOCKET</string>
    <string>--nofork</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
</dict>
</plist>
EOF
launchctl bootout "gui/$UID_N/org.freedesktop.dbus.session.fixed" 2>/dev/null || true
launchctl bootstrap "gui/$UID_N" "$HOME/Library/LaunchAgents/org.freedesktop.dbus.session.fixed.plist"

echo "==> 4/8: Baloo indexer daemon + appearance sync"
cat > "$HOME/Library/LaunchAgents/org.kde.baloo.file.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>org.kde.baloo.file</string>
  <key>ProgramArguments</key>
  <array><string>$HOMEBREW_PREFIX/opt/kf5-baloo/bin/baloo_file</string></array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>DBUS_SESSION_BUS_ADDRESS</key><string>$SOCKET</string>
    <key>DYLD_FALLBACK_LIBRARY_PATH</key><string>$HOMEBREW_PREFIX/lib</string>
  </dict>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
</dict>
</plist>
EOF
launchctl bootout "gui/$UID_N/org.kde.baloo.file" 2>/dev/null || true
launchctl bootstrap "gui/$UID_N" "$HOME/Library/LaunchAgents/org.kde.baloo.file.plist"

cat > "$HOME/.local/bin/kde-appearance-sync" <<'EOF'
#!/usr/bin/env python3
import configparser, os, subprocess, sys
KDEGLOBALS = os.path.expanduser("~/Library/Preferences/kdeglobals")
SCHEME_DIR = "/opt/homebrew/share/color-schemes"
def appearance():
    r = subprocess.run(["defaults", "read", "-g", "AppleInterfaceStyle"], capture_output=True, text=True)
    return r.stdout.strip() or "Light"
def read_ini(path):
    cp = configparser.ConfigParser(interpolation=None, strict=False)
    cp.optionxform = str
    with open(path, encoding="utf-8") as f: cp.read_file(f)
    return cp
def main():
    scheme = "Breeze Dark" if appearance() == "Dark" else "Breeze"
    fname = "BreezeDark.colors" if appearance() == "Dark" else "BreezeLight.colors"
    src = read_ini(os.path.join(SCHEME_DIR, fname))
    dest = configparser.ConfigParser(interpolation=None, strict=False); dest.optionxform = str
    if os.path.exists(KDEGLOBALS): dest.read(KDEGLOBALS)
    for section in list(src.sections()):
        if section.startswith("Colors:") or section.startswith("ColorEffects:"):
            if section in dest.sections(): dest.remove_section(section)
            dest.add_section(section)
            for key, value in src.items(section): dest.set(section, key, value)
    if "General" not in dest.sections(): dest.add_section("General")
    dest.set("General", "ColorScheme", scheme)
    if "Icons" not in dest.sections(): dest.add_section("Icons")
    dest.set("Icons", "Theme", "breeze")
    if "KDE" not in dest.sections(): dest.add_section("KDE")
    dest.set("KDE", "widgetStyle", "Breeze")
    with open(KDEGLOBALS, "w", encoding="utf-8") as f: dest.write(f)
    print(f"kdeglobals -> {scheme}")
sys.exit(main())
EOF
chmod +x "$HOME/.local/bin/kde-appearance-sync"
cat > "$HOME/Library/LaunchAgents/org.kde.appearance.sync.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
  <key>Label</key><string>org.kde.appearance.sync</string>
  <key>ProgramArguments</key>
  <array><string>$HOME/.local/bin/kde-appearance-sync</string></array>
  <key>RunAtLoad</key><true/>
  <key>WatchPaths</key><array><string>$HOME/Library/Preferences/.GlobalPreferences.plist</string></array>
</dict></plist>
EOF
launchctl bootout "gui/$UID_N/org.kde.appearance.sync" 2>/dev/null || true
launchctl bootstrap "gui/$UID_N" "$HOME/Library/LaunchAgents/org.kde.appearance.sync.plist"
launchctl kickstart "gui/$UID_N/org.kde.appearance.sync"

echo "==> 5/8: Shell environment"
for f in "$HOME/.zshrc" "$HOME/.zprofile"; do
  if ! grep -q "QT_QPA_PLATFORMTHEME" "$f" 2>/dev/null; then
    cat >> "$f" <<EOF
export DBUS_SESSION_BUS_ADDRESS="$SOCKET"
export DYLD_FALLBACK_LIBRARY_PATH="$HOMEBREW_PREFIX/lib"
export QT_PLUGIN_PATH="$HOMEBREW_PREFIX/lib/qt5/plugins:$HOMEBREW_PREFIX/opt/qt@5/plugins"
export QT_QPA_PLATFORMTHEME=kde
EOF
  fi
done

echo "==> 6/8: App bundles: icons, theme env, re-sign"
mkdir -p "$KDE_APPS"
for app in dolphin:org.kde.dolphin ark:org.kde.ark konsole:org.kde.konsole; do
  name="${app%%:*}"; bid="${app##*:}"
  bundle="$(ls -d "$HOMEBREW_PREFIX/opt/$name/bin/"*.app 2>/dev/null | head -1)"
  [ -z "$bundle" ] && continue
  pl="$bundle/Contents/Info.plist"
  chmod u+w "$pl" "$bundle/Contents" 2>/dev/null || true
  mkdir -p "$bundle/Contents/Resources"
  cp "$TAP_DIR/patches/$name.icns" "$bundle/Contents/Resources/" 2>/dev/null || true
  for kv in "LSEnvironment:DBUS_SESSION_BUS_ADDRESS string $SOCKET" \
            "LSEnvironment:DYLD_FALLBACK_LIBRARY_PATH string $HOMEBREW_PREFIX/lib" \
            "LSEnvironment:QT_PLUGIN_PATH string $HOMEBREW_PREFIX/lib/qt5/plugins:$HOMEBREW_PREFIX/opt/qt@5/plugins" \
            "LSEnvironment:QT_QPA_PLATFORMTHEME string kde" \
            "CFBundleIdentifier string $bid" \
            "CFBundleIconFile string $name.icns"; do
    key="${kv%% *}" ; kv="${kv#* }" ; val="${kv#* }"
    kname="${key#*:}"
    /usr/libexec/PlistBuddy -c "Delete :$kname" "$pl" >/dev/null 2>&1 || true
    /usr/libexec/PlistBuddy -c "Add :$key $kv" "$pl" >/dev/null 2>&1 || true
  done
  codesign --force --deep -s - "$bundle" >/dev/null 2>&1 || true
  ln -sfn "$bundle" "$KDE_APPS/$name.app"
done

echo "==> 7/8: Rebuild the KDE service cache"
export DBUS_SESSION_BUS_ADDRESS="$SOCKET" DYLD_FALLBACK_LIBRARY_PATH="$HOMEBREW_PREFIX/lib"
"$HOMEBREW_PREFIX/opt/kf5-kservice/bin/kbuildsycoca5" --noincremental 2>&1 | tail -1 || true

echo "==> 8/8: 'Open in Dolphin' helper (drag onto the Finder toolbar)"
cat > /tmp/open-in-dolphin.applescript <<EOF
on run
    tell application "Finder"
        set sel to selection
    end tell
    if (count of sel) is 0 then
        do shell script "open -a dolphin.app ~"
    else
        repeat with anItem in sel
            do shell script "open -a dolphin.app " & quoted form of (POSIX path of (anItem as alias))
        end repeat
    end if
end run
EOF
osacompile -o "$KDE_APPS/Open in Dolphin.app" /tmp/open-in-dolphin.applescript 2>/dev/null || true

echo
echo "Done. Launch from ~/Applications/KDE/dolphin.app (or Spotlight)."
echo "Tips: pin Dolphin to the Dock; drag 'Open in Dolphin.app' onto the"
echo "Finder toolbar to open any Finder selection in Dolphin with one click."
echo "macOS will not let you replace Finder for folder double-clicks."
