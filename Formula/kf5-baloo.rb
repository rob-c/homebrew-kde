require_relative "../lib/cmake"

class Kf5Baloo < Formula
  desc "File indexing and search framework, Baloo and BalooWidgets libraries"
  homepage "https://api.kde.org/frameworks/baloo/html/index.html"
  url "https://download.kde.org/stable/frameworks/5.111/baloo-5.111.0.tar.xz"
  sha256 "4f8cc972f7760cb3b95ec7358b82555ef96e5fbd12b646250a98cc3685e0f811"
  head "https://invent.kde.org/frameworks/baloo.git", branch: "master"

  depends_on "cmake" => [:build, :test]
  depends_on "extra-cmake-modules" => [:build, :test]
  depends_on "ninja" => :build

  depends_on "lmdb"
  depends_on "qt@5"
  depends_on "kde-mac/kde/kf5-kconfig"
  depends_on "kde-mac/kde/kf5-kcoreaddons"
  depends_on "kde-mac/kde/kf5-kcrash"
  depends_on "kde-mac/kde/kf5-kdbusaddons"
  depends_on "kde-mac/kde/kf5-kfilemetadata"
  depends_on "kde-mac/kde/kf5-kidletime"
  depends_on "kde-mac/kde/kf5-kio"
  depends_on "kde-mac/kde/kf5-ki18n"
  depends_on "kde-mac/kde/kf5-solid"

  # macOS: upstream gates the file-indexer daemon, the baloosearch/tags/
  # timeline KIO workers and the CLI tools behind a Linux inotify check.
  # This patch builds all of them on macOS, implementing the KInotify
  # interface on top of FSEvents (recursive, file-level notifications).
  patch :DATA

  def install
    system "cmake", *kde_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
    prefix.install "build/install_manifest.txt"
  end

  def test
    (testpath/"CMakeLists.txt").write("find_package(KF5Baloo REQUIRED)")
    system "cmake", ".", "-Wno-dev"
  end
end

__END__
diff -ruN a/src/CMakeLists.txt b/src/CMakeLists.txt
--- a/src/CMakeLists.txt
+++ b/src/CMakeLists.txt
@@ -3,7 +3,7 @@
 add_subdirectory(codecs)
 add_subdirectory(qml)
 
-if (BUILD_KINOTIFY)
+if (BUILD_KINOTIFY OR APPLE)
     add_subdirectory(file)
     add_subdirectory(kioworkers)
     add_subdirectory(tools)
diff -ruN a/src/file/CMakeLists.txt b/src/file/CMakeLists.txt
--- a/src/file/CMakeLists.txt
+++ b/src/file/CMakeLists.txt
@@ -1,6 +1,14 @@
-include_directories(${Inotify_INCLUDE_DIRS})
+if (Inotify_FOUND)
+    include_directories(${Inotify_INCLUDE_DIRS})
+endif()
 add_definitions(-DTRANSLATION_DOMAIN=\"baloo_file5\")
 
+if (APPLE)
+    set(KINOTIFY_SRC kinotify_apple.cpp)
+else()
+    set(KINOTIFY_SRC kinotify.cpp)
+endif()
+
 set(file_static_lib_SRCS
     # File Indexer
     mainhub.cpp
@@ -39,7 +47,7 @@
     metadatamover.cpp
     org.kde.BalooWatcherApplication.xml
     pendingfile.cpp
-    kinotify.cpp
+    ${KINOTIFY_SRC}
 
     propertydata.cpp
 )
@@ -63,8 +71,12 @@
     KF5::Crash
     KF5::ConfigCore
     KF5::BalooEngine
-    ${Inotify_LIBRARIES}
+    $<$<BOOL:${Inotify_FOUND}>:${Inotify_LIBRARIES}>
 )
+
+if (APPLE)
+    target_link_libraries(baloofilecommon "-framework CoreServices")
+endif()
 
 set(file_SRCS
     main.cpp
diff -ruN a/src/file/kinotify_apple.cpp b/src/file/kinotify_apple.cpp
--- a/src/file/kinotify_apple.cpp
+++ b/src/file/kinotify_apple.cpp
@@ -0,0 +1,271 @@
+/*
+    SPDX-FileCopyrightText: 2026 rcurrie <rcurrie@localhost>
+    SPDX-License-Identifier: LGPL-2.0-or-later
+
+    macOS backend for the KInotify interface used by Baloo's FileWatch.
+
+    Instead of inotify this uses the FSEvents API with file-level
+    notifications, which is natively recursive and reports directory
+    state per event. Signal semantics map onto the inotify-based
+    original as follows:
+
+      - created(dir/file)      <- kFSEventStreamEventFlagItemCreated
+      - deleted(dir/file)      <- kFSEventStreamEventFlagItemRemoved
+      - modified + closedWrite <- kFSEventStreamEventFlagItemModified
+      - attributeChanged       <- kFSEventStreamEventFlagItemXattrMod /
+                                  ItemInodeMetaMod
+      - moved                  <- never emitted; renames arrive without the
+                                  old name, so they are reported as a
+                                  create of the new path (the stale entry
+                                  at the old path is dropped when the
+                                  scheduler next walks the parent).
+
+    The watch-user-limit and unmounted signals are never emitted; FSEvents
+    has no such limits.
+*/
+
+#include "kinotify.h"
+#include "fileindexerconfig.h"
+
+#include <QDir>
+#include <QFileInfo>
+#include <QHash>
+#include <QTimer>
+
+#include <CoreServices/CoreServices.h>
+
+// The create flag was renamed from FileNotifications (pre-macOS 13 SDKs)
+// to FileEvents; both are 0x10.
+#ifndef kFSEventStreamCreateFlagFileNotifications
+#define kFSEventStreamCreateFlagFileNotifications kFSEventStreamCreateFlagFileEvents
+#endif
+
+using namespace Baloo;
+
+class KInotify::Private
+{
+public:
+    explicit Private(KInotify* qq)
+        : q(qq)
+    {
+    }
+
+    ~Private()
+    {
+        for (auto it = streams.begin(); it != streams.end(); ++it) {
+            FSEventStreamStop(it.value());
+            FSEventStreamInvalidate(it.value());
+            FSEventStreamRelease(it.value());
+        }
+    }
+
+    bool _k_addWatches()
+    {
+        return false;
+    }
+
+    static void fseventsCallback(ConstFSEventStreamRef,
+                                 void* clientInfo,
+                                 size_t numEvents,
+                                 void* eventPaths,
+                                 const FSEventStreamEventFlags eventFlags[],
+                                 const FSEventStreamEventId[])
+    {
+        auto* d = static_cast<Private*>(clientInfo);
+
+        char** paths = static_cast<char**>(eventPaths);
+        for (size_t i = 0; i < numEvents; ++i) {
+            QString path = QString::fromUtf8(paths[i]);
+            while (path.length() > 1 && path.endsWith(QLatin1Char('/'))) {
+                path.chop(1);
+            }
+            if (path.isEmpty()) {
+                continue;
+            }
+
+            const FSEventStreamEventFlags f = eventFlags[i];
+            const bool isDir = f & kFSEventStreamEventFlagItemIsDir;
+
+            if (f & kFSEventStreamEventFlagItemRenamed) {
+                // FSEvents reports the destination only. If it exists the
+                // item was moved/renamed TO this path, otherwise it was
+                // moved away from under this path.
+                if (QFileInfo::exists(path)) {
+                    Q_EMIT d->q->created(path, isDir || QFileInfo(path).isDir());
+                } else {
+                    Q_EMIT d->q->deleted(path, isDir);
+                }
+            } else if (f & kFSEventStreamEventFlagItemRemoved) {
+                Q_EMIT d->q->deleted(path, isDir);
+            } else if (f & kFSEventStreamEventFlagItemCreated) {
+                Q_EMIT d->q->created(path, isDir || QFileInfo(path).isDir());
+            } else {
+                // any other flag combination on an existing item
+                if (f & (kFSEventStreamEventFlagItemModified
+                         | kFSEventStreamEventFlagItemInodeMetaMod
+                         | kFSEventStreamEventFlagItemXattrMod
+                         | kFSEventStreamEventFlagItemChangeOwner)) {
+                    Q_EMIT d->q->modified(path);
+                    Q_EMIT d->q->closedWrite(path);
+                }
+                if (f & (kFSEventStreamEventFlagItemXattrMod
+                         | kFSEventStreamEventFlagItemInodeMetaMod
+                         | kFSEventStreamEventFlagItemChangeOwner)) {
+                    Q_EMIT d->q->attributeChanged(path);
+                }
+            }
+        }
+    }
+
+    bool addWatch(const QString& path)
+    {
+        const QString canonical = QDir(path).canonicalPath();
+        if (canonical.isEmpty() || streams.contains(canonical)) {
+            return streams.contains(canonical);
+        }
+
+        CFStringRef cfPath = CFStringCreateWithCharacters(nullptr,
+            reinterpret_cast<const UniChar*>(path.utf16()), path.length());
+        CFArrayRef pathsToWatch = CFArrayCreate(nullptr,
+            reinterpret_cast<const void**>(&cfPath), 1, &kCFTypeArrayCallBacks);
+
+        FSEventStreamContext ctx;
+        ctx.version = 0;
+        ctx.info = this;
+        ctx.retain = nullptr;
+        ctx.release = nullptr;
+        ctx.copyDescription = nullptr;
+
+        // 1.0s latency keeps the cost of chatty builds reasonable while
+        // still reporting changes promptly enough for the indexer.
+        constexpr CFAbsoluteTime latency = 1.0;
+        FSEventStreamRef stream = FSEventStreamCreate(
+            kCFAllocatorDefault,
+            &Private::fseventsCallback,
+            &ctx,
+            pathsToWatch,
+            kFSEventStreamEventIdSinceNow,
+            latency,
+            kFSEventStreamCreateFlagFileNotifications
+                | kFSEventStreamCreateFlagWatchRoot);
+
+        CFRelease(pathsToWatch);
+        CFRelease(cfPath);
+
+        if (!stream) {
+            return false;
+        }
+
+        // The stream must be scheduled from the thread that runs the Qt
+        // event loop; addWatch() is invoked from that thread.
+        FSEventStreamScheduleWithRunLoop(stream, CFRunLoopGetMain(), kCFRunLoopDefaultMode);
+        if (!FSEventStreamStart(stream)) {
+            FSEventStreamInvalidate(stream);
+            FSEventStreamRelease(stream);
+            return false;
+        }
+
+        streams.insert(canonical, stream);
+
+        // KInotify emits installedWatches() once recursive watch
+        // installation completes; FileIndexScheduler uses it as the cue to
+        // start (re)indexing. A queued emission matches that contract.
+        QTimer::singleShot(0, q, [this]() {
+            Q_EMIT q->installedWatches();
+        });
+        return true;
+    }
+
+    bool removeWatch(const QString& path)
+    {
+        const QString canonical = QDir(path).canonicalPath();
+        if (canonical.isEmpty()) {
+            // the folder may already be gone; fall back to a linear scan
+            for (auto it = streams.begin(); it != streams.end(); ++it) {
+                if (it.key() == QDir::cleanPath(path)) {
+                    FSEventStreamStop(it.value());
+                    FSEventStreamInvalidate(it.value());
+                    FSEventStreamRelease(it.value());
+                    streams.erase(it);
+                    return true;
+                }
+            }
+            return false;
+        }
+        auto it = streams.find(canonical);
+        if (it == streams.end()) {
+            return false;
+        }
+        FSEventStreamStop(it.value());
+        FSEventStreamInvalidate(it.value());
+        FSEventStreamRelease(it.value());
+        streams.erase(it);
+        return true;
+    }
+
+    bool watchingPath(const QString& path) const
+    {
+        return streams.contains(QDir(path).canonicalPath());
+    }
+
+    QHash<QString, FSEventStreamRef> streams;
+    KInotify* q;
+};
+
+KInotify::KInotify(FileIndexerConfig* config, QObject* parent)
+    : QObject(parent)
+    , d(new Private(this))
+{
+    Q_UNUSED(config)
+}
+
+KInotify::~KInotify()
+{
+    delete d;
+}
+
+bool KInotify::available() const
+{
+    return true;
+}
+
+bool KInotify::watchingPath(const QString& path) const
+{
+    return d->watchingPath(path);
+}
+
+void KInotify::resetUserLimit()
+{
+    // FSEvents has no watch limit; nothing to do.
+}
+
+bool KInotify::addWatch(const QString& path, WatchEvents modes, WatchFlags flags)
+{
+    Q_UNUSED(modes)
+    Q_UNUSED(flags)
+    return d->addWatch(path);
+}
+
+bool KInotify::removeWatch(const QString& path)
+{
+    return d->removeWatch(path);
+}
+
+void KInotify::slotEvent(int)
+{
+    // only relevant for the inotify backend
+}
+
+void KInotify::slotClearCookies()
+{
+    // only relevant for the inotify backend
+}
+
+void KInotify::handleDirCreated(const QString& path)
+{
+    Q_UNUSED(path)
+    // FSEvents streams are already recursive; new subdirectories are
+    // covered by the root watch.
+}
+
+#include "moc_kinotify.cpp"
