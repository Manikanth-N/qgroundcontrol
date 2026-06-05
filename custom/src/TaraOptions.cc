#include "TaraOptions.h"
#include "TaraPlugin.h"
#include "QGCApplication.h"

// ─── TaraFlyViewOptions ───────────────────────────────────────────────────────

TaraFlyViewOptions::TaraFlyViewOptions(QGCOptions* options, QObject* parent)
    : QGCFlyViewOptions(options, parent)
{}

// ─── TaraOptions ─────────────────────────────────────────────────────────────

TaraOptions::TaraOptions(TaraPlugin* plugin, QObject* parent)
    : QGCOptions(parent)
    , _plugin(plugin)
{}

QGCFlyViewOptions* TaraOptions::flyViewOptions()
{
    if (!_flyViewOptions) {
        _flyViewOptions = new TaraFlyViewOptions(this, this);
    }
    return _flyViewOptions;
}

bool TaraOptions::showFirmwareUpgrade() const
{
    return qgcApp()->toolbox()->corePlugin()->showAdvancedUI();
}

QColor TaraOptions::toolbarBackgroundLight() const
{
    return QColor("#111827");   // TARA Deep Space — toolbar always dark
}

QColor TaraOptions::toolbarBackgroundDark() const
{
    return QColor("#111827");   // TARA Deep Space
}

QUrl TaraOptions::preFlightChecklistUrl() const
{
    return QUrl::fromUserInput(QStringLiteral("qrc:/Tara/TaraArduCopterChecklist.qml"));
}
