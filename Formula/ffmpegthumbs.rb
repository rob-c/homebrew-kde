class Ffmpegthumbs < Formula
  desc "Video thumbnail generator for KDE file managers"
  homepage "https://invent.kde.org/multimedia/ffmpegthumbs"
  url "https://download.kde.org/stable/release-service/23.08.2/src/ffmpegthumbs-23.08.2.tar.xz"
  sha256 "fec345266151ecd428d8001e9e6eb7ddf199c2da8448e5f0542bf59a6f307cff"
  license "GPL-2.0-or-later"

  # ffmpegthumbs 23.08.2 bundles ffmpegthumbnailer written against the FFmpeg 5
  # API. Homebrew's ffmpeg 9 removed avcodec_close(), AVFrame::key_frame,
  # AVFrame::interlaced_frame and AVStream::side_data, so the plugin does not
  # compile at all. The patch teaches it the FFmpeg 6/8 replacements while
  # keeping the old code available behind version guards.
  patch do
    url "https://raw.githubusercontent.com/rob-c/homebrew-kde/fd93ff971eca4e56b535a335d57d5356e7056b66/patches/ffmpegthumbs-ffmpeg8-api.patch"
    sha256 "25f6fa0ac8c7eb8bc6b5704c0b5bd296df0dd99b5a94ca90d7b617b49e552fad"
  end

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
           "-DKDE_INSTALL_LIBDIR=lib",
           "-DKDE_INSTALL_PLUGINDIR=lib/qt5/plugins",
           "-DKDE_INSTALL_QTPLUGINDIR=lib/qt5/plugins",
           *std_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
  end

  test do
    # The plugin is a KF5-style plugin: it installs below the kf5/ plugin root,
    # not directly in lib/qt5/plugins/thumbcreator.
    assert_predicate lib/"qt5/plugins/kf5/thumbcreator/ffmpegthumbs.so", :exist?
  end
end
