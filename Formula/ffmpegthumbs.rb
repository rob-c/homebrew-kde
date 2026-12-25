class Ffmpegthumbs < Formula
  desc "Video thumbnail generator for KDE file managers"
  homepage "https://invent.kde.org/multimedia/ffmpegthumbs"
  url "https://download.kde.org/stable/release-service/23.08.2/src/ffmpegthumbs-23.08.2.tar.xz"
  sha256 "fec345266151ecd428d8001e9e6eb7ddf199c2da8448e5f0542bf59a6f307cff"
  license "GPL-2.0-or-later"

  # Two things are wrong with ffmpegthumbs 23.08.2 on this stack:
  #
  # 1. The bundled ffmpegthumbnailer was written against the FFmpeg 5 API.
  #    Homebrew's ffmpeg 9 removed avcodec_close(), AVFrame::key_frame,
  #    AVFrame::interlaced_frame and AVStream::side_data, so the plugin does not
  #    compile at all. The patch teaches it the FFmpeg 6/8 replacements while
  #    keeping the old code available behind version guards.
  # 2. Its KPlugin metadata lists 21 MIME types and no video wildcard. KIO's
  #    PreviewJob resolves the MIME type of the item it is asked to preview and
  #    looks for an exact plugin entry first, so a plain H.264 .mp4 matched
  #    nothing and Dolphin showed a blank icon even with a healthy plugin. The
  #    patch lists every concrete video/* type QMimeDatabase knows plus video/*.
  patch do
    url "https://raw.githubusercontent.com/rob-c/homebrew-kde/b86453062a121eb309e2ade2458023c068eb63a1/patches/ffmpegthumbs-ffmpeg8-and-mimetypes.patch"
    sha256 "7b212f42418f508227759696bca00693e48eff786822d97a10d3a5d446814f13"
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
