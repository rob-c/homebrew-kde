class KdePlatformtheme < Formula
  desc "KDE colour scheme and icon theme for KDE apps on macOS, applied through a Qt style plugin"
  homepage "https://invent.kde.org/plasma/plasma-integration"
  url "https://raw.githubusercontent.com/rob-c/homebrew-kde/67f47008a9787adba2f7053374da2d9ba0146ae5/patches/kdeplatformtheme-1.2.0.tar.gz"
  sha256 "9d4ac91115410d2eed7e65c828d661270522677479d0298c70cbd93d17fca6f8"

  depends_on "cmake" => :build
  depends_on "ninja" => :build
  depends_on "kde-mac/kde/kf5-kconfigwidgets"
  depends_on "qt@5"

  def install
    # std_cmake_args installs into the keg (prefix). Never point the install at
    # HOMEBREW_PREFIX: recent Homebrew refuses writes outside the keg, and brew
    # must own the symlinks in lib/qt5/plugins/.
    system "cmake", "-S", ".", "-B", "build", *std_cmake_args,
           "-DCMAKE_BUILD_TYPE=Release",
           "-DCMAKE_PREFIX_PATH=#{HOMEBREW_PREFIX};#{Formula["qt@5"].opt_prefix}"
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
  end

  def caveats
    <<~EOS
      Two plugins are installed:

      * kdestyle (lib/qt5/plugins/styles) is the supported one. It applies the
        kdeglobals palette and the KDE icon theme while the cocoa platform theme
        stays in charge, so KDE apps keep the native macOS menu bar and the
        native open/save panels. KDE apps in this tap select it through
        QT_STYLE_OVERRIDE=kdestyle in their Info.plist LSEnvironment.

      * kdeplatformtheme (lib/qt5/plugins/platformthemes) replaces the cocoa
        theme with a KDE one. Use it only when a KDE-identical look matters more
        than native menus and dialogs:
          export QT_QPA_PLATFORMTHEME=kde
    EOS
  end

  def test
    assert_predicate lib/"qt5/plugins/styles/kdestyle.so", :exist?
    assert_predicate lib/"qt5/plugins/platformthemes/kdeplatformtheme.so", :exist?
    assert_predicate share/"color-schemes/Oxygen.colors", :exist?
    assert_predicate share/"color-schemes/OxygenDark.colors", :exist?
  end
end
