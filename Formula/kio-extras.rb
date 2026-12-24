require_relative "../lib/cmake"

class KioExtras < Formula
  desc "Additional components to increase the functionality of KIO"
  homepage "https://www.kde.org/applications/internet/"
  url "https://download.kde.org/stable/release-service/23.08.2/src/kio-extras-23.08.2.tar.xz"
  sha256 "2b98c6432587286dbf98eeacf03af3cadea267e60f21f7cf445a0c27e94fcc43"
  head "https://invent.kde.org/network/kio-extras.git", branch: "master"

  depends_on "cmake" => [:build, :test]
  depends_on "extra-cmake-modules" => [:build, :test]
  depends_on "gperf" => :build
  depends_on "kde-mac/kde/kf5-kdoctools" => :build
  depends_on "ninja" => :build

  depends_on "exiv2"
  depends_on "kde-mac/kde/kf5-kdnssd"
  depends_on "kde-mac/kde/kf5-kimageformats"
  depends_on "kde-mac/kde/kf5-kio"
  depends_on "kde-mac/kde/kf5-kpty"
  depends_on "kde-mac/kde/kf5-syntax-highlighting"
  depends_on "libmtp"
  depends_on "samba"  # libsmbclient for the smb:/ kioslave
  depends_on "kde-mac/kde/kdsoap"  # KDSoap for the smb:/ kioslave's bundled WS-Discovery client
  depends_on "openexr"

  # Requires x86_64 macOS
  depends_on "openslp" if OS.mac? && Hardware::CPU.intel?
  depends_on "taglib"

  patch do
    # Fix https://bugs.kde.org/show_bug.cgi?id=402335
    url "https://bugsfiles.kde.org/attachment.cgi?id=117165"
    sha256 "bce9033737ef90b038fa5521f0b9b5e192b8ae27a4fedc96eda76ac8f7943315"
  end

  # smb:/ on macOS: try one anonymous session before giving up (the stock
  # worker sends the local UNIX user name, which most servers reject), and turn
  # access-denied into the KDE credential dialog instead of a silent failure.
  patch do
    url "https://raw.githubusercontent.com/rob-c/homebrew-kde/main/patches/kio-extras-smb-auth.patch"
    sha256 "3ee8460947f665c7aad2df0d97f45583355eeab1d29109240fa467ca107af376"
  end

  # nfs:/ on macOS: honour the port in nfs://host:port/export instead of always
  # asking a local portmapper, probe port 111 first, bound each RPC call and
  # stop the NFSv2 fallback on a connection error (no more 22 s freeze).
  patch do
    url "https://raw.githubusercontent.com/rob-c/homebrew-kde/main/patches/kio-extras-nfs-port.patch"
    sha256 "4261b9d3e9ad79565470fbeee710b3d46e5f020cf26df98335d171f4290c024a"
  end

  def install
    # macOS has no libtirpc: SunRPC/XDR comes from the SDK + libSystem, so
    # force-enable the (otherwise optional) NFS worker gate on Apple.
    inreplace "CMakeLists.txt",
              "    find_package(TIRPC)",
              "    find_package(TIRPC)\n    if(APPLE)\n        # macOS ships SunRPC/XDR in libSystem + SDK headers; there is no libtirpc.\n        set(TIRPC_FOUND TRUE)\n        set(TIRPC_INCLUDE_DIRS \"\")\n        set(TIRPC_LIBRARIES \"\")\n    endif()"
    # ld64 (Apple linker) rejects GNU-ld's --as-needed; drop the shrink hack.
    inreplace "smb/kded/CMakeLists.txt",
              'target_link_options(smbnotifier PUBLIC "LINKER:--as-needed") # shrink to bare minimum we fork this a lot',
              "# --as-needed is GNU-ld only; ld64 rejects it."
    inreplace "smb/kded/CMakeLists.txt",
              'target_link_options(kded-smbwatcher PUBLIC "LINKER:--as-needed") # shrink to bare minimum we load this into kded',
              "# --as-needed is GNU-ld only; ld64 rejects it."
    system "cmake", *kde_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
    prefix.install "build/install_manifest.txt"

    # kio-extras adds a few MIME XML files and, as a side effect of its build,
    # runs update-mime-database inside its own keg. That produces a *stub*
    # database (a 148-byte mime.cache that knows a handful of types). Linking
    # the keg - especially `brew link --overwrite` - then replaces the real
    # prefix database with that stub, and from then on every Qt/KDE MIME lookup
    # returns an invalid type: file icons turn into blank pages, "Open With"
    # disappears, thumbnails stop. Drop the generated files so only the XML
    # packages are linked and the prefix database stays the shared-mime-info one.
    %w[aliases globs globs2 icons magic mime.cache subclasses treemagic types
       version XMLnamespaces generic-icons].each do |stub|
      rm_f prefix/"share/mime/#{stub}"
    end
  end

  def caveats
    <<~EOS
      You need to take some manual steps in order to make this formula work:
        "$(brew --repo kde-mac/kde)/tools/do-caveats.sh"
    EOS
  end

  test do
    (testpath/"CMakeLists.txt").write("find_package(KF5KioArchive REQUIRED)")
    system "cmake", ".", "-Wno-dev"
  end
end
