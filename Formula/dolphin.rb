require_relative "../lib/cmake"

class Dolphin < Formula
  desc "KDE File Manager"
  homepage "https://apps.kde.org/dolphin"
  url "https://download.kde.org/stable/release-service/23.08.2/src/dolphin-23.08.2.tar.xz"
  sha256 "0bca082410c4a1ab0ac60f76b0fbefa31c749dabe8a57cb53a33806cf53f6b2f"
  head "https://invent.kde.org/system/dolphin.git", branch: "master"

  depends_on "cmake" => [:build, :test]
  depends_on "extra-cmake-modules" => [:build, :test]
  depends_on "kde-mac/kde/kf5-kdoctools" => :build
  depends_on "ninja" => :build

  depends_on "kde-mac/kde/kde-platformtheme"
  depends_on "kde-mac/kde/kf5-breeze-icons"
  depends_on "kde-mac/kde/kf5-baloo"
  depends_on "kde-mac/kde/baloo-widgets"
  depends_on "kde-mac/kde/kf5-kactivities"
  depends_on "kde-mac/kde/kf5-kcmutils"
  depends_on "kde-mac/kde/kf5-kfilemetadata"
  depends_on "kde-mac/kde/kf5-kinit"
  depends_on "kde-mac/kde/kf5-knewstuff"
  depends_on "kde-mac/kde/kf5-kparts"
  depends_on "kde-mac/kde/kio-extras"
  depends_on "kde-mac/kde/konsole"
  depends_on "ruby"

  def install
    system "cmake", *kde_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
    prefix.install "build/install_manifest.txt"
    # Finder, the Dock and "open -a" hand a process almost no environment; the
    # helper writes the KDE one into the bundle and re-signs it.
    # Dolphin's CMakeLists.txt sets no MACOSX_BUNDLE_* properties, so the bundle
    # identity has to be filled in here (see kde_fill_bundle_plist).
    kde_write_app_environment "#{bin}/dolphin.app",
                              identifier: "org.kde.dolphin", name: "Dolphin", version: version

    # Dolphin reads a convenience icontheme.rcc next to its colour schemes. The
    # icon themes are installed as loose files, so link the Breeze rcc only when
    # it exists. This has to happen in the keg during install: recent Homebrew
    # runs post_install in a context that cannot create files below
    # HOMEBREW_PREFIX (the step failed with "Operation not permitted").
    # (test the prefix copy: the icon themes live in their own kegs)
    rcc = HOMEBREW_PREFIX/"share/icons/breeze/breeze-icons.rcc"
    ln_sf "../../icons/breeze/breeze-icons.rcc", share/"dolphin/icontheme.rcc" if rcc.exist?
  end

  def caveats
    <<~EOS
      You need to take some manual steps in order to make this formula work:
        "$(brew --repo kde-mac/kde)/tools/do-caveats.sh"
    EOS
  end

  test do
    assert_match "help", shell_output("#{bin}/dolphin.app/Contents/MacOS/dolphin --help")
  end
end
