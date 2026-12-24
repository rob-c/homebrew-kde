cmake_minimum_required(VERSION 3.16)
project(kdeplatformtheme VERSION 1.1.0)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_AUTOMOC ON)
find_package(Qt5 5.15 REQUIRED COMPONENTS Gui Widgets)
find_package(KF5ConfigWidgets 5.111 REQUIRED)

# The platform theme plugin: palette + icon theme through QPlatformTheme.
# NOTE: loading it replaces the cocoa theme, which takes the native NSMenuBar
# and the native file dialogs away. It is kept for apps that cannot use the
# style plugin, but the supported configuration on macOS is kdestyle.
add_library(kdeplatformtheme MODULE kdeplatformtheme.cpp)
target_include_directories(kdeplatformtheme PRIVATE "${Qt5Gui_DIR}/../../../include/QtGui/5.15.19/QtGui/qpa")
target_link_libraries(kdeplatformtheme PRIVATE Qt5::Gui Qt5::Widgets KF5::ConfigWidgets)
set_target_properties(kdeplatformtheme PROPERTIES PREFIX "" MACOSX_BUNDLE FALSE)
install(TARGETS kdeplatformtheme DESTINATION lib/qt5/plugins/platformthemes)

# The style plugin: kdeglobals palette + Qt icon theme, with the cocoa platform
# theme (native menu bar, native open/save panels) left in place.
add_library(kdestyle MODULE kdestyle.cpp)
target_link_libraries(kdestyle PRIVATE Qt5::Gui Qt5::Widgets KF5::ConfigWidgets)
set_target_properties(kdestyle PROPERTIES PREFIX "" MACOSX_BUNDLE FALSE)
install(TARGETS kdestyle DESTINATION lib/qt5/plugins/styles)

# Colour schemes that ship with the theme: Oxygen and Oxygen Dark are the
# KDE 4 / early Plasma 5 palettes the Oxygen icon set was drawn for.
install(FILES share/color-schemes/Oxygen.colors share/color-schemes/OxygenDark.colors
        DESTINATION share/color-schemes)
