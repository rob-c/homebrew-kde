class KdePlatformtheme < Formula
  desc "QPlatformTheme plugin giving KDE apps on macOS the kdeglobals palette and Breeze style (replaces plasma-integration)"
  homepage "https://invent.kde.org/plasma/plasma-integration"
  url "https://raw.githubusercontent.com/rob-c/homebrew-kde/main/patches/kdeplatformtheme-1.0.0.tar.gz"
  sha256 "5f0aa4202db732f4434e567c286e42b8a0951361cbbd2be2c0f299a3335769da"

  depends_on "cmake" => :build
  depends_on "ninja" => :build
  depends_on "kde-mac/kde/kf5-configwidgets"
  depends_on "qt@5"

  def install
    system "cmake", "-S", ".", "-B", "build",
           "-DCMAKE_BUILD_TYPE=Release",
           "-DCMAKE_PREFIX_PATH=#{HOMEBREW_PREFIX};#{Formula["qt@5"].opt_prefix}",
           "-DCMAKE_INSTALL_PREFIX=#{HOMEBREW_PREFIX}",
           "-DCMAKE_OSX_ARCHITECTURES=arm64"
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
  end
end
