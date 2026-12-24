require_relative "../lib/cmake"

# Oxygen icon theme for KDE — the icon set of the Oxygen desktop (KDE 4 and
# early Plasma 5), still the best-matching icons for the Oxygen colour scheme.
#
# The tarball is pure data: PNGs in eight size directories plus index.theme.
# Upstream's CMakeLists only installs those eight directories to
# ${KDE_INSTALL_ICONDIR}/oxygen/base and index.theme to
# ${KDE_INSTALL_ICONDIR}/oxygen; scalable/ (402 MB of SVG sources) is never
# installed and is not needed, because QIconLoader scales the PNG set and the
# 256x256 entries cover Retina displays.
#
# Installing the files directly (instead of running cmake) avoids pulling Qt5
# into the dependency graph of a formula that has no code in it.
class OxygenIcons < Formula
  desc "Oxygen icon theme for KDE"
  homepage "https://invent.kde.org/frameworks/oxygen-icons5"
  url "https://download.kde.org/stable/frameworks/5.111/oxygen-icons5-5.111.0.tar.xz"
  sha256 "fabc69b3b1357274f8e7d03646db04f6b707ac8b698abb221ed433121a84e4ae"
  license "LGPL-3.0-or-later"

  # Note the tarball name: the framework release is "oxygen-icons5-<version>"
  # (there is no plain "oxygen-icons-5.111.0" on download.kde.org).
  ICON_DIRS = %w[8x8 16x16 22x22 32x32 48x48 64x64 128x128 256x256].freeze

  def install
    target = share/"icons/oxygen"
    target.mkpath
    # Same layout as upstream: base/<size>/<context>/<icon>.png, so the paths in
    # index.theme ("base/16x16/places") resolve.
    ICON_DIRS.each do |size|
      (target/"base").install Dir["#{size}/*"]
    end
    # The high-DPI variants are not part of upstream's install set; Qt picks the
    # next larger PNG for a @2x request, so they are only a nice-to-have.
    %w[64x64@2x 128x128@2x].each do |size|
      next unless File.directory?(size)

      (target/"base").install Dir["#{size}/*"]
    end
    target.install "index.theme"
  end

  def caveats
    <<~EOS
      Select the theme with:
        kwriteconfig5 --file kdeglobals --group Icons --key Theme oxygen
      (on macOS the KDE config lives in ~/Library/Preferences/kdeglobals)
      or choose it under Appearance > Icons in System Settings.
    EOS
  end

  test do
    assert_predicate share/"icons/oxygen/index.theme", :exist?
    assert_predicate share/"icons/oxygen/base/32x32/places/folder.png", :exist?
  end
end
