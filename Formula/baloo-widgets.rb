require_relative "../lib/cmake"

class BalooWidgets < Formula
  desc "Widget library for Baloo, the file indexing and search framework"
  homepage "https://invent.kde.org/libraries/baloo-widgets"
  url "https://download.kde.org/stable/release-service/23.08.2/src/baloo-widgets-23.08.2.tar.xz"
  sha256 "68750f8132e9c46bdce66ee9e22c493ece650b387740c47ade4201615f1aa6b9"
  head "https://invent.kde.org/libraries/baloo-widgets.git", branch: "master"

  depends_on "cmake" => [:build, :test]
  depends_on "extra-cmake-modules" => [:build, :test]
  depends_on "ninja" => :build

  depends_on "kde-mac/kde/kf5-baloo"
  depends_on "kde-mac/kde/kf5-kconfig"
  depends_on "kde-mac/kde/kf5-kfilemetadata"
  depends_on "kde-mac/kde/kf5-kio"
  depends_on "kde-mac/kde/kf5-ki18n"
  depends_on "kde-mac/kde/kf5-kservice"
  depends_on "qt@5"

  def install
    system "cmake", *kde_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
    prefix.install "build/install_manifest.txt"
  end

  def test
    (testpath/"CMakeLists.txt").write("find_package(KF5BalooWidgets REQUIRED)")
    system "cmake", ".", "-Wno-dev"
  end
end
