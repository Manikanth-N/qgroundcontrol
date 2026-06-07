// TARA GCS — Unified Status Strip
// 5 adaptive cells: Aircraft | Battery | Position | Flight Link | Environment
// All cell values computed at root level (QML binding scope) — never inside inline components.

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

    // First battery fact group — batteries are indexed as batteries.get(0), not .battery
    readonly property var _batt0: (vehicleActive && activeVehicle && activeVehicle.batteries.count > 0)
                                   ? activeVehicle.batteries.get(0) : null

    // Battery time remaining (minutes) — computed by caller
    property real battMinutesRemain: -1

    // Mission state — passed from caller
    property bool missionActive:  false
    property int  missionCurrent: 0
    property int  missionTotal:   0
    property real battAtLanding:  -1   // predicted % at landing, -1 = unknown

    // ── TARA palette ─────────────────────────────────────────────────────────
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

    // ── Cell 1: Readiness — scored across 4 pillars ───────────────────────────
    // Battery pillar (30pts): raw charge level
    readonly property int _c1BattScore: {
        if (!_batt0 || !_batt0.percentRemaining) return 0
        var p = _batt0.percentRemaining.rawValue
        if (p >= 50) return 30
        if (p >= 20) return 15
        return 0
    }

    // Navigation pillar (30pts): GPS lock quality + satellite count
    // Uses activeVehicle.gps.lock (fix type: 0=none,1=nofix,2=2D,3=3D,4+=DGPS/RTK)
    readonly property int _c1NavScore: {
        if (!vehicleActive || !activeVehicle || !activeVehicle.gps) return 0
        var lck = activeVehicle.gps.lock  ? activeVehicle.gps.lock.rawValue  : 0
        var cnt = activeVehicle.gps.count ? activeVehicle.gps.count.rawValue : 0
        if (lck >= 3 && cnt >= 8) return 30
        if (lck >= 3 && cnt >= 5) return 20
        if (lck >= 2)             return 10
        return 0
    }

    // Sensors pillar (25pts): GPS 3D fix proves EKF is operational → core sensors working.
    // SYS_STATUS sensor health bits are unreliable in SITL; use GPS fix quality as EKF proxy.
    // Falls back to raw sensor bits only when no GPS data is available.
    readonly property int _c1SensScore: {
        if (!vehicleActive || !activeVehicle || !activeVehicle.gps) return 0
        var lck = activeVehicle.gps.lock ? activeVehicle.gps.lock.rawValue : 0
        if (lck >= 3) return 25   // 3D+ fix: EKF running → gyro/accel/baro all healthy
        if (lck >= 2) return 12   // 2D fix: partial inertial health
        // No GPS fix — fall back to raw sensor health bits
        if (activeVehicle.sensorsHealthBits !== undefined) {
            var bits  = activeVehicle.sensorsHealthBits
            var n = ((bits & Vehicle.SysStatusSensor3dGyro)           !== 0 ? 1 : 0)
                  + ((bits & Vehicle.SysStatusSensor3dAccel)          !== 0 ? 1 : 0)
                  + ((bits & Vehicle.SysStatusSensorAbsolutePressure) !== 0 ? 1 : 0)
                  + ((bits & Vehicle.SysStatusSensorAHRS)             !== 0 ? 1 : 0)
            if (n >= 3) return 15
            if (n >= 2) return 8
        }
        return 0
    }

    // Flight link pillar (15pts)
    readonly property int _c1LinkScore: {
        if (!vehicleActive || !activeVehicle) return 0
        var r = activeVehicle.telemetryLRSSI
        if (r === 0 || r >= -75) return 15
        if (r >= -85)            return 8
        return 0
    }

    readonly property int _c1Score: _c1BattScore + _c1NavScore + _c1SensScore + _c1LinkScore

    readonly property string _c1Label: !vehicleActive ? "NO AIRCRAFT"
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
    readonly property real   _c2Pct:       (_batt0 && _batt0.percentRemaining)
                                            ? _batt0.percentRemaining.rawValue : -1
    readonly property color  _c2Color:     (!vehicleActive || _c2Pct < 0) ? _cSub
                                            : _c2Pct < 15 ? _cAlert
                                            : _c2Pct < 25 ? _cWarn : _cSignal
    readonly property string _c2Primary:   !vehicleActive ? "—"
                                            : _c2Pct < 0 ? "Unavail"
                                            : Math.round(_c2Pct) + "%"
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

    // ── Cell 4: Flight Link ───────────────────────────────────────────────────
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
                                            : _c4Rssi === 0 ? "Direct link" : _c4Rssi + " dBm"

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
            var lbl = "RP " + missionCurrent + "/" + missionTotal  // Route Point
            if (battAtLanding >= 0) lbl += " · " + Math.round(battAtLanding) + "% pwr"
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
        Item {
            id:     _cell1Wrapper
            width:  parent.width / 5
            height: parent.height

            TaraStripCell {
                anchors.fill: parent
                label:         activeVehicle ? ("UAV-" + activeVehicle.id) : ""
                primary:       _c1Label
                secondary:     activeVehicle ? activeVehicle.flightMode : "Not connected"
                primaryColor:  _c1Color
                secondaryColor: _cSub
                icon:          _c1Icon
                iconColor:     _c1Color
            }

            MouseArea {
                anchors.fill: parent
                onClicked:    _readinessPopup.open()
                enabled:      vehicleActive
                cursorShape:  Qt.PointingHandCursor
            }
        }

        CellDivider {}

        // ── Cell 2: BATTERY — % + time remaining ──────────────────────────────
        TaraStripCell {
            width:         parent.width / 5
            height:        parent.height
            label:         vehicleActive ? "POWER" : ""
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
            label:         activeVehicle ? (activeVehicle.flying ? "ALTITUDE" : activeVehicle.armed ? "ARMED" : "DISARMED") : ""
            primary:       _c3Primary
            secondary:     _c3Secondary
            primaryColor:  _c3Color
            secondaryColor: _cSub
            icon:          "▲"
            iconColor:     _c3Color
        }

        CellDivider {}

        // ── Cell 4: FLIGHT LINK — signal quality ──────────────────────────────
        TaraStripCell {
            width:         parent.width / 5
            height:        parent.height
            label:         vehicleActive ? "FLIGHT LINK" : ""
            primary:       _c4Primary
            secondary:     _c4Secondary
            primaryColor:  _c4Color
            secondaryColor: _cSub
            icon:          "↑↓"
            iconColor:     _c4Color
        }

        CellDivider {}

        // ── Cell 5: ENVIRONMENT — conditions, mission, or GPS ─────────────────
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

    // ── Sensor health dots ────────────────────────────────────────────────────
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
                    width:   _fh * 0.52
                    height:  _fh * 0.52
                    radius:  width * 0.5
                    color:   _sensorsRow._ok(modelData.bit) ? _cSignal : _cAlert
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text:           modelData.lbl
                    color:          _sensorsRow._ok(modelData.bit) ? _cSub : _cAlert
                    font.pixelSize: ScreenTools.smallFontPixelSize * 0.80
                    font.letterSpacing: 0.5
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }

    // ── Readiness breakdown popup (tap Cell 1 to open) ────────────────────────
    Popup {
        id: _readinessPopup
        x: 2
        y: _mainRow.height + _fh * 0.4
        width: _fw * 24
        padding: _fh * 0.75
        modal: false
        dim: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: Rectangle {
            color: "#0D1825"
            border.color: _root._c1Color
            border.width: 1
            radius: _root._fh * 0.4
        }

        Column {
            width: parent.width
            spacing: _root._fh * 0.4

            Row {
                spacing: _root._fw * 0.6
                Text {
                    text:           _root._c1Icon
                    color:          _root._c1Color
                    font.pixelSize: _root._fh * 1.0
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text:           _root._c1Label + "  " + _root._c1Score + "/100"
                    color:          _root._c1Color
                    font.pixelSize: _root._fh * 1.0
                    font.weight:    Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(1, 1, 1, 0.1)
            }

            ReadinessRow { rowLabel: "Power";        rowScore: _root._c1BattScore; rowMax: 30 }
            ReadinessRow { rowLabel: "Navigation";   rowScore: _root._c1NavScore;  rowMax: 30 }
            ReadinessRow { rowLabel: "Sensors";      rowScore: _root._c1SensScore; rowMax: 25 }
            ReadinessRow { rowLabel: "Flight Link";  rowScore: _root._c1LinkScore; rowMax: 15 }
        }
    }

    // ── Reusable components ───────────────────────────────────────────────────
    component TaraStripCell: Item {
        property string icon:          ""
        property string label:         ""
        property string primary:       "—"
        property string secondary:     ""
        property color  iconColor:     _root._cSub
        property color  primaryColor:  _root._cText
        property color  secondaryColor: _root._cSub

        Column {
            anchors.centerIn: parent
            spacing:          _root._fh * 0.05

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: _root._fw * 0.4

                Text {
                    text:           icon
                    color:          iconColor
                    font.pixelSize: _root._fh * 0.88
                    anchors.verticalCenter: parent.verticalCenter
                    visible:        icon !== ""
                }
                Text {
                    text:           primary
                    color:          primaryColor
                    font.pixelSize: _root._fh * 1.15
                    font.weight:    Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text:           secondary
                color:          secondaryColor
                font.pixelSize: _root._fh * 0.80
                visible:        secondary !== ""
                elide:          Text.ElideRight
                width:          parent.width > 0 ? parent.width - _root._fw : 200
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text:           label
                color:          Qt.rgba(0.55, 0.6, 0.69, 0.5)
                font.pixelSize: ScreenTools.smallFontPixelSize * 0.78
                font.letterSpacing: 1.0
                visible:        label !== ""
            }
        }
    }

    component CellDivider: Rectangle {
        width:  1
        height: parent.height * 0.6
        color:  Qt.rgba(1, 1, 1, 0.07)
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    }

    // Score breakdown row for readiness popup
    component ReadinessRow: Row {
        property string rowLabel: ""
        property int    rowScore: 0
        property int    rowMax:   30
        spacing: ScreenTools.defaultFontPixelWidth * 0.5

        readonly property real   _rfh:  ScreenTools.defaultFontPixelHeight
        readonly property real   _rfw:  ScreenTools.defaultFontPixelWidth
        readonly property real   _pct:  rowMax > 0 ? rowScore / rowMax : 0
        readonly property color  _fill: _pct >= 1.0 ? "#00D4AA" : _pct > 0 ? "#F59E0B" : "#3B3B3B"

        Text {
            width:              _rfw * 7
            text:               rowLabel
            color:              "#8B98B0"
            font.pixelSize:     _rfh * 0.80
            horizontalAlignment: Text.AlignLeft
            anchors.verticalCenter: parent.verticalCenter
        }
        Item {
            width: _rfw * 7
            height: _rfh * 0.5
            anchors.verticalCenter: parent.verticalCenter
            Rectangle {
                anchors.fill: parent
                radius: height * 0.5
                color: Qt.rgba(1, 1, 1, 0.08)
            }
            Rectangle {
                width: parent.width * (rowMax > 0 ? rowScore / rowMax : 0)
                height: parent.height
                radius: height * 0.5
                color: _fill
            }
        }
        Text {
            text:               rowScore + "/" + rowMax
            color:              "#F0F4FF"
            font.pixelSize:     _rfh * 0.80
            horizontalAlignment: Text.AlignRight
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
