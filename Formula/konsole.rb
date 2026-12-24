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

  depends_on "kde-mac/kde/kde-platformtheme"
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
    # Finder, the Dock and "open -a" hand a process almost no environment; the
    # helper writes the KDE one into the bundle and re-signs it.
    kde_write_app_environment "#{bin}/konsole.app"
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
