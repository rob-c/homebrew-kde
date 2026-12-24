class Ffmpegthumbs < Formula
  desc "Video thumbnail generator for KDE file managers"
  homepage "https://invent.kde.org/multimedia/ffmpegthumbs"
  url "https://download.kde.org/stable/release-service/23.08.2/src/ffmpegthumbs-23.08.2.tar.xz"
  sha256 "fec345266151ecd428d8001e9e6eb7ddf199c2da8448e5f0542bf59a6f307cff"
  license "GPL-2.0-or-later"

  depends_on "cmake" => :build
  depends_on "extra-cmake-modules" => :build
  depends_on "ninja" => :build
  depends_on "ffmpeg"
  depends_on "kde-mac/kde/kf5-kconfig"
  depends_on "kde-mac/kde/kf5-kio"

  def install
    # Dolphin asks the thumbcreator plugins for previews of anything it cannot
    # decode itself. The ImageMagick-based creators come from kio-extras; video
    # frames come from here, and nothing else in the KDE stack provides them, so
    # without this formula every .mp4/.mov/.mkv in Dolphin shows a blank icon.
    system "cmake", "-S", ".", "-B", "build",
           "-DBUILD_QCH=OFF",
           "-DBUILD_TESTING=OFF",
           "-DCMAKE_BUILD_TYPE=Release",
           *std_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
  end

  test do
    assert_predicate lib/"qt5/plugins/thumbcreator/ffmpegthumbnail.so", :exist?
  end
end
