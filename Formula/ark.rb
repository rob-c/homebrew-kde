require_relative "../lib/cmake"

class Ark < Formula
  desc "KDE Archiving tool: graphical file compression/decompression and the Dolphin Compress/Extract service menus"
  homepage "https://apps.kde.org/ark"
  url "https://download.kde.org/stable/release-service/23.08.2/src/ark-23.08.2.tar.xz"
  sha256 "3112e6be5eae476c851ece194b2b68888d29b167b7ec1b3a8754a8838ee72b6f"
  head "https://invent.kde.org/utilities/ark.git", branch: "master"

  depends_on "cmake" => [:build, :test]
  depends_on "extra-cmake-modules" => [:build, :test]
  depends_on "kde-mac/kde/kf5-kdoctools" => :build
  depends_on "ninja" => :build

  depends_on "kde-mac/kde/kde-platformtheme"
  depends_on "kde-mac/kde/kf5-kconfig"
  depends_on "kde-mac/kde/kf5-kcrash"
  depends_on "kde-mac/kde/kf5-kdbusaddons"
  depends_on "kde-mac/kde/kf5-kiconthemes"
  depends_on "kde-mac/kde/kf5-kio"
  depends_on "kde-mac/kde/kf5-kparts"
  depends_on "kde-mac/kde/kf5-kpty"
  depends_on "kde-mac/kde/kf5-kservice"
  depends_on "kde-mac/kde/kf5-kwidgetsaddons"
  depends_on "kde-mac/kde/kf5-kwindowsystem"
  depends_on "libarchive"
  depends_on "libzip"
  depends_on "qt@5"

  def install
    system "cmake", *kde_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
    prefix.install "build/install_manifest.txt"
    # Ark is launched from Dolphin and from Finder; both need the KDE
    # environment and the native menu bar the cocoa platform theme provides.
    kde_write_app_environment "#{bin}/ark.app",
                              identifier: "org.kde.Ark", name: "Ark", version: version if (bin/"ark.app/Contents/Info.plist").exist?
  end

  def caveats
    <<~EOS
      Compress/Extract context-menu entries are now available in Dolphin.
      For 7z/rar archives also install external helpers:
        brew install p7zip unrar
    EOS
  end

  def test
    assert_match "ark", shell_output("#{bin}/ark.app/Contents/MacOS/ark --help")
  end
end
