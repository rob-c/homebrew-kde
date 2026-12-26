require_relative "../lib/cmake"

class Konsole < Formula
  desc "KDE's terminal emulator"
  homepage "https://konsole.kde.org/"
  url "https://download.kde.org/stable/release-service/23.08.2/src/konsole-23.08.2.tar.xz"
  sha256 "51c48851ea2d7dd6959cdeb4d2b26f3c5b502f6e84d92c24ada2b93a46d1e9a0"
  head "https://invent.kde.org/utilities/konsole.git", branch: "master"

  # Everything the two resources below are pulled from, so the URLs stay short.
  repo_url = "https://raw.githubusercontent.com/rob-c/homebrew-kde/1d8c431296f0a571ff926669b527edb2e511177a"

  # macOS: KWindowEffects::enableBlurBehind() has no backend here, so a profile
  # with "Blur background" ticked got a translucent window with nothing blurred,
  # and TerminalPainter threw the colour scheme's alpha away entirely. The patch
  # gives the window a real NSVisualEffectView and lets the alpha through, and
  # carries the native integration: clean macOS title-bar chrome with the KDE
  # toolbars hidden on first run, Dock menu, reopen handling, Reveal in Finder,
  # Command-based shortcuts, menu clean-up, and the app staying alive with no open
  # windows like Terminal.app.
  patch do
    url "#{repo_url}/patches/konsole-macos-vibrancy.patch"
    sha256 "7723bd1863160c8754a3597c1d1420ae6cdd224e4cb66949d1ec5a9b7fd07a84"
  end

  # Breeze with 85% opacity and blur switched on: the look Kubuntu ships and the
  # one iTerm2 users expect, ready to pick in Settings -> Edit Current Profile.
  resource "BreezeBlurred" do
    url "#{repo_url}/konsole-extra/BreezeBlurred.colorscheme"
    sha256 "a792124f5d10eca3abac9b7ce7c39fcdece134f36aa607276c82942efff9c480"
  end

  # iTerm2-style inline images. Konsole already speaks the OSC 1337 file protocol;
  # this is the sender, the same job iTerm2's imgcat does.
  resource "kde-imgcat" do
    url "#{repo_url}/konsole-extra/kde-imgcat"
    sha256 "672f9d48f28152fec4173bd181bae9c5153e56829ff6d8c65bbdd5c6e2adafc2"
  end

  depends_on "cmake" => [:build, :test]
  depends_on "extra-cmake-modules" => [:build, :test]
  depends_on "kde-mac/kde/kf5-kdoctools" => :build
  depends_on "ninja" => :build

  depends_on "kde-mac/kde/kde-platformtheme"
  depends_on "kde-mac/kde/kf5-breeze-icons"
  depends_on "kde-mac/kde/kf5-kinit"
  depends_on "kde-mac/kde/kf5-knewstuff"
  depends_on "kde-mac/kde/kf5-knotifyconfig"
  depends_on "kde-mac/kde/kf5-kparts"
  depends_on "kde-mac/kde/kf5-kpty"

  def install
    system "cmake", *kde_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
    prefix.install "build/install_manifest.txt"
    # Finder, the Dock and "open -a" hand a process almost no environment; the
    # helper writes the KDE one into the bundle and re-signs it.
    kde_write_app_environment "#{bin}/konsole.app",
                              identifier: "org.kde.konsole", name: "Konsole", version: version
    # Dolphin's F4 panel and the embedded terminal part both ask for
    # KPluginFactory::loadFactory(KPluginMetaData("konsolepart")). Konsole
    # installs that plugin at lib/qt5/plugins/konsolepart.so, which is *not* one
    # of the directories KPluginMetaData searches for parts, so without this
    # link Dolphin reports "Terminal cannot be shown because Konsole is not
    # installed" even though Konsole is installed.
    parts = lib/"qt5/plugins/kf5/parts"
    mkdir_p parts
    ln_sf lib/"qt5/plugins/konsolepart.so", parts/"konsolepart.so"

    (share/"konsole/MacOS.profile").write <<~PROFILE
      [General]
      Name=macOS
      Parent=FALLBACK/
      Command=#{ENV["SHELL"] || "/bin/zsh"} -l
      Environment=TERM=xterm-256color,COLORTERM=truecolor
      TerminalColumns=120
      TerminalRows=32
      LocalTabTitleFormat=%n : %d
      RemoteTabTitleFormat=%u : %H
      ShowTerminalSizeHint=false
      DimWhenInactive=true

      [Appearance]
      ColorScheme=BreezeBlurred
      Font=Menlo,13,-1,5,50,0,0,0,0,0
      AntiAliasFonts=true
      BoldIntense=true
      LineSpacing=0

      [Keyboard]
      KeyBindings=macos

      [Scrolling]
      HistoryMode=1
      HistorySize=50000
      ScrollBarPosition=1
      ReflowLines=true

      [Interaction Options]
      AutoCopySelectedText=false
      CtrlRequiredForDrag=false
      UnderlineFilesEnabled=true
      MouseWheelZoomEnabled=true

      [Terminal Features]
      BlinkingCursorEnabled=true
      BellMode=2
      UrlHintsModifiers=0
    PROFILE

    (share/"konsole").mkpath
    resource("BreezeBlurred").stage do
      (share/"konsole").install "BreezeBlurred.colorscheme"
    end
    resource("kde-imgcat").stage do
      bin.install "kde-imgcat"
    end

    # Konsole upstream ships data/konsolerc with "MenuBar=Disabled" and installs
    # it into KDE_INSTALL_CONFDIR, so every user on this platform got a terminal
    # with no menu bar at all - including the native macOS one. The system-wide
    # file here replaces it. A user's own ~/Library/Preferences/konsolerc still
    # wins where it sets the same key.
    #
    # It is belt and braces rather than the load-bearing fix: Qt5 on macOS builds
    # its config search path from ~/Library/Preferences and /Library/Preferences
    # and never reads XDG_CONFIG_DIRS, so a file here is usually invisible to the
    # app. The patched ProfileManager names MacOS.profile as the default on its
    # own, and KXmlGui is patched to keep the native menu bar, so both work with
    # no configuration file at all.
    # `etc` in a formula resolves to HOMEBREW_PREFIX/etc, and Homebrew refuses to
    # write there during install ("Will not overwrite ..."). Write into the keg and
    # let brew link it, which is what every other KDE application does.
    (prefix/"etc/xdg").mkpath
    # Upstream's cmake install just put data/konsolerc here, and Homebrew's
    # Pathname#write refuses to overwrite an existing file, so drop it first.
    rm_f prefix/"etc/xdg/konsolerc"
    (prefix/"etc/xdg/konsolerc").write <<~KONSOLERC
      [Desktop Entry]
      DefaultProfile=MacOS.profile

      [MainWindow]
      MenuBar=Enabled

    KONSOLERC
    # No [Shortcuts] section on purpose. KDE shortcut strings are Qt key names,
    # and Qt swaps the two modifiers on macOS: "Meta+T" here means Control+T,
    # not Command+T. The compiled-in defaults (src/Shortcut_p.h sets
    # ACCEL = Qt::CTRL on macOS, which Qt maps to Command) are already the
    # native bindings, so overriding them could only make things worse.

    # Konsole reads its icon theme from an icontheme.rcc next to its colour
    # schemes. Done inside the keg (instead of post_install, which recent
    # Homebrew runs in a context that fails to create it in the shared prefix)
    # so brew owns the link like any other file.
    # (test the prefix copy: the icon themes live in their own kegs)
    rcc = HOMEBREW_PREFIX/"share/icons/breeze/breeze-icons.rcc"
    ln_sf "../../../icons/breeze/breeze-icons.rcc", share/"konsole/icontheme.rcc" if rcc.exist?
  end

  def caveats
    <<~EOS
      You need to take some manual steps in order to make this formula work:
        "$(brew --repo kde-mac/kde)/tools/do-caveats.sh"
    EOS
  end

  test do
    assert_match "help", shell_output("#{bin}/konsole.app/Contents/MacOS/konsole --help")
  end
end
