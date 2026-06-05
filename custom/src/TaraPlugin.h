#pragma once

#include "QGCCorePlugin.h"
#include "QGCOptions.h"
#include "QGCLoggingCategory.h"
#include "TaraOptions.h"

Q_DECLARE_LOGGING_CATEGORY(TaraLog)

class TaraPlugin : public QGCCorePlugin
{
    Q_OBJECT
public:
    TaraPlugin(QGCApplication* app, QGCToolbox* toolbox);
    ~TaraPlugin() override;

    // ── QGCCorePlugin overrides ──────────────────────────────────────────────

    // Branding
    QString brandImageIndoor () const override;
    QString brandImageOutdoor() const override;

    // Root window — loads TaraMainRootWindow instead of QGC's MainRootWindow
    void createRootWindow(QQmlApplicationEngine* qmlEngine) override;

    // Settings management
    QVariantList& settingsPages                  ()                           override;
    bool          overrideSettingsGroupVisibility(QString name)               override;
    bool          adjustSettingMetaData          (const QString& settingsGroup,
                                                  FactMetaData& metaData)     override;

    // Options (feature flags)
    QGCOptions*   options() override;

    // Color palette — full TARA theme
    void paletteOverride(QString colorName,
                         QGCPalette::PaletteColorInfo_t& colorInfo) override;

    // Advanced mode message
    QString showAdvancedUIMessage() const override;

private slots:
    void _advancedChanged(bool advanced);

private:
    void _addSettingsEntry(const QString& title,
                           const char*    qmlFile,
                           const char*    iconFile = nullptr);

    TaraOptions*  _options             = nullptr;
    QVariantList  _taraSettingsList;
};
