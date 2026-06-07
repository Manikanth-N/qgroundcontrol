// TARA GCS — Unified Status Strip
// 5 adaptive cells: Aircraft | Battery | Position | Link | Environment
// Replaces the scattered 9-chip row. Target: full aircraft state in under 2 seconds.
//
// All cell values are computed at _root level (QML binding scope) then passed to
// TaraStripCell instances. JS functions inside inline component instances cannot
// access enclosing Item properties via scope chain — only QML bindings can.

import QtQuick          2.12
import QtQuick.Controls 2.4

import QGroundControl               1.0
import QGroundControl.ScreenTools   1.0
import QGroundControl.Vehicle       1.0

Item {
    id: _root

    // ── Required bindings ─────────────────────────────────────────────────────
    property var  activeVehicle:   QGroundControl.multiVehicleManager.activeVehicle
    property bool vehicleActive:   activeVehicle !== null && activeVehicle !== undefined

    // Battery time remaining (minutes) — computed externally by caller
    property real battMinutesRemain: -1

    // Mission state
    property bool missionActive:  false
    property int  missionCurrent: 0
    property int  missionTotal:   0
    property real battAtLanding:  -1   // predicted battery % at landing, -1 = unknown

    // ── TARA colors ───────────────────────────────────────────────────────────
    readonly property color _cSignal:  "#00D4AA"
    readonly property color _cWarn:    "#F59E0B"
    readonly property color _cAlert:   "#EF4444"
    readonly property color _cText:    "#F0F4FF"
    readonly property color _cSub:     "#8B98B0"
    readonly property color _cHorizon: "#1A6FBB"
    readonly property color _cDim:     "#243347"

    readonly property real _fw:  ScreenTools.defaultFontPixelWidth
    readonly property real _fh:  ScreenTools.defaultFontPixelHeight

    implicitHeight: _mainRow.height + _sensorsRow.implicitHeight + _fh * 0.25

    // ── Cell 1: Readiness score ───────────────────────────────────────────────
    readonly property int _c1Score: {
        if (!vehicleActive || !activeVehicle) return 0
        var score = 0
        if (activeVehicle.battery && activeVehicle.battery.percentRemaining) {
            var batt = activeVehicle.battery.percentRemaining.rawValue
            if      (batt >= 50) score += 30
            else if (batt >= 20) score += 15
        }
        if (activeVehicle.gps && activeVehicle.gps.count) {
            var gps = activeVehicle.gps.count.rawValue
            if      (gps >= 10) score += 25
            else if (gps >= 6)  score += 12
        }
        if (activeVehicle.sensorsHealthBits !== undefined) {
            var bits    = activeVehicle.sensorsHealthBits
            var gyroOk  = (bits & Vehicle.SysStatusSensor3dGyro)  !== 0
            var accelOk = (bits & Vehicle.SysStatusSensor3dAccel) !== 0
            var gpsSnOk = (bits & Vehicle.SysStatusSensorGPS)     !== 0
            if      (gyroOk && accelOk && gpsSnOk) score += 30
            else if (gyroOk && accelOk)            score += 15
        }
        var rssi = activeVehicle.telemetryLRSSI
        if      (rssi === 0 || rssi >= -75) score += 15
        else if (rssi >= -85)               score += 8
        return score
    }
    readonly property string _c1Label: !vehicleActive ? "CONNECT"
                                      : _c1Score >= 80 ? "READY"
                                      : _c1Score >= 50 ? "MARGINAL"
                                      : "NOT READY"
    readonly property color  _c1Color: !vehicleActive ? _cSub
                                      : _c1Score >= 80 ? _cSignal
                                      : _c1Score >= 50 ? _cWarn : _cAlert
    readonly property string _c1Icon:  !vehicleActive ? "○"
                                      : _c1Score >= 80 ? "●"
                                      : _c1Score >= 50 ? "◉" : "○"

    // ── Cell 2: Battery ───────────────────────────────────────────────────────
    readonly property real   _c2Pct:       (vehicleActive && activeVehicle && activeVehicle.battery && activeVehicle.battery.percentRemaining)
                                            ? activeVehicle.battery.percentRemaining.rawValue : -1
    readonly property color  _c2Color:     (_c2Pct < 0 || !vehicleActive) ? _cSub
                                            : _c2Pct < 15 ? _cAlert
                                            : _c2Pct < 25 ? _cWarn : _cSignal
    readonly property string _c2Primary:   _c2Pct < 0 ? "—" : Math.round(_c2Pct) + "%"
    readonly property string _c2Secondary: {
        if (battMinutesRemain > 0 && battMinutesRemain < 120) {
            var m = Math.floor(battMinutesRemain)
            var s = Math.round((battMinutesRemain - m) * 60)
            return m + ":" + (s < 10 ? "0" : "") + s + " left"
        }
        return ""
    }

    // ── Cell 3: Position ──────────────────────────────────────────────────────
    readonly property real   _c3AltM:      (vehicleActive && activeVehicle && activeVehicle.altitudeRelative)
                                            ? activeVehicle.altitudeRelative.rawValue : -9999
    readonly property color  _c3Color:     (!vehicleActive || _c3AltM < -9000) ? _cSub
                                            : _c3AltM > 120 ? _cWarn : _cText
    readonly property string _c3Primary:   _c3AltM < -9000 ? "—" : _c3AltM.toFixed(1) + " m"
    readonly property string _c3Secondary: {
        if (!vehicleActive || !activeVehicle || !activeVehicle.groundSpeed) return ""
        var spd = activeVehicle.groundSpeed.rawValue
        if (isNaN(spd)) return ""
        return spd.toFixed(1) + " m/s"
    }

    // ── Cell 4: Link ──────────────────────────────────────────────────────────
    readonly property int    _c4Rssi:      (vehicleActive && activeVehicle) ? activeVehicle.telemetryLRSSI : 1
    readonly property color  _c4Color:     !vehicleActive ? _cSub
                                            : _c4Rssi === 0 ? _cSignal
                                            : _c4Rssi < -85 ? _cAlert
                                            : _c4Rssi < -75 ? _cWarn : _cSignal
    readonly property string _c4Primary:   !vehicleActive ? "—"
                                            : _c4Rssi === 0 ? "DIRECT"
                                            : Math.max(0, Math.min(100,
                                                Math.round((_c4Rssi + 100) * 2))) + "%"
    readonly property string _c4Secondary: !vehicleActive ? ""
                                            : _c4Rssi === 0 ? "RF link" : _c4Rssi + " dBm"

    // ── Cell 5: Environment ───────────────────────────────────────────────────
    readonly property real   _c5WindSpd:   {
        if (!vehicleActive || !activeVehicle || !activeVehicle.wind) return -1
        var s = activeVehicle.wind.speed.rawValue
        return (isNaN(s) || s < 0) ? -1 : s
    }
    readonly property string _c5WindDir:   {
        if (!vehicleActive || !activeVehicle || !activeVehicle.wind) return ""
        var deg  = activeVehicle.wind.direction.rawValue
        if (isNaN(deg) || deg < 0) return ""
        var dirs = ["N","NE","E","SE","S","SW","W","NW"]
        return dirs[Math.round(deg / 45) % 8]
    }
    readonly property int    _c5GpsCnt:    (vehicleActive && activeVehicle && activeVehicle.gps && activeVehicle.gps.count)
                                            ? activeVehicle.gps.count.rawValue : -1
    readonly property bool   _c5ShowMission: missionActive && missionTotal > 0
    readonly property bool   _c5ShowWind:    !_c5ShowMission && _c5WindSpd >= 4
    readonly property string _c5Label:     !vehicleActive ? ""
                                            : _c5ShowMission ? "MISSION"
                                            : _c5ShowWind    ? "WIND" : "GPS"
    readonly property string _c5Icon:      _c5ShowMission ? "◈" : _c5ShowWind ? "↗" : "◉"
    readonly property color  _c5Color:     {
        if (!vehicleActive) return _cSub
        if (_c5ShowMission) {
            if (battAtLanding >= 0 && battAtLanding < 15) return _cAlert
            if (battAtLanding >= 0 && battAtLanding < 25) return _cWarn
            return _cHorizon
        }
        if (_c5ShowWind) {
            if (_c5WindSpd > 12) return _cAlert
            if (_c5WindSpd > 8)  return _cWarn
            return _cText
        }
        if (_c5GpsCnt < 6)  return _cAlert
        if (_c5GpsCnt < 10) return _cWarn
        return _cSignal
    }
    readonly property string _c5Primary:   {
        if (!vehicleActive) return "—"
        if (_c5ShowMission) {
            var pct = missionTotal > 0 ? Math.round(missionCurrent * 100 / missionTotal) : 0
            return pct + "%"
        }
        if (_c5ShowWind) return _c5WindSpd.toFixed(1) + " " + _c5WindDir
        return _c5GpsCnt >= 0 ? _c5GpsCnt + " sat" : "—"
    }
    readonly property string _c5Secondary: {
        if (!vehicleActive) return ""
        if (_c5ShowMission) {
            var lbl = "WP " + missionCurrent + "/" + missionTotal
            if (battAtLanding >= 0) lbl += " · " + Math.round(battAtLanding) + "% batt"
            return lbl
        }
        if (_c5ShowWind) {
            if (_c5WindSpd > 12) return "Above limit"
            if (_c5WindSpd > 8)  return "High — caution"
            return "Acceptable"
        }
        return "3D Fix"
    }

    // ── 5-cell status row ─────────────────────────────────────────────────────
    Row {
        id:     _mainRow
        width:  parent.width
        height: _fh * 3.8

        // ── Cell 1: AIRCRAFT — readiness + callsign + mode ────────────────────
        TaraStripCell {
            width:         parent.width / 5
            height:        parent.height
            label:         activeVehicle ? ("UAV-" + activeVehicle.id) : ""
            primary:       _c1Label
            secondary:     activeVehicle ? activeVehicle.flightMode : "No Aircraft"
            primaryColor:  _c1Color
            secondaryColor: _cSub
            icon:          _c1Icon
            iconColor:     _c1Color
        }

        CellDivider {}

        // ── Cell 2: BATTERY — % + time remaining ──────────────────────────────
        TaraStripCell {
            width:         parent.width / 5
            height:        parent.height
            label:         vehicleActive ? "BATTERY" : ""
            primary:       _c2Primary
            secondary:     _c2Secondary
            primaryColor:  _c2Color
            secondaryColor: _c2Color
            icon:          "⚡"
            iconColor:     _c2Color
        }

        CellDivider {}

        // ── Cell 3: POSITION — altitude + speed ───────────────────────────────
        TaraStripCell {
            width:         parent.width / 5
            height:        parent.height
            label:         activeVehicle ? (activeVehicle.flying ? "ALTITUDE" : "ARMED") : ""
            primary:       _c3Primary
            secondary:     _c3Secondary
            primaryColor:  _c3Color
            secondaryColor: _cSub
            icon:          "▲"
            iconColor:     _c3Color
        }

        CellDivider {}

        // ── Cell 4: LINK — signal quality ─────────────────────────────────────
        TaraStripCell {
            width:         parent.width / 5
            height:        parent.height
            label:         vehicleActive ? "LINK" : ""
            primary:       _c4Primary
            secondary:     _c4Secondary
            primaryColor:  _c4Color
            secondaryColor: _cSub
            icon:          "↑↓"
            iconColor:     _c4Color
        }

        CellDivider {}

        // ── Cell 5: ENVIRONMENT — wind or GPS, or mission progress ────────────
        TaraStripCell {
            width:         parent.width / 5
            height:        parent.height
            label:         _c5Label
            primary:       _c5Primary
            secondary:     _c5Secondary
            primaryColor:  _c5Color
            secondaryColor: _cSub
            icon:          _c5Icon
            iconColor:     _c5Color
        }
    }

    // ── Sensor health dots — visible when connected, compact ──────────────────
    Row {
        id:      _sensorsRow
        anchors.top:              _mainRow.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin:        _fh * 0.2
        spacing: _fw * 0.5
        visible: vehicleActive

        function _ok(bit) {
            return vehicleActive && activeVehicle
                   && activeVehicle.sensorsHealthBits !== undefined
                   && (activeVehicle.sensorsHealthBits & bit) !== 0
        }

        Repeater {
            model: [
                { lbl: "GYR",  bit: Vehicle.SysStatusSensor3dGyro            },
                { lbl: "ACC",  bit: Vehicle.SysStatusSensor3dAccel            },
                { lbl: "MAG",  bit: Vehicle.SysStatusSensor3dMag              },
                { lbl: "BAR",  bit: Vehicle.SysStatusSensorAbsolutePressure   },
                { lbl: "GPS",  bit: Vehicle.SysStatusSensorGPS                },
                { lbl: "AHRS", bit: Vehicle.SysStatusSensorAHRS               }
            ]
            delegate: Row {
                spacing: _fw * 0.2
                Rectangle {
                    width:   _fh * 0.45
                    height:  _fh * 0.45
                    radius:  width * 0.5
                    color:   _sensorsRow._ok(modelData.bit) ? _cSignal : _cAlert
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text:           modelData.lbl
                    color:          _sensorsRow._ok(modelData.bit) ? _cSub : _cAlert
                    font.pixelSize: ScreenTools.smallFontPixelSize * 0.72
                    font.letterSpacing: 0.5
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }

    // ── Reusable cell component ───────────────────────────────────────────────
    component TaraStripCell: Item {
        property string icon:          ""
        property string label:         ""
        property string primary:       "—"
        property string secondary:     ""
        property color  iconColor:     _cSub
        property color  primaryColor:  _cText
        property color  secondaryColor: _cSub

        Column {
            anchors.centerIn: parent
            spacing:          _fh * 0.05

            // Icon + primary value side by side
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: _fw * 0.4

                Text {
                    text:           icon
                    color:          iconColor
                    font.pixelSize: _fh * 0.88
                    anchors.verticalCenter: parent.verticalCenter
                    visible:        icon !== ""
                }
                Text {
                    text:           primary
                    color:          primaryColor
                    font.pixelSize: _fh * 1.15
                    font.weight:    Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text:           secondary
                color:          secondaryColor
                font.pixelSize: _fh * 0.72
                visible:        secondary !== ""
                elide:          Text.ElideRight
                width:          parent.width > 0 ? parent.width - _fw : 200
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text:           label
                color:          Qt.rgba(0.55, 0.6, 0.69, 0.5)
                font.pixelSize: ScreenTools.smallFontPixelSize * 0.65
                font.letterSpacing: 1.0
                visible:        label !== ""
            }
        }
    }

    // ── Thin vertical divider between cells ───────────────────────────────────
    component CellDivider: Rectangle {
        width:  1
        height: parent.height * 0.6
        color:  Qt.rgba(1, 1, 1, 0.07)
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    }
}
