require_relative "../lib/cmake"

class Kf5Kdoctools < Formula
  desc "Create documentation from DocBook (KF5)"
  homepage "https://api.kde.org/frameworks/kdoctools/html/index.html"
  url "https://download.kde.org/stable/frameworks/5.111/kdoctools-5.111.0.tar.xz"
  sha256 "39a9126a8f4067afc02b4d9afdc6cfa5fe870843678428dd3a4f14e1d2104ebe"
  head "https://invent.kde.org/frameworks/kdoctools.git", branch: "master"

  depends_on "cmake" => [:build, :test]
  depends_on "extra-cmake-modules" => [:build, :test]
  depends_on "gettext" => :build
  depends_on "ninja" => :build

  depends_on "docbook"
  depends_on "docbook-xsl"
  depends_on "kde-mac/kde/kf5-karchive"
  depends_on "kde-mac/kde/kf5-ki18n"
  depends_on "libxml2"
  depends_on "libxslt"
  depends_on "qt@5"

  uses_from_macos "perl" => :build

  # Provides the KF5DocTools cmake config that KDE Gear 23.08 sources require;
  # the kdoctools formula in homebrew/core is KF6-only.

  def install
    system "cmake", *kde_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
    prefix.install "build/install_manifest.txt"
  end

  def test
    (testpath/"CMakeLists.txt").write("find_package(KF5DocTools REQUIRED)")
    system "cmake", ".", "-Wno-dev"
  end
end
