/*
 * kdeplatformtheme — a minimal QPlatformTheme for KDE apps on macOS.
 *
 * plasma-integration does not build on macOS, and Qt5's cocoa theme hands
 * KDE apps a scrambled palette in macOS dark mode (white window text on a
 * white base, black button text on black buttons). This plugin replaces the
 * platform palette with the one resolved from kdeglobals through
 * KColorScheme::createApplicationPalette — exactly the mechanism Plasma
 * uses on Linux — and prefers the Breeze widget style.
 */
#include <qplatformtheme.h>
#include <qplatformthemeplugin.h>
#include <QDir>
#include <QIcon>
#include <QPalette>
#include <QStandardPaths>
#include <QStringList>
#include <KColorScheme>
#include <KConfigGroup>
#include <KSharedConfig>

namespace {

//! The icon theme the user picked in kdeglobals ([Icons] Theme).
QString kdeIconThemeName()
{
    const KConfigGroup icons = KSharedConfig::openConfig(QStringLiteral("kdeglobals"))->group(QStringLiteral("Icons"));
    return icons.readEntry(QStringLiteral("Theme"), QStringLiteral("breeze"));
}

//! Every icons/ directory of the KDE data locations, Homebrew prefix first.
QStringList kdeIconSearchPaths()
{
    // Build the list from the data roots instead of locating existing "icons"
    // directories, so it works on a fresh machine where nothing has been
    // symlinked into ~/Library/Application Support yet.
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

} // namespace

class KdePlatformTheme : public QPlatformTheme
{
public:
    KdePlatformTheme()
    {
        // Qt's own icon loader has to know about the KDE themes too: macOS cocoa
        // leaves QIcon::themeName() empty and QIcon::themeSearchPaths() at
        // ":/icons", so any QIcon::fromTheme() call returned a null icon and
        // widgets (Dolphin's file view among them) drew blank placeholders.
        QIcon::setThemeSearchPaths(kdeIconSearchPaths());
        QIcon::setThemeName(kdeIconThemeName());
    }
    ~KdePlatformTheme() override { delete m_palette; }

    QPalette *palette(Palette type = SystemPalette) const override
    {
        Q_UNUSED(type);
        if (!m_palette) {
            m_palette = new QPalette(
                KColorScheme::createApplicationPalette(
                    KSharedConfig::openConfig(QStringLiteral("kdeglobals"))));
        }
        return m_palette;
    }

    QStringList styleNames() const
    {
        // QApplication picks the first installed style from this list.
        return { QStringLiteral("Breeze"), QStringLiteral("Fusion") };
    }

    QVariant themeHint(ThemeHint hint) const override
    {
        switch (hint) {
        case StyleNames:
            return QVariant::fromValue(styleNames());
        case SystemIconThemeName:
            return kdeIconThemeName();
        case SystemIconFallbackThemeName:
            return QStringLiteral("hicolor");
        case IconThemeSearchPaths:
            return kdeIconSearchPaths();
        default:
            return QPlatformTheme::themeHint(hint);
        }
    }

private:
    mutable QPalette *m_palette = nullptr;
};

class KdePlatformThemePlugin : public QPlatformThemePlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "org.qt-project.Qt.QPA.QPlatformThemeFactoryInterface.5.1"
                       FILE "kdeplatformtheme.json")
public:
    QPlatformTheme *create(const QString &key, const QStringList &paramList) override
    {
        Q_UNUSED(paramList);
        if (key.compare(QLatin1String("kde"), Qt::CaseInsensitive) == 0) {
            return new KdePlatformTheme;
        }
        return nullptr;
    }
};

#include "kdeplatformtheme.moc"
