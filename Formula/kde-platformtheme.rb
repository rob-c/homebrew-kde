class KdePlatformtheme < Formula
  desc "QPlatformTheme plugin giving KDE apps the kdeglobals palette, the KDE icon themes and the Breeze style on macOS (replaces plasma-integration)"
  homepage "https://invent.kde.org/plasma/plasma-integration"
  url "https://raw.githubusercontent.com/rob-c/homebrew-kde/main/patches/kdeplatformtheme-1.1.0.tar.gz"
  sha256 "427a11befe4f2a29f416f9ed01f936b9008bb569ebd982fa3b8653c696c65bdd"

  depends_on "cmake" => :build
  depends_on "ninja" => :build
  depends_on "kde-mac/kde/kf5-kconfigwidgets"
  depends_on "qt@5"

  def install
    # std_cmake_args installs into the keg (prefix). Never point the install at
    # HOMEBREW_PREFIX: recent Homebrew refuses writes outside the keg, and brew
    # must own the symlink in lib/qt5/plugins/platformthemes.
    system "cmake", "-S", ".", "-B", "build", *std_cmake_args,
           "-DCMAKE_BUILD_TYPE=Release",
           "-DCMAKE_PREFIX_PATH=#{HOMEBREW_PREFIX};#{Formula["qt@5"].opt_prefix}"
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
  end

  def caveats
    <<~EOS
      Activate with: export QT_QPA_PLATFORMTHEME=kde
      (handled by the tap's install script and app Info.plist LSEnvironment)
    EOS
  end

  def test
    assert_predicate lib/"qt5/plugins/platformthemes/kdeplatformtheme.so", :exist?
    assert_predicate share/"color-schemes/Oxygen.colors", :exist?
  end
end
