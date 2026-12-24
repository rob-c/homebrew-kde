require_relative "../lib/cmake"

# Oxygen icon theme for KDE (the Oxygen desktop's icon set).
#
# Upstream only ever installs the eight PNG size directories (8x8 … 256x256) to
# ${KDE_INSTALL_ICONDIR}/oxygen/base plus a top-level index.theme; the scalable/
# tree (402 MB of SVG sources) is never installed by upstream and is not needed:
# QIconLoader scales from the PNG set and the 256x256/hi-dpi entries cover
# Retina displays.
#
# Note the tarball name: the framework release is "oxygen-icons5-<version>"
# (there is no plain "oxygen-icons-5.111.0" on download.kde.org).
class OxygenIcons < Formula
  desc "Oxygen icon theme for KDE"
  homepage "https://invent.kde.org/frameworks/oxygen-icons5"
  url "https://download.kde.org/stable/frameworks/5.111/oxygen-icons5-5.111.0.tar.xz"
  sha256 "fabc69b3b1357274f8e7d03646db04f6b707ac8b698abb221ed433121a84e4ae"
  license "LGPL-3.0-or-later"

  depends_on "cmake" => :build
  depends_on "extra-cmake-modules" => :build
  depends_on "ninja" => :build

  def install
    # kde_cmake_args carries -G Ninja, the KDE install dirs and the prefix.
    system "cmake", *kde_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
    prefix.install "build/install_manifest.txt"

    # Homebrew links share/icons/oxygen/{,base,index.theme} into the prefix, so
    # `[Icons] Theme=oxygen` in kdeglobals (and QIcon::setThemeName) find it.
    (share/"icons/oxygen").mkpath
  end

  def caveats
    <<~EOS
      Select the theme with:
        kwriteconfig5 --file kdeglobals --group Icons --key Theme oxygen
      (on macOS the KDE config lives in ~/Library/Preferences/kdeglobals)
      or use System Settings > Appearance > Icons.
    EOS
  end

  test do
    assert_predicate share/"icons/oxygen/index.theme", :exist?
    assert_predicate share/"icons/oxygen/base/32x32/places/folder.png", :exist?
  end
end
