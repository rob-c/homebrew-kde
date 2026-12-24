/*
 * kdestyle — a QProxyStyle that gives KDE apps the kdeglobals palette while
 * leaving the macOS cocoa platform theme in charge.
 *
 * Why this exists instead of the QPlatformTheme plugin next door: a custom
 * QPlatformTheme replaces the cocoa theme, and the cocoa theme is the only
 * thing that can create a native NSMenuBar (QPlatformTheme::createPlatformMenuBar)
 * and the native NSOpenPanel/NSSavePanel helpers. KDE apps on macOS must keep
 * the cocoa theme to keep native menus and native file dialogs.
 *
 * A style plugin is the remaining supported hook for the palette:
 * QApplication::basePalette() resolves the cocoa palette over the style palette,
 * which is why Breeze alone leaves the chrome macOS-coloured. Calling
 * QApplication::setPalette() from QStyle::polish(QApplication*) marks the palette
 * as set by the application, so the cocoa palette no longer overrides it — the
 * app then uses exactly what KColorScheme::createApplicationPalette() derives
 * from kdeglobals, the same call Plasma uses, which is what makes
 * `kde-appearance-sync --scheme Oxygen` (and every [Colors:*] group in
 * kdeglobals) work.
 *
 * The drawing itself is delegated to Breeze when it is installed, so widgets
 * still look like Dolphin on Kubuntu; Fusion is the fallback.
 */
#include <QApplication>
#include <QDebug>
#include <QDir>
#include <QIcon>
#include <QPalette>
#include <QProxyStyle>
#include <QStandardPaths>
#include <QStringList>
#include <QTimer>
#include <QStyleFactory>
#include <QStylePlugin>
#include <QWidget>
#include <KColorScheme>
#include <KConfigGroup>
#include <KSharedConfig>

namespace {

QString kdeglobalsPath()
{
    return QStringLiteral("kdeglobals");
}

//! The palette KColorScheme derives from the [Colors:*] groups of kdeglobals.
QPalette kdeGlobalsPalette()
{
    return KColorScheme::createApplicationPalette(KSharedConfig::openConfig(kdeglobalsPath()));
}

//! [Icons] Theme from kdeglobals, the theme KIconLoader would resolve.
QString kdeIconThemeName()
{
    const KConfigGroup icons = KSharedConfig::openConfig(kdeglobalsPath())->group(QStringLiteral("Icons"));
    return icons.readEntry(QStringLiteral("Theme"), QStringLiteral("breeze"));
}

//! Every icons/ directory of the KDE data locations, Homebrew prefix first.
QStringList kdeIconSearchPaths()
{
    QStringList paths;
    const QStringList roots = QStandardPaths::standardLocations(QStandardPaths::GenericDataLocation);
    for (const QString &root : roots) {
        const QString icons = root + QStringLiteral("/icons");
        if (QDir(icons).exists() && !paths.contains(icons)) {
            paths << icons;
        }
    }
    // Qt on macOS reports exactly one GenericDataLocation (the user's Library),
    // so the Homebrew prefixes have to be added by hand.
    for (const QString &prefix : {QStringLiteral("/opt/homebrew"), QStringLiteral("/usr/local")}) {
        const QString icons = prefix + QStringLiteral("/share/icons");
        if (QDir(icons).exists() && !paths.contains(icons)) {
            paths << icons;
        }
    }
    return paths;
}

//! The style to draw with: Breeze when it is installed, Fusion otherwise.
QString baseStyleKey()
{
    const QStringList keys = QStyleFactory::keys();
    for (const QString &key : keys) {
        if (key.compare(QLatin1String("Breeze"), Qt::CaseInsensitive) == 0
            || key.compare(QLatin1String("breeze"), Qt::CaseInsensitive) == 0) {
            return key;
        }
    }
    return QStringLiteral("Fusion");
}

} // namespace

class KdeStyle : public QProxyStyle
{
    Q_OBJECT
public:
    KdeStyle()
        : QProxyStyle(baseStyleKey())
    {
        // Qt's own icon lookup has to know about the KDE themes: the cocoa
        // platform theme leaves QIcon::themeName() empty and the search paths at
        // ":/icons", so QIcon::fromTheme() returns null icons and KIO draws
        // blank file icons (Dolphin's views, Konsole's tabs).
        QIcon::setThemeSearchPaths(kdeIconSearchPaths());
        QIcon::setThemeName(kdeIconThemeName());
    }

    //! Runs from QApplication::setStyle(): a palette set here counts as set by
    //! the application, so QApplicationPrivate::basePalette() keeps it instead of
    //! resolving the cocoa system palette over it.
    void polish(QApplication *app) override
    {
        QProxyStyle::polish(app);

        const QPalette palette = kdeGlobalsPalette();
        app->setPalette(palette);

        // QApplicationPrivate::initializeWidgetPalettesFromTheme() installs a
        // per-class palette straight from the platform theme for the widget
        // classes below. On macOS that is the cocoa system palette, so in dark
        // mode those widgets keep white text on whatever background the KDE
        // colour scheme paints - the white-on-white failure. Overriding the same
        // class palettes with the kdeglobals palette keeps Qt's own widgets in
        // step with the KDE scheme while the cocoa theme still owns the menus.
        static const char *const themedClasses[] = {
            "QToolButton", "QAbstractButton", "QCheckBox", "QRadioButton",
            "QHeaderView", "QAbstractItemView", "QMessageBoxLabel", "QTabBar",
            "QLabel", "QGroupBox", "QMenu", "QMenuBar", "QTextEdit",
            "QTextControl", "QLineEdit",
        };
        for (const char *className : themedClasses) {
            app->setPalette(palette, className);
        }

        // Qt rebuilds the per-class palettes from the platform theme while the
        // QApplication constructor is still running, i.e. after this call. Repeat
        // the assignment on the first event-loop turn, when the platform theme
        // has finished installing its own.
        QTimer::singleShot(0, app, [palette]() {
            static const char *const themed[] = {
                "QToolButton", "QAbstractButton", "QCheckBox", "QRadioButton",
                "QHeaderView", "QAbstractItemView", "QMessageBoxLabel", "QTabBar",
                "QLabel", "QGroupBox", "QMenu", "QMenuBar", "QTextEdit",
                "QTextControl", "QLineEdit",
            };
            QApplication::setPalette(palette);
            for (const char *className : themed) {
                QApplication::setPalette(palette, className);
            }
        });
    }

    //! Debug aid: KDESTYLE_DEBUG=1 prints the palette every widget is polished
    //! with, which is how a palette that still comes from the cocoa theme shows
    //! up (the class name is the interesting part).
    void polish(QWidget *widget) override
    {
        QProxyStyle::polish(widget);
        if (qEnvironmentVariableIsSet("KDESTYLE_DEBUG")) {
            const QPalette p = widget->palette();
            qInfo("kdestyle polish %-28s text %s wintext %s base %s resolve %d",
                  widget->metaObject()->className(),
                  qPrintable(p.color(QPalette::Text).name()),
                  qPrintable(p.color(QPalette::WindowText).name()),
                  qPrintable(p.color(QPalette::Base).name()),
                  int(p.resolve()));
        }
    }

    QPalette standardPalette() const override
    {
        return kdeGlobalsPalette();
    }
};

class KdeStylePlugin : public QStylePlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "org.qt-project.Qt.QStyleFactoryInterface" FILE "kdestyle.json")
public:
    QStyle *create(const QString &key) override
    {
        if (key.compare(QLatin1String("kdestyle"), Qt::CaseInsensitive) == 0
            || key.compare(QLatin1String("kde"), Qt::CaseInsensitive) == 0) {
            return new KdeStyle;
        }
        return nullptr;
    }
};

#include "kdestyle.moc"
