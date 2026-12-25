# frozen_string_literal: true

require "formula"

def kde_cmake_args
  std_cmake_args + %W[
    -G Ninja
    -B build
    -S .
    -D BUILD_QCH=ON
    -D BUILD_TESTING=ON
    -D BUILD_TESTS=ON
    -D BUILD_UNITTESTS=ON
    -D CMAKE_INSTALL_BUNDLEDIR=#{bin}
    -D KDE_INSTALL_LIBDIR=lib
    -D KDE_INSTALL_PLUGINDIR=lib/qt5/plugins
    -D KDE_INSTALL_QMLDIR=lib/qt5/qml
    -D KDE_INSTALL_QTPLUGINDIR=lib/qt5/plugins
    -D APPLE_SUPPRESS_X11_WARNING=ON
    -D KF_IGNORE_PLATFORM_CHECK=ON
  ]
end

# The environment a KDE app needs when it is started from Finder, the Dock or
# "open -a" rather than from a shell: LaunchServices gives such a process almost
# nothing. Written into the bundle's Info.plist as LSEnvironment by
# kde_write_app_environment below.
#
# QT_STYLE_OVERRIDE=kdestyle (from kde-platformtheme) applies the kdeglobals
# palette and the KDE icon theme through a QStyle plugin. QT_QPA_PLATFORMTHEME is
# deliberately *not* set: a platform theme other than cocoa means
# QPlatformTheme::createPlatformMenuBar() is gone, and with it the native macOS
# menu bar (and the native open/save panels).
def kde_app_environment
  qtpp = `#{Formula["qt@5"].bin}/qtpaths --plugin-dir`.chomp
  {
    "QT_PLUGIN_PATH"             => "#{qtpp}:#{HOMEBREW_PREFIX}/lib/qt5/plugins",
    "QT_STYLE_OVERRIDE"          => "kdestyle",
    "XDG_DATA_DIRS"              => "#{HOMEBREW_PREFIX}/share",
    # The prefix holds the system-wide KDE configuration (menus/, *.rc defaults,
    # the konsolerc below). macOS has no /etc/xdg in Qt's default search path, so
    # without this every KDE application starts from compiled-in defaults only.
    "XDG_CONFIG_DIRS"            => "#{HOMEBREW_PREFIX}/etc/xdg",
    "DYLD_FALLBACK_LIBRARY_PATH" => "#{HOMEBREW_PREFIX}/lib",
    "DBUS_SESSION_BUS_ADDRESS"   => "unix:path=#{HOMEBREW_PREFIX}/var/run/dbus/session-bus-socket",
  }
end

# Write that environment into <bundle>/Contents/Info.plist and re-sign. Editing
# the plist invalidates the bundle signature, and a stale signature gets the app
# SIGKILLed on launch, so the codesign call is not optional.
# Run one PlistBuddy command against a plist, quietly and infallibly: the
# "Delete" of a key an older install never wrote is expected to fail.
# SystemCommand rather than Kernel#system, because this file defines top-level
# helpers and quiet_system is a formula instance method.
def plist_buddy(plist, command)
  SystemCommand.quiet_system("/usr/libexec/PlistBuddy", "-c", command, plist)
end

# Fill the bundle identity fields that a KDE CMake project may have left empty.
#
# Dolphin never sets the MACOSX_BUNDLE_* properties, so its Info.plist ships with
# CFBundleIdentifier, CFBundleName, CFBundleVersion and CFBundleShortVersionString
# present but *empty*. LaunchServices then has no identity for the app: `open -b`
# cannot find it, Apple Events cannot address it, the menu bar shows the raw
# executable name, and TCC records a Full Disk Access grant against nothing (so
# granting it never sticks). Konsole and Ark fill their own, so a value that is
# already set is left alone and this only repairs what the build omitted.
def kde_fill_bundle_plist(bundle, identifier:, name:, version:)
  plist = "#{bundle}/Contents/Info.plist"
  fields = {
    "CFBundleIdentifier"           => identifier,
    "CFBundleName"                 => name,
    "CFBundleDisplayName"          => name,
    "CFBundleVersion"              => version,
    "CFBundleShortVersionString"   => version,
    "CFBundleGetInfoString"        => "#{name} #{version} (Homebrew)",
    "NSHumanReadableCopyright"     => "KDE e.V. - GNU General Public License v2 or later",
  }
  fields.each do |key, value|
    current = `/usr/libexec/PlistBuddy -c "Print :#{key}" "#{plist}" 2>/dev/null`.chomp
    next unless current.empty?

    plist_buddy plist, "Delete :#{key}"
    SystemCommand.run!("/usr/libexec/PlistBuddy",
                       args: ["-c", "Add :#{key} string #{value}", plist],
                       print_stdout: false)
  end
end

# Write the bundle identity (when given) and the environment into
# <bundle>/Contents/Info.plist, then re-sign. Editing the plist invalidates the
# bundle signature, and a stale signature gets the app SIGKILLed on launch, so the
# codesign call is not optional.
def kde_write_app_environment(bundle, **identity)
  plist = "#{bundle}/Contents/Info.plist"
  kde_fill_bundle_plist(bundle, **identity) unless identity.empty?
  # A platform theme left over from an older install would take the native menu
  # bar away, so remove it explicitly instead of only writing our own keys.
  plist_buddy plist, "Delete :LSEnvironment:QT_QPA_PLATFORMTHEME"
  kde_app_environment.each do |key, value|
    plist_buddy plist, "Delete :LSEnvironment:#{key}"
    SystemCommand.run!("/usr/libexec/PlistBuddy",
                       args: ["-c", "Add :LSEnvironment:#{key} string #{value}", plist],
                       print_stdout: false)
  end
  SystemCommand.run!("codesign", args: ["--force", "-s", "-", bundle], print_stdout: false)
end
