class QcaQt5 < Formula
  desc "Qt Cryptographic Architecture, built against Qt 5"
  homepage "https://userbase.kde.org/QCA"
  url "https://download.kde.org/stable/qca/2.3.12/qca-2.3.12.tar.xz"
  sha256 "d4a2b3aa0272d73ea0c4cd2140960177fa34ddc2030e59a48ecfb80c757572c3"
  head "https://invent.kde.org/libraries/qca.git", branch: "master"

  depends_on "cmake" => [:build, :test]
  depends_on "ninja" => :build

  depends_on "ca-certificates"
  depends_on "openssl@4"
  depends_on "qt@5"

  # QCA_SUFFIX makes every installed file distinct from the Qt6 build in
  # homebrew/core (libqca-qt5.dylib / Qca-qt5 cmake config / qcatool-qt5),
  # so no conflicts_with is needed.

  def install
    args = std_cmake_args + %w[
      -G Ninja
      -B build
      -S .
      -D BUILD_WITH_QT6=OFF
      -D BUILD_TESTS=OFF
      -D BUILD_TOOLS=ON
      -D OSX_FRAMEWORK=ON
      -D QCA_INSTALL_IN_QT_PREFIX=OFF
      -D QCA_SUFFIX=qt5
    ]
    system "cmake", *args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
  end

  def test
    (testpath/"CMakeLists.txt").write("find_package(Qca-qt5 REQUIRED)")
    system "cmake", ".", "-Wno-dev"
  end
end
