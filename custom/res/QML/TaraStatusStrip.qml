// TARA GCS — Unified Status Strip
// 5 adaptive cells: Aircraft | Battery | Position | Link | Environment
// Replaces the scattered 9-chip row. Target: full aircraft state in under 2 seconds.
//
// Context adaptation:
//   No vehicle → minimal "CONNECT AIRCRAFT" state
//   Vehicle connected → all 5 cells
//   Mission active → Environment cell shows mission progress instead of wind/GPS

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

    // ── 5-cell status row ─────────────────────────────────────────────────────
    Row {
        id:     _mainRow
        width:  parent.width
        height: _fh * 3.8

        // ── Cell 1: AIRCRAFT — readiness + callsign + mode ────────────────────
        TaraStripCell {
            width:    parent.width / 5
            height:   parent.height

            label:   vehicleActive ? ("UAV-" + activeVehicle.id) : ""
            primary: _readinessLabel()
            secondary: vehicleActive ? activeVehicle.flightMode : "No Aircraft"
            primaryColor:  _readinessColor()
            secondaryColor: _cSub
            icon: _readinessIcon()
            iconColor: _readinessColor()

            function _readinessLabel() {
                if (!vehicleActive) return "CONNECT"
                var s = _readinessScore()
                if (s >= 80) return "READY"
                if (s >= 50) return "MARGINAL"
                return "NOT READY"
            }
            function _readinessColor() {
                if (!vehicleActive) return _cSub
                var s = _readinessScore()
                if (s >= 80) return _cSignal
                if (s >= 50) return _cWarn
                return _cAlert
            }
            function _readinessIcon() {
                if (!vehicleActive) return "○"
                var s = _readinessScore()
                if (s >= 80) return "●"
                if (s >= 50) return "◉"
                return "○"
            }
            function _readinessScore() {
                if (!vehicleActive) return 0
                var score = 0
                var batt  = activeVehicle.battery.percentRemaining.rawValue
                if      (batt >= 50) score += 30
                else if (batt >= 20) score += 15
                var gps = activeVehicle.gps.count.rawValue
                if      (gps >= 10) score += 25
                else if (gps >= 6)  score += 12
                var bits    = activeVehicle.sensorsHealthBits
                var gyroOk  = (bits & Vehicle.SysStatusSensor3dGyro)  !== 0
                var accelOk = (bits & Vehicle.SysStatusSensor3dAccel) !== 0
                var gpsSnOk = (bits & Vehicle.SysStatusSensorGPS)     !== 0
                if      (gyroOk && accelOk && gpsSnOk) score += 30
                else if (gyroOk && accelOk)             score += 15
                var rssi = activeVehicle.telemetryLRSSI
                if      (rssi === 0 || rssi >= -75) score += 15
                else if (rssi >= -85)               score += 8
                return score
            }
        }

        CellDivider {}

        // ── Cell 2: BATTERY — % + time remaining ──────────────────────────────
        TaraStripCell {
            width:    parent.width / 5
            height:   parent.height

            label:   vehicleActive ? "BATTERY" : ""
            primary: _battPrimary()
            secondary: _battSecondary()
            primaryColor:  _battColor()
            secondaryColor: _battColor()
            icon: "⚡"
            iconColor: _battColor()

            function _battPct() {
                if (!vehicleActive) return -1
                return activeVehicle.battery.percentRemaining.rawValue
            }
            function _battColor() {
                var p = _battPct()
                if (p < 0 || !vehicleActive) return _cSub
                if (p < 15) return _cAlert
                if (p < 25) return _cWarn
                return _cSignal
            }
            function _battPrimary() {
                var p = _battPct()
                if (p < 0) return "—"
                return Math.round(p) + "%"
            }
            function _battSecondary() {
                if (battMinutesRemain > 0 && battMinutesRemain < 120) {
                    var m = Math.floor(battMinutesRemain)
                    var s = Math.round((battMinutesRemain - m) * 60)
                    return m + ":" + (s < 10 ? "0" : "") + s + " left"
                }
                return ""
            }
        }

        CellDivider {}

        // ── Cell 3: POSITION — altitude + speed ───────────────────────────────
        TaraStripCell {
            width:    parent.width / 5
            height:   parent.height

            label:   vehicleActive ? (activeVehicle.flying ? "ALTITUDE" : "ARMED") : ""
            primary: _altPrimary()
            secondary: _speedSecondary()
            primaryColor:  _altColor()
            secondaryColor: _cSub
            icon: "▲"
            iconColor: _altColor()

            function _altM() {
                if (!vehicleActive) return -9999
                return activeVehicle.altitudeRelative.rawValue
            }
            function _altColor() {
                var a = _altM()
                if (!vehicleActive || a < -9000) return _cSub
                if (a > 120) return _cWarn
                return _cText
            }
            function _altPrimary() {
                var a = _altM()
                if (a < -9000) return "—"
                return a.toFixed(1) + " m"
            }
            function _speedSecondary() {
                if (!vehicleActive) return ""
                var spd = activeVehicle.groundSpeed.rawValue
                if (isNaN(spd)) return ""
                return spd.toFixed(1) + " m/s"
            }
        }

        CellDivider {}

        // ── Cell 4: LINK — signal quality ─────────────────────────────────────
        TaraStripCell {
            width:    parent.width / 5
            height:   parent.height

            label:   vehicleActive ? "LINK" : ""
            primary: _linkPrimary()
            secondary: _linkSecondary()
            primaryColor:  _linkColor()
            secondaryColor: _cSub
            icon: "↑↓"
            iconColor: _linkColor()

            function _rssi() {
                if (!vehicleActive) return 1   // sentinel
                return activeVehicle.telemetryLRSSI
            }
            function _linkColor() {
                if (!vehicleActive) return _cSub
                var r = _rssi()
                if (r === 0)  return _cSignal
                if (r < -85)  return _cAlert
                if (r < -75)  return _cWarn
                return _cSignal
            }
            function _linkPrimary() {
                if (!vehicleActive) return "—"
                var r = _rssi()
                if (r === 0) return "DIRECT"
                var pct = Math.max(0, Math.min(100, Math.round((r + 100) * 2)))
                return pct + "%"
            }
            function _linkSecondary() {
                if (!vehicleActive) return ""
                var r = _rssi()
                if (r === 0) return "RF link"
                return r + " dBm"
            }
        }

        CellDivider {}

        // ── Cell 5: ENVIRONMENT — wind or GPS, or mission progress ────────────
        TaraStripCell {
            width:    parent.width / 5
            height:   parent.height

            label:   vehicleActive ? _envLabel() : ""
            primary: _envPrimary()
            secondary: _envSecondary()
            primaryColor:  _envColor()
            secondaryColor: _cSub
            icon: _envIcon()
            iconColor: _envColor()

            function _windSpd() {
                if (!vehicleActive || !activeVehicle.wind) return -1
                var s = activeVehicle.wind.speed.rawValue
                return (isNaN(s) || s < 0) ? -1 : s
            }
            function _windDir() {
                if (!vehicleActive || !activeVehicle.wind) return ""
                var deg  = activeVehicle.wind.direction.rawValue
                if (isNaN(deg) || deg < 0) return ""
                var dirs = ["N","NE","E","SE","S","SW","W","NW"]
                return dirs[Math.round(deg / 45) % 8]
            }
            function _gpsCnt() {
                if (!vehicleActive) return -1
                return activeVehicle.gps.count.rawValue
            }
            function _showMission() { return missionActive && missionTotal > 0 }
            function _showWind()    {
                var s = _windSpd()
                return s >= 4   // promote wind when significant
            }

            function _envLabel() {
                if (_showMission()) return "MISSION"
                if (_showWind())    return "WIND"
                return "GPS"
            }
            function _envIcon() {
                if (_showMission()) return "◈"
                if (_showWind())    return "↗"
                return "◉"
            }
            function _envPrimary() {
                if (!vehicleActive) return "—"
                if (_showMission()) {
                    var pct = missionTotal > 0 ? Math.round(missionCurrent * 100 / missionTotal) : 0
                    return pct + "%"
                }
                if (_showWind()) {
                    return _windSpd().toFixed(1) + " " + _windDir()
                }
                var cnt = _gpsCnt()
                return cnt >= 0 ? cnt + " sat" : "—"
            }
            function _envSecondary() {
                if (!vehicleActive) return ""
                if (_showMission()) {
                    var label = "WP " + missionCurrent + "/" + missionTotal
                    if (battAtLanding >= 0) label += " · " + Math.round(battAtLanding) + "% batt"
                    return label
                }
                if (_showWind()) {
                    var spd = _windSpd()
                    if (spd > 12) return "Above limit"
                    if (spd > 8)  return "High — caution"
                    return "Acceptable"
                }
                return "3D Fix"
            }
            function _envColor() {
                if (!vehicleActive) return _cSub
                if (_showMission()) {
                    if (battAtLanding >= 0 && battAtLanding < 15) return _cAlert
                    if (battAtLanding >= 0 && battAtLanding < 25) return _cWarn
                    return _cHorizon
                }
                if (_showWind()) {
                    var spd = _windSpd()
                    if (spd > 12) return _cAlert
                    if (spd > 8)  return _cWarn
                    return _cText
                }
                var cnt = _gpsCnt()
                if (cnt < 6)  return _cAlert
                if (cnt < 10) return _cWarn
                return _cSignal
            }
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
            return vehicleActive && (activeVehicle.sensorsHealthBits & bit) !== 0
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
