class DolphinPlugins < Formula
  desc "Version control plugins for the Dolphin file manager"
  homepage "https://invent.kde.org/system/dolphin-plugins"
  url "https://download.kde.org/stable/release-service/23.08.2/src/dolphin-plugins-23.08.2.tar.xz"
  sha256 "10ed409555472af476474892a255bebfea34d3581baffd020e252c38c87cb08e"
  license "GPL-2.0-or-later"

  depends_on "cmake" => :build
  depends_on "extra-cmake-modules" => :build
  depends_on "ninja" => :build
  depends_on "kde-mac/kde/dolphin"
  depends_on "kde-mac/kde/kf5-kcoreaddons"
  depends_on "kde-mac/kde/kf5-ki18n"
  depends_on "kde-mac/kde/kf5-kio"
  depends_on "kde-mac/kde/kf5-ktextwidgets"
  depends_on "kde-mac/kde/kf5-kxmlgui"
  depends_on "kde-mac/kde/kf5-solid"

  def install
    # The git/svn plugins are what put the coloured status badges on files and
    # fill the "Git" context submenu. Dolphin only carries the interface they
    # plug into (DolphinVcs); the plugins themselves ship in this package, so a
    # port without it has no version control support at all. They shell out to
    # the command line tools, so there is nothing here that cannot run on macOS.
    # hg is skipped: its plugin links KF5TextEditor (Kate's editor framework),
    # which this stack does not build, and CMake makes that dependency hard.
    system "cmake", "-S", ".", "-B", "build",
           "-DBUILD_QCH=OFF",
           "-DBUILD_TESTING=OFF",
           "-DBUILD_hg=OFF",
           "-DCMAKE_BUILD_TYPE=Release",
           "-DKDE_INSTALL_LIBDIR=lib",
           "-DKDE_INSTALL_PLUGINDIR=lib/qt5/plugins",
           "-DKDE_INSTALL_QTPLUGINDIR=lib/qt5/plugins",
           *std_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
  end

  test do
    # kcoreaddons_add_plugin(INSTALL_NAMESPACE "dolphin/vcs") lands in
    # lib/qt5/plugins/dolphin/vcs, next to dolphin/kcms - the directory
    # KPluginMetaData::findPlugins("dolphin/vcs") searches.
    assert_predicate lib/"qt5/plugins/dolphin/vcs/fileviewgitplugin.so", :exist?
  end
end
