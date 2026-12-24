require_relative "../lib/cmake"

class Kf5BreezeIcons < Formula
  desc "Breeze icon themes"
  homepage "https://api.kde.org/frameworks/breeze-icons/html/index.html"
  url "https://download.kde.org/stable/frameworks/5.111/breeze-icons-5.111.0.tar.xz"
  sha256 "4c570e4c5f75a30f911db6fe5d907dfb58a02d2afbd160d81b51bfc8dc5b3aef"
  head "https://invent.kde.org/frameworks/breeze-icons.git", branch: "master"

  depends_on "cmake" => [:build, :test]
  depends_on "extra-cmake-modules" => [:build, :test]
  depends_on "ninja" => :build

  depends_on "qt@5"

  def install
    # rob-c: the upstream tap built this with -DBINARY_ICONS_RESOURCE=TRUE and
    # -DSKIP_INSTALL_ICONS=TRUE, which installs a single breeze-icons.rcc and no
    # theme directory at all. KF5's KIconLoader does not register a loose .rcc,
    # so on macOS every KDE application fell back to generic page icons while
    # the formula's own `test` block asserted an index.theme that never existed.
    # Install the themes as real files instead; that is what KIconLoader and
    # Qt's QIcon::fromTheme need.
    system "cmake", *kde_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
    prefix.install "build/install_manifest.txt"
  end

  def caveats
    <<~EOS
      You need to take some manual steps in order to make this formula work:
        "$(brew --repo kde-mac/kde)/tools/do-caveats.sh"
    EOS
  end

  test do
    assert_predicate share/"icons/breeze/index.theme", :exist?
    assert_predicate share/"icons/breeze-dark/index.theme", :exist?
  end
end
