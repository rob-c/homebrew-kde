require_relative "../lib/cmake"

class Kf5Kxmlgui < Formula
  desc "User configurable main windows"
  homepage "https://api.kde.org/frameworks/kxmlgui/html/index.html"
  url "https://download.kde.org/stable/frameworks/5.111/kxmlgui-5.111.0.tar.xz"
  sha256 "5592862de2db95f4767b50f1be7760cf6c8048996c942b25fb848479acc2e88d"
  head "https://invent.kde.org/frameworks/kxmlgui.git", branch: "master"

  depends_on "cmake" => [:build, :test]
  depends_on "extra-cmake-modules" => [:build, :test]
  depends_on "graphviz" => :build
  depends_on "ninja" => :build

  depends_on "kde-mac/kde/kf5-attica"
  depends_on "kde-mac/kde/kf5-kglobalaccel"
  depends_on "kde-mac/kde/kf5-ktextwidgets"
  depends_on "qt@5"

  # macOS: KMainWindow::saveMainWindowSettings() stores MenuBar=Disabled whenever
  # the QMenuBar widget is hidden, and with a native menu bar it always is - the
  # menu lives in the system menu bar, not in the window. Every KDE app therefore
  # recorded "no menu bar" on exit and hid the whole menu on the next start.
  # Report a native menu bar as enabled on save, and ignore a stale "Disabled" on
  # load.
  patch do
    url "https://raw.githubusercontent.com/rob-c/homebrew-kde/cbfd33ac16f5bfe9c12d7e84ddcb227cd0c96ec5/patches/kf5-kxmlgui-macos-native-menubar.patch"
    sha256 "40453a4e3993d378f1e8b0cca2b067c19c56c1fd9141b4ff544edceacf7fd298"
  end

  def install
    # https://bugs.kde.org/show_bug.cgi?id=446492
    system "cmake", "-D BUILD_QCH=OFF", *kde_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
    prefix.install "build/install_manifest.txt"
  end

  test do
    args = ["-Wno-dev"]

    qt_modules = %w[
      DBus
      Network
      PrintSupport
      Svg
      Widgets
      Xml
    ]

    qt_modules.each do |qt_module|
      args << "-DQt5#{qt_module}_DIR=#{Formula["qt@5"].opt_prefix}/lib/cmake/Qt5#{qt_module}"
    end

    (testpath/"CMakeLists.txt").write("find_package(KF5XmlGui REQUIRED)")
    system "cmake", ".", *args, *kde_cmake_args
  end
end
