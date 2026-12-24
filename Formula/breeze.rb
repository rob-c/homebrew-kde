require_relative "../lib/cmake"

class Breeze < Formula
  desc "KDE Breeze: the default Plasma widget style, color schemes, and cursor/cursor assets (Qt5/KF5 build)"
  homepage "https://quickgit.kde.org/?p=breeze.git"
  url "https://download.kde.org/stable/plasma/5.27.11/breeze-5.27.11.tar.xz"
  sha256 "14756a2fe5bc3db11ca954ff0df9b98e8d78ada4b231111780c42ee627dd4cab"

  depends_on "cmake" => [:build, :test]
  depends_on "extra-cmake-modules" => [:build, :test]
  depends_on "ninja" => :build

  depends_on "kde-mac/kde/kf5-kcmutils"
  depends_on "kde-mac/kde/kf5-kconfigwidgets"
  depends_on "kde-mac/kde/kf5-kguiaddons"
  depends_on "kde-mac/kde/kf5-ki18n"
  depends_on "kde-mac/kde/kf5-kiconthemes"
  depends_on "kde-mac/kde/kf5-kirigami2"
  depends_on "kde-mac/kde/kf5-kwidgetsaddons"
  depends_on "kde-mac/kde/kf5-kwindowsystem"
  depends_on "qt@5"

  def install
    args = kde_cmake_args
    args << "-DWITH_DECORATIONS=OFF" # no KWin on macOS
    args << "-DWITH_WALLPAPERS=OFF"  # keep the bottle small
    args << "-DQT_MAJOR_VERSION=5"   # stay on the Qt5/KF5 stack
    system "cmake", *args, "-S", ".", "-B", "build"
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
    prefix.install "build/install_manifest.txt"
  end

  def caveats
    <<~EOS
      Activate the Breeze look for all KDE apps:
        kwriteconfig5 --file kdeglobals --group KDE --key widgetStyle Breeze
        kwriteconfig5 --file kdeglobals --group General --key ColorScheme "Breeze Dark"
        kwriteconfig5 --file kdeglobals --group Icons --key Theme breeze
      and export QT_STYLE_OVERRIDE=Breeze (no platform-theme plugin exists on macOS).
    EOS
  end

  def test
    assert_predicate lib/"qt5/plugins/styles", :exist?
  end
end
