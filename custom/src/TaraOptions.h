#pragma once

#include "QGCOptions.h"
#include <QColor>

class TaraPlugin;

// ─── TaraFlyViewOptions ───────────────────────────────────────────────────────
// Hides QGC's default instrument panel — TARA provides its own via FlyViewCustomLayer.
class TaraFlyViewOptions : public QGCFlyViewOptions
{
public:
    explicit TaraFlyViewOptions(QGCOptions* options, QObject* parent = nullptr);

    bool showInstrumentPanel  () const override { return false; }
    bool showMultiVehicleList () const override { return false; }
    bool showMapScale         () const override { return true;  }
};

// ─── TaraOptions ─────────────────────────────────────────────────────────────
class TaraOptions : public QGCOptions
{
    Q_OBJECT
public:
    explicit TaraOptions(TaraPlugin* plugin, QObject* parent = nullptr);

    bool             showFirmwareUpgrade        () const override;
    bool             wifiReliableForCalibration() const override { return true; }
    double           toolbarHeightMultiplier   ()       override { return 1.25; }
    bool             multiVehicleEnabled       () const override { return false; }
    QColor           toolbarBackgroundLight    () const override;
    QColor           toolbarBackgroundDark     () const override;
    QGCFlyViewOptions* flyViewOptions          ()       override;
    QUrl             preFlightChecklistUrl     () const override;

private:
    TaraFlyViewOptions* _flyViewOptions = nullptr;
    TaraPlugin*         _plugin         = nullptr;
};
