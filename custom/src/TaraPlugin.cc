#include "TaraPlugin.h"
#include "TaraOptions.h"
#include "QGCApplication.h"
#include "QGCPalette.h"
#include "SettingsManager.h"
#include "AppMessages.h"
#include "QmlComponentInfo.h"
#include "VideoSettings.h"

#include "SiYi/SiYi.h"
#include "SiYi/SiYiCamera.h"
#include "SiYi/SiYiTransmitter.h"

#include <QtQml>
#include <QQmlEngine>
#include <QQmlApplicationEngine>

QGC_LOGGING_CATEGORY(TaraLog, "TaraLog")

// ─────────────────────────────────────────────────────────────────────────────
// Construction
// ─────────────────────────────────────────────────────────────────────────────

TaraPlugin::TaraPlugin(QGCApplication* app, QGCToolbox* toolbox)
    : QGCCorePlugin(app, toolbox)
{
    _options = new TaraOptions(this, this);
    _showAdvancedUI = false;

    static const char* kRefOnly = "SiYi types are reference-only";
    qmlRegisterSingletonType<SiYi>("SiYi.Object", 1, 0, "SiYi",
        [](QQmlEngine*, QJSEngine*) -> QObject* { return SiYi::instance(); });
    qmlRegisterUncreatableType<SiYiCamera>("SiYi.Object", 1, 0, "SiYiCamera", kRefOnly);
    qmlRegisterUncreatableType<SiYiTransmitter>("SiYi.Object", 1, 0, "SiYiTransmitter", kRefOnly);
}

TaraPlugin::~TaraPlugin()
{
}

// ─────────────────────────────────────────────────────────────────────────────
// Toolbox
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// Branding
// ─────────────────────────────────────────────────────────────────────────────

QString TaraPlugin::brandImageIndoor() const
{
    // Dark theme — white/light logo on dark background
    return QStringLiteral("qrc:/Tara/TaraLogoFull");
}

QString TaraPlugin::brandImageOutdoor() const
{
    // Light/satellite theme — dark logo on light background
    return QStringLiteral("qrc:/Tara/TaraLogoFull");
}

// ─────────────────────────────────────────────────────────────────────────────
// Root window
// ─────────────────────────────────────────────────────────────────────────────

void TaraPlugin::createRootWindow(QQmlApplicationEngine* qmlEngine)
{
    qmlEngine->load(QUrl(QStringLiteral("qrc:/qml/TaraMainRootWindow.qml")));
}

// ─────────────────────────────────────────────────────────────────────────────
// Options
// ─────────────────────────────────────────────────────────────────────────────

QGCOptions* TaraPlugin::options()
{
    return _options;
}

// ─────────────────────────────────────────────────────────────────────────────
// Settings pages — operator-facing only
// ─────────────────────────────────────────────────────────────────────────────

void TaraPlugin::_addSettingsEntry(const QString& title,
                                    const char*    qmlFile,
                                    const char*    iconFile)
{
    _taraSettingsList.append(QVariant::fromValue(
        new QmlComponentInfo(
            title,
            QUrl::fromUserInput(qmlFile),
            iconFile ? QUrl::fromUserInput(iconFile) : QUrl(),
            this)));
}

QVariantList& TaraPlugin::settingsPages()
{
    if (_taraSettingsList.isEmpty()) {
        // Operator-facing pages — language a commercial pilot understands
        _addSettingsEntry(tr("General"),      "qrc:/qml/GeneralSettings.qml",   "qrc:/res/gear-white.svg");
        _addSettingsEntry(tr("Connections"),  "qrc:/qml/LinkSettings.qml",      "qrc:/res/waves.svg");
        _addSettingsEntry(tr("Maps"),         "qrc:/qml/OfflineMap.qml",        "qrc:/res/waves.svg");

        // Advanced / developer pages — hidden unless Advanced UI enabled
        if (_showAdvancedUI) {
            _addSettingsEntry(tr("Diagnostics"), "qrc:/qml/MavlinkSettings.qml",   "qrc:/res/waves.svg");
            _addSettingsEntry(tr("Console"),     "qrc:/qml/QGroundControl/Controls/AppMessages.qml");
#if defined(QT_DEBUG)
            _addSettingsEntry(tr("Mock Link"),   "qrc:/qml/MockLink.qml");
            _addSettingsEntry(tr("Debug"),       "qrc:/qml/DebugWindow.qml");
#endif
        }
    }
    return _taraSettingsList;
}

// ─────────────────────────────────────────────────────────────────────────────
// Settings visibility
// ─────────────────────────────────────────────────────────────────────────────

bool TaraPlugin::overrideSettingsGroupVisibility(QString name)
{
    // Hide developer and simulation groups from operator UI
    static const QStringList hiddenGroups = {
        QStringLiteral("MockLink"),
        QStringLiteral("RTK"),
        QStringLiteral("RemoteID"),
    };

    if (!_showAdvancedUI && hiddenGroups.contains(name)) {
        return false;
    }
    return QGCCorePlugin::overrideSettingsGroupVisibility(name);
}

bool TaraPlugin::adjustSettingMetaData(const QString& settingsGroup,
                                        FactMetaData&  metaData)
{
    if (settingsGroup == VideoSettings::settingsGroup) {
        if (metaData.name() == VideoSettings::streamEnabledName) {
            metaData.setRawDefaultValue(false);
        }
    }

    // Hide developer/engineering settings from operator UI
    if (!_showAdvancedUI) {
        static const QSet<QString> hiddenFlyViewFacts = {
            QStringLiteral("showLogReplayStatusBar"),
            QStringLiteral("showSimpleCameraControl"),
        };
        static const QSet<QString> hiddenPlanViewFacts = {
            QStringLiteral("useConditionGate"),
        };

        if (settingsGroup == QLatin1String("FlyView") && hiddenFlyViewFacts.contains(metaData.name())) {
            return false;
        }
        if (settingsGroup == QLatin1String("PlanView") && hiddenPlanViewFacts.contains(metaData.name())) {
            return false;
        }
    }

    return QGCCorePlugin::adjustSettingMetaData(settingsGroup, metaData);
}

// ─────────────────────────────────────────────────────────────────────────────
// Advanced mode
// ─────────────────────────────────────────────────────────────────────────────

QString TaraPlugin::showAdvancedUIMessage() const
{
    return tr("Advanced mode exposes vehicle configuration, developer tools, "
              "and diagnostic pages. These should only be used by qualified "
              "technicians. Continue?");
}

void TaraPlugin::_advancedChanged(bool advanced)
{
    Q_UNUSED(advanced)
    // Rebuild settings list when advanced mode toggles
    _taraSettingsList.clear();
    emit settingsPagesChanged();
    if (_options) {
        emit _options->showFirmwareUpgradeChanged(advanced);
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// TARA Palette — complete color system override
// ─────────────────────────────────────────────────────────────────────────────
//
// Color tokens:
//   Midnight     #0A0E1A   — primary background
//   Deep Space   #111827   — surface (cards, panels)
//   Station      #1E2A3A   — elevated surface
//   Rim          #243347   — borders / dividers
//   Horizon      #1A6FBB   — brand primary (buttons, active)
//   Sky          #2E8FE0   — accent / hover
//   Signal       #00D4AA   — success / healthy / armed
//   Warning      #F59E0B   — caution
//   Alert        #EF4444   — critical / disarmed
//   Text         #F0F4FF   — primary text
//   Subtext      #8B98B0   — secondary text
//   Muted        #4A5568   — disabled

void TaraPlugin::paletteOverride(QString colorName,
                                  QGCPalette::PaletteColorInfo_t& info)
{
    // Helper lambdas: Light=0, Dark=1 / Disabled=0, Enabled=1
    auto set = [&](const char* lightDis,
                   const char* lightEn,
                   const char* darkDis,
                   const char* darkEn)
    {
        info[QGCPalette::Light][QGCPalette::ColorGroupDisabled] = QColor(lightDis);
        info[QGCPalette::Light][QGCPalette::ColorGroupEnabled]  = QColor(lightEn);
        info[QGCPalette::Dark ][QGCPalette::ColorGroupDisabled] = QColor(darkDis);
        info[QGCPalette::Dark ][QGCPalette::ColorGroupEnabled]  = QColor(darkEn);
    };

    // ── Background surfaces ──────────────────────────────────────────────────
    if (colorName == "window") {
        // Main background → TARA Midnight (dark) / near-white (light)
        set("#F5F7FA", "#F5F7FA", "#0A0E1A", "#0A0E1A");

    } else if (colorName == "windowShadeLight") {
        set("#C8D0DC", "#B0BAC8", "#1A2232", "#243347");

    } else if (colorName == "windowShade") {
        set("#DDE2EA", "#DDE2EA", "#111827", "#111827");

    } else if (colorName == "windowShadeDark") {
        set("#B8C2CC", "#B8C2CC", "#0D1420", "#0D1420");

    // ── Toolbar ──────────────────────────────────────────────────────────────
    } else if (colorName == "toolbarBackground") {
        // TARA Deep Space for toolbar
        set("#FFFFFF", "#FFFFFF", "#111827", "#111827");

    // ── Text ─────────────────────────────────────────────────────────────────
    } else if (colorName == "text") {
        set("#6B7280", "#111827", "#4A5568", "#F0F4FF");

    } else if (colorName == "warningText") {
        set("#EF4444", "#EF4444", "#EF4444", "#EF4444");

    // ── Buttons ──────────────────────────────────────────────────────────────
    } else if (colorName == "button") {
        set("#E5E9F0", "#E5E9F0", "#1E2A3A", "#1E2A3A");

    } else if (colorName == "buttonText") {
        set("#6B7280", "#111827", "#4A5568", "#F0F4FF");

    } else if (colorName == "buttonHighlight") {
        set("#DBEAFE", "#1A6FBB", "#1E3A5F", "#2E8FE0");

    } else if (colorName == "buttonHighlightText") {
        set("#1A6FBB", "#FFFFFF", "#A8D4F5", "#FFFFFF");

    } else if (colorName == "primaryButton") {
        // TARA Horizon blue — primary CTA
        set("#1557A0", "#1A6FBB", "#1557A0", "#1A6FBB");

    } else if (colorName == "primaryButtonText") {
        set("#FFFFFF", "#FFFFFF", "#FFFFFF", "#FFFFFF");

    // ── Text fields ──────────────────────────────────────────────────────────
    } else if (colorName == "textField") {
        set("#FFFFFF", "#FFFFFF", "#1E2A3A", "#1E2A3A");

    } else if (colorName == "textFieldText") {
        set("#6B7280", "#111827", "#4A5568", "#F0F4FF");

    // ── Map widgets ──────────────────────────────────────────────────────────
    } else if (colorName == "mapButton") {
        set("#374151", "#111827", "#374151", "#111827");

    } else if (colorName == "mapButtonHighlight") {
        set("#1557A0", "#1A6FBB", "#1557A0", "#1A6FBB");

    } else if (colorName == "mapIndicator") {
        set("#1557A0", "#1A6FBB", "#1557A0", "#1A6FBB");

    } else if (colorName == "mapIndicatorChild") {
        set("#0D3D6B", "#1557A0", "#0D3D6B", "#1557A0");

    // ── Status colors — semantic, never override ──────────────────────────────
    } else if (colorName == "colorGreen") {
        // TARA Signal — armed/healthy
        set("#00A882", "#00D4AA", "#00A882", "#00D4AA");

    } else if (colorName == "colorOrange") {
        // TARA Warning
        set("#C27A00", "#F59E0B", "#C27A00", "#F59E0B");

    } else if (colorName == "colorRed") {
        // TARA Alert
        set("#DC2626", "#EF4444", "#DC2626", "#EF4444");

    } else if (colorName == "colorGrey") {
        set("#6B7280", "#9CA3AF", "#4A5568", "#8B98B0");

    } else if (colorName == "colorBlue") {
        // TARA Sky
        set("#1557A0", "#2E8FE0", "#1557A0", "#2E8FE0");

    // ── Alert panel ──────────────────────────────────────────────────────────
    } else if (colorName == "alertBackground") {
        set("#FEF3C7", "#FEF3C7", "#2D1F00", "#2D1F00");

    } else if (colorName == "alertBorder") {
        set("#F59E0B", "#F59E0B", "#F59E0B", "#F59E0B");

    } else if (colorName == "alertText") {
        set("#78350F", "#78350F", "#FDE68A", "#FDE68A");

    // ── Mission item editor ──────────────────────────────────────────────────
    } else if (colorName == "missionItemEditor") {
        set("#EFF6FF", "#DBEAFE", "#1E2A3A", "#1E3A5F");

    } else if (colorName == "toolStripHoverColor") {
        set("#E5E9F0", "#D1D9E6", "#1E2A3A", "#243347");

    // ── Branding colors — replace QGC purple completely ──────────────────────
    } else if (colorName == "brandingPurple") {
        // Replace QGC brandingPurple with TARA Horizon blue
        info[QGCPalette::Light][QGCPalette::ColorGroupDisabled] = QColor("#1557A0");
        info[QGCPalette::Light][QGCPalette::ColorGroupEnabled]  = QColor("#1A6FBB");
        info[QGCPalette::Dark ][QGCPalette::ColorGroupDisabled] = QColor("#1557A0");
        info[QGCPalette::Dark ][QGCPalette::ColorGroupEnabled]  = QColor("#1A6FBB");

    } else if (colorName == "brandingBlue") {
        // TARA Sky accent
        info[QGCPalette::Light][QGCPalette::ColorGroupDisabled] = QColor("#1557A0");
        info[QGCPalette::Light][QGCPalette::ColorGroupEnabled]  = QColor("#2E8FE0");
        info[QGCPalette::Dark ][QGCPalette::ColorGroupDisabled] = QColor("#1557A0");
        info[QGCPalette::Dark ][QGCPalette::ColorGroupEnabled]  = QColor("#2E8FE0");

    } else if (colorName == "toolStripFGColor") {
        info[QGCPalette::Light][QGCPalette::ColorGroupDisabled] = QColor("#6B7280");
        info[QGCPalette::Light][QGCPalette::ColorGroupEnabled]  = QColor("#F0F4FF");
        info[QGCPalette::Dark ][QGCPalette::ColorGroupDisabled] = QColor("#4A5568");
        info[QGCPalette::Dark ][QGCPalette::ColorGroupEnabled]  = QColor("#F0F4FF");
    }
    // All other colors fall through to QGC defaults
}
