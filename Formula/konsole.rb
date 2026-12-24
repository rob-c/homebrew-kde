require_relative "../lib/cmake"

class Konsole < Formula
  desc "KDE's terminal emulator"
  homepage "https://konsole.kde.org/"
  url "https://download.kde.org/stable/release-service/23.08.2/src/konsole-23.08.2.tar.xz"
  sha256 "51c48851ea2d7dd6959cdeb4d2b26f3c5b502f6e84d92c24ada2b93a46d1e9a0"
  head "https://invent.kde.org/utilities/konsole.git", branch: "master"

  depends_on "cmake" => [:build, :test]
  depends_on "extra-cmake-modules" => [:build, :test]
  depends_on "kde-mac/kde/kf5-kdoctools" => :build
  depends_on "ninja" => :build

  depends_on "kde-mac/kde/kf5-breeze-icons"
  depends_on "kde-mac/kde/kf5-kinit"
  depends_on "kde-mac/kde/kf5-knewstuff"
  depends_on "kde-mac/kde/kf5-knotifyconfig"
  depends_on "kde-mac/kde/kf5-kparts"
  depends_on "kde-mac/kde/kf5-kpty"

  def install
    system "cmake", *kde_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
    prefix.install "build/install_manifest.txt"
    # Everything a KDE app needs when it is started from Finder rather than a
    # shell: the Qt plugin path, the KDE platform theme (kdeglobals palette +
    # Breeze style), the XDG data root (without it Qt finds no MIME database and
    # every file icon renders as a blank page on macOS), the Homebrew libs and
    # the session bus. Finder launches inherit nothing, hence LSEnvironment.
    qtpp = `#{Formula["qt@5"].bin}/qtpaths --plugin-dir`.chomp
    env = {
      "QT_PLUGIN_PATH"             => "#{qtpp}:#{HOMEBREW_PREFIX}/lib/qt5/plugins",
      "QT_QPA_PLATFORMTHEME"       => "kde",
      "XDG_DATA_DIRS"              => "#{HOMEBREW_PREFIX}/share",
      "DYLD_FALLBACK_LIBRARY_PATH" => "#{HOMEBREW_PREFIX}/lib",
      "DBUS_SESSION_BUS_ADDRESS"   => "unix:path=#{HOMEBREW_PREFIX}/var/run/dbus/session-bus-socket",
    }
    plist = "#{bin}/konsole.app/Contents/Info.plist"
    env.each do |key, value|
      quiet_system "/usr/libexec/PlistBuddy", "-c", "Delete :LSEnvironment:#{key}", plist
      system "/usr/libexec/PlistBuddy", "-c", "Add :LSEnvironment:#{key} string #{value}", plist
    end
    # Editing Info.plist invalidates the bundle signature; re-sign so macOS keeps
    # launching it (a stale signature gets the app SIGKILLed on launch).
    system "codesign", "--force", "-s", "-", "#{bin}/konsole.app"
    # Dolphin's F4 panel and the embedded terminal part both ask for
    # KPluginFactory::loadFactory(KPluginMetaData("konsolepart")). Konsole
    # installs that plugin at lib/qt5/plugins/konsolepart.so, which is *not* one
    # of the directories KPluginMetaData searches for parts, so without this
    # link Dolphin reports "Terminal cannot be shown because Konsole is not
    # installed" even though Konsole is installed.
    parts = lib/"qt5/plugins/kf5/parts"
    mkdir_p parts
    ln_sf lib/"qt5/plugins/konsolepart.so", parts/"konsolepart.so"

    # Konsole reads its icon theme from an icontheme.rcc next to its colour
    # schemes. Done inside the keg (instead of post_install, which recent
    # Homebrew runs in a context that fails to create it in the shared prefix)
    # so brew owns the link like any other file.
    # (test the prefix copy: the icon themes live in their own kegs)
    rcc = HOMEBREW_PREFIX/"share/icons/breeze/breeze-icons.rcc"
    ln_sf "../../../icons/breeze/breeze-icons.rcc", share/"konsole/icontheme.rcc" if rcc.exist?
  end

  def caveats
    <<~EOS
      You need to take some manual steps in order to make this formula work:
        "$(brew --repo kde-mac/kde)/tools/do-caveats.sh"
    EOS
  end

  test do
    assert_match "help", shell_output("#{bin}/konsole.app/Contents/MacOS/konsole --help")
  end
end
