/**
 * TARA GCS — Fly View Custom Layer
 * Phase 7A: Readiness Score, Battery Time Remaining, Wind, Mission Progress, RTL prominence
 */

import QtQuick                  2.12
import QtQuick.Controls         2.4
import QtQuick.Layouts          1.12

import QGroundControl               1.0
import QGroundControl.Controllers   1.0
import QGroundControl.Controls      1.0
import QGroundControl.FactSystem    1.0
import QGroundControl.FlightDisplay 1.0
import QGroundControl.FlightMap     1.0
import QGroundControl.Palette       1.0
import QGroundControl.ScreenTools   1.0
import QGroundControl.Vehicle       1.0

Item {
    id: _root

    // ── Required interface ────────────────────────────────────────────────────
    property var parentToolInsets
    property var totalToolInsets:   _toolInsets
    property var mapControl

    // ── Internal ──────────────────────────────────────────────────────────────
    property var  _activeVehicle:   QGroundControl.multiVehicleManager.activeVehicle
    property bool _vehicleActive:   _activeVehicle !== null && _activeVehicle !== undefined
    property real _margins:         ScreenTools.defaultFontPixelWidth * 0.75
    property real _actionPillH:    ScreenTools.defaultFontPixelHeight * 2.6   // 44px+ touch target
    property real _actionFontSz:   ScreenTools.defaultFontPixelHeight * 0.95  // readable at arm's length
    property real _statusBarHeight: ScreenTools.defaultFontPixelHeight * (_vehicleActive ? 5.5 : 3.8)

    // ── Phase 7A: Battery drain rate tracking ─────────────────────────────────
    property real _battPctPrev:    -1
    property real _battDrainRate:  0      // % per minute, computed from 30-s samples
    property real _battTimeRemain: -1     // estimated minutes remaining (-1 = unknown)

    Timer {
        id: _battTracker
        interval: 30000
        repeat:   true
        running:  _vehicleActive && _activeVehicle.armed
        onTriggered: {
            if (!_vehicleActive) return
            var pct = _activeVehicle.battery.percentRemaining.rawValue
            if (pct < 0) return
            if (_battPctPrev >= 0) {
                var delta = _battPctPrev - pct
                if (delta > 0) {
                    _battDrainRate  = delta * 2   // % per minute
                    _battTimeRemain = pct / _battDrainRate
                }
            }
            _battPctPrev = pct
        }
    }

    Connections {
        target:               _activeVehicle
        ignoreUnknownSignals: true
        onArmedChanged: {
            if (_activeVehicle && !_activeVehicle.armed) {
                _battPctPrev    = -1
                _battDrainRate  = 0
                _battTimeRemain = -1
            }
        }
    }

    // ── Phase 7A: Readiness score (0–100) ────────────────────────────────────
    property int _readinessScore: {
        if (!_vehicleActive) return 0
        var score = 0

        // Battery — 30 pts
        var batt = _activeVehicle.battery.percentRemaining.rawValue
        if      (batt >= 50) score += 30
        else if (batt >= 20) score += 15

        // GPS sats — 25 pts
        var gps = _activeVehicle.gps.count.rawValue
        if      (gps >= 10) score += 25
        else if (gps >= 6)  score += 12

        // Core sensors — 30 pts
        var bits    = _activeVehicle.sensorsHealthBits
        var gyroOk  = (bits & Vehicle.SysStatusSensor3dGyro)  !== 0
        var accelOk = (bits & Vehicle.SysStatusSensor3dAccel) !== 0
        var gpsSnOk = (bits & Vehicle.SysStatusSensorGPS)     !== 0
        if      (gyroOk && accelOk && gpsSnOk) score += 30
        else if (gyroOk && accelOk)            score += 15

        // Link quality — 15 pts (RSSI 0 = direct link, treat as OK)
        var rssi = _activeVehicle.telemetryLRSSI
        if      (rssi === 0 || rssi >= -75) score += 15
        else if (rssi >= -85)               score += 8

        return score
    }

    property string _readinessLabel: {
        if (!_vehicleActive)        return "NO VEHICLE"
        if (_readinessScore >= 80)  return "READY"
        if (_readinessScore >= 50)  return "MARGINAL"
        return "NOT READY"
    }

    property color _readinessColor: {
        if (!_vehicleActive)        return _colorSubtext
        if (_readinessScore >= 80)  return _colorSignal
        if (_readinessScore >= 50)  return _colorWarning
        return _colorAlert
    }

    // ── Phase 7A: Mission progress ────────────────────────────────────────────
    property var  _missionController: globals.planMasterControllerFlyView
                                       ? globals.planMasterControllerFlyView.missionController
                                       : null
    property int  _missionTotal:   _missionController
                                    ? Math.max(0, _missionController.visualItems.count - 1) : 0
    property int  _missionCurrent: _vehicleActive ? _activeVehicle.missionItemCurrentIndex : 0
    property bool _missionActive:  _vehicleActive
                                    && _activeVehicle.flightMode === "Auto"
                                    && _missionTotal > 0

    // TARA brand colours
    readonly property color _colorMidnight:  "#0A0E1A"
    readonly property color _colorDeepSpace: "#111827"
    readonly property color _colorStation:   "#1E2A3A"
    readonly property color _colorRim:       "#243347"
    readonly property color _colorHorizon:   "#1A6FBB"
    readonly property color _colorSignal:    "#00D4AA"
    readonly property color _colorWarning:   "#F59E0B"
    readonly property color _colorAlert:     "#EF4444"
    readonly property color _colorText:      "#F0F4FF"
    readonly property color _colorSubtext:   "#8B98B0"

    QGCPalette { id: qgcPal; colorGroupEnabled: true }

    // ── Tool insets ───────────────────────────────────────────────────────────
    QGCToolInsets {
        id: _toolInsets
        topEdgeCenterInset:    statusDock.visible
                                ? (statusDock.height
                                   + (_missionActive ? missionProgressStrip.height + _margins : 0)
                                   + _margins * 2)
                                : parentToolInsets.topEdgeCenterInset
        topEdgeLeftInset:      parentToolInsets.topEdgeLeftInset
        topEdgeRightInset:     parentToolInsets.topEdgeRightInset
        bottomEdgeLeftInset:   (gimbalPanel.item && gimbalPanel.item.implicitHeight > 0)
                                ? gimbalPanel.item.implicitHeight + _margins * 2
                                : parentToolInsets.bottomEdgeLeftInset
        bottomEdgeCenterInset: parentToolInsets.bottomEdgeCenterInset
        bottomEdgeRightInset:  parentToolInsets.bottomEdgeRightInset
        leftEdgeTopInset:      parentToolInsets.leftEdgeTopInset
        leftEdgeCenterInset:   parentToolInsets.leftEdgeCenterInset
        leftEdgeBottomInset:   parentToolInsets.leftEdgeBottomInset
        rightEdgeTopInset:     parentToolInsets.rightEdgeTopInset
        rightEdgeCenterInset:  parentToolInsets.rightEdgeCenterInset
        rightEdgeBottomInset:  parentToolInsets.rightEdgeBottomInset
    }

    // ════════════════════════════════════════════════════════════════════════
    // STATUS DOCK — top-centre glassmorphic strip
    // ════════════════════════════════════════════════════════════════════════
    Rectangle {
        id: statusDock
        anchors.top:              parent.top
        anchors.topMargin:        _margins + parentToolInsets.topEdgeCenterInset
        anchors.horizontalCenter: parent.horizontalCenter
        width:  Math.max(statusRow.implicitWidth, healthRow.implicitWidth) + ScreenTools.defaultFontPixelWidth * 3
        height: _statusBarHeight
        radius: ScreenTools.defaultFontPixelHeight * 0.6
        color:  Qt.rgba(0.07, 0.11, 0.15, 0.85)
        border.color: Qt.rgba(1, 1, 1, 0.06)
        border.width: 1
        visible: true
        z: QGroundControl.zOrderTopMost

        layer.enabled: _vehicleActive
        layer.effect:  null

        // ── Battery warning border — amber at 15–20% ───────────────────────
        Rectangle {
            anchors.fill: parent
            radius:       parent.radius
            color:        "transparent"
            border.color: _colorWarning
            border.width: 2
            visible:      _vehicleActive
                          && _activeVehicle !== null
                          && _activeVehicle.battery.percentRemaining.rawValue >= 0
                          && _activeVehicle.battery.percentRemaining.rawValue >= 15
                          && _activeVehicle.battery.percentRemaining.rawValue < 20
        }

        // ── Critical battery pulsing alarm border — red below 15% ──────────
        Rectangle {
            id: _battAlarmOverlay
            anchors.fill: parent
            radius:       parent.radius
            color:        "transparent"
            border.color: _colorAlert
            border.width: 2
            opacity:      0
            visible:      _vehicleActive
                          && _activeVehicle !== null
                          && _activeVehicle.battery.percentRemaining.rawValue >= 0
                          && _activeVehicle.battery.percentRemaining.rawValue < 15

            SequentialAnimation on opacity {
                running: _battAlarmOverlay.visible
                loops:   Animation.Infinite
                NumberAnimation { to: 1.0; duration: 500; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.2; duration: 500; easing.type: Easing.InOutSine }
            }
        }

        Column {
            anchors.centerIn: parent
            spacing:          ScreenTools.defaultFontPixelHeight * 0.2

            Row {
                id:      statusRow
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: ScreenTools.defaultFontPixelWidth * 1.5

                // ── Readiness score ────────────────────────────────────────
                TaraStatusChip {
                    iconText:  _vehicleActive
                                ? (_readinessScore >= 80 ? "●" : (_readinessScore >= 50 ? "◉" : "○"))
                                : "○"
                    iconColor:  _readinessColor
                    valueText:  _readinessLabel
                    valueColor: _readinessColor
                }

                TaraDivider {}

                // ── Vehicle callsign / connection ──────────────────────────
                TaraStatusChip {
                    iconText:   "⬡"
                    iconColor:  _vehicleActive ? _colorSignal : _colorSubtext
                    valueText:  _vehicleActive
                                 ? (_activeVehicle.id > 0 ? "UAV-" + _activeVehicle.id : "LINKED")
                                 : "NO VEHICLE"
                    valueColor: _vehicleActive ? _colorText : _colorSubtext
                }

                TaraDivider {}

                // ── Flight mode ────────────────────────────────────────────
                TaraStatusChip {
                    visible:    _vehicleActive
                    iconText:   "◈"
                    iconColor:  _colorHorizon
                    valueText:  _vehicleActive ? _activeVehicle.flightMode : "—"
                    valueColor: _colorText
                    onChipClicked: { if (_vehicleActive) mainWindow.showSetupTool() }
                }

                TaraDivider { visible: _vehicleActive }

                // ── Altitude AGL ───────────────────────────────────────────
                TaraStatusChip {
                    visible:    _vehicleActive
                    iconText:   "▲"
                    iconColor:  altColor()
                    valueText:  _vehicleActive
                                 ? (_activeVehicle.altitudeRelative.rawValue.toFixed(1) + " m AGL")
                                 : "—"
                    valueColor: altColor()
                    function altColor() {
                        if (!_vehicleActive) return _colorSubtext
                        return _activeVehicle.altitudeRelative.rawValue > 100 ? _colorWarning : _colorText
                    }
                }

                TaraDivider { visible: _vehicleActive }

                // ── Ground speed ───────────────────────────────────────────
                TaraStatusChip {
                    visible:    _vehicleActive
                    iconText:   "→"
                    iconColor:  _colorHorizon
                    valueText:  _vehicleActive
                                 ? (_activeVehicle.groundSpeed.rawValue.toFixed(1) + " m/s")
                                 : "—"
                    valueColor: _colorText
                }

                TaraDivider { visible: _vehicleActive }

                // ── Battery + time remaining ───────────────────────────────
                TaraStatusChip {
                    visible:    _vehicleActive
                    iconText:   "⚡"
                    iconColor:  battColor()
                    valueText: {
                        if (!_vehicleActive) return "—"
                        var pct = _activeVehicle.battery.percentRemaining.rawValue
                        if (pct < 0) return "—"
                        var base = Math.round(pct) + "%"
                        if (_battTimeRemain > 0 && _battTimeRemain < 60)
                            return base + " ·~" + Math.round(_battTimeRemain) + "m"
                        return base
                    }
                    valueColor: battColor()
                    function battColor() {
                        if (!_vehicleActive) return _colorSubtext
                        var pct = _activeVehicle.battery.percentRemaining.rawValue
                        if (pct < 15) return _colorAlert
                        if (pct < 30) return _colorWarning
                        return _colorSignal
                    }
                }

                TaraDivider { visible: _vehicleActive }

                // ── GPS sats ───────────────────────────────────────────────
                TaraStatusChip {
                    visible:    _vehicleActive
                    iconText:   "◉"
                    iconColor:  gpsColor()
                    valueText:  _vehicleActive
                                 ? (_activeVehicle.gps.count.rawValue + " sat")
                                 : "—"
                    valueColor: gpsColor()
                    function gpsColor() {
                        if (!_vehicleActive) return _colorSubtext
                        var cnt = _activeVehicle.gps.count.rawValue
                        if (cnt < 6)  return _colorAlert
                        if (cnt < 10) return _colorWarning
                        return _colorSignal
                    }
                }

                TaraDivider { visible: _vehicleActive }

                // ── Link signal strength ───────────────────────────────────
                TaraStatusChip {
                    visible:    _vehicleActive
                    iconText:   "LINK"
                    iconColor:  rssiColor()
                    valueText: {
                        if (!_vehicleActive) return "—"
                        var r = _activeVehicle.telemetryLRSSI
                        if (r === 0)  return "DIRECT"
                        var pct = Math.max(0, Math.min(100, Math.round((r + 100) * 2)))
                        return pct + "%"
                    }
                    valueColor: rssiColor()
                    function rssiColor() {
                        if (!_vehicleActive) return _colorSubtext
                        var r = _activeVehicle.telemetryLRSSI
                        if (r === 0)  return _colorSignal
                        if (r < -85)  return _colorAlert
                        if (r < -75)  return _colorWarning
                        return _colorSignal
                    }
                }

                TaraDivider { visible: _vehicleActive }

                // ── Wind speed + direction ─────────────────────────────────
                TaraStatusChip {
                    visible:    _vehicleActive
                    iconText:   "WIND"
                    iconColor:  windColor()
                    valueText: {
                        if (!_vehicleActive) return "—"
                        var windGrp = _activeVehicle.wind
                        if (!windGrp) return "—"
                        var spd = windGrp.speed.rawValue
                        if (isNaN(spd) || spd < 0) return "—"
                        var dirs = ["N","NE","E","SE","S","SW","W","NW"]
                        var deg  = windGrp.direction.rawValue
                        var dStr = (deg >= 0 && !isNaN(deg)) ? dirs[Math.round(deg / 45) % 8] : ""
                        return spd.toFixed(1) + " m/s" + (dStr ? " " + dStr : "")
                    }
                    valueColor: windColor()
                    function windColor() {
                        if (!_vehicleActive) return _colorSubtext
                        var windGrp = _activeVehicle.wind
                        if (!windGrp) return _colorSubtext
                        var spd = windGrp.speed.rawValue
                        if (isNaN(spd) || spd < 0) return _colorSubtext
                        if (spd > 12) return _colorAlert
                        if (spd > 8)  return _colorWarning
                        return _colorText
                    }
                }
            }   // statusRow

            // ── Sensor health dots ─────────────────────────────────────────
            Row {
                id:      healthRow
                visible: _vehicleActive
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: ScreenTools.defaultFontPixelWidth * 0.6

                function _sensorOk(bit) {
                    if (!_activeVehicle) return false
                    return (_activeVehicle.sensorsHealthBits & bit) !== 0
                }

                TaraHealthDot { label: "GYR";  healthy: healthRow._sensorOk(Vehicle.SysStatusSensor3dGyro) }
                TaraHealthDot { label: "ACC";  healthy: healthRow._sensorOk(Vehicle.SysStatusSensor3dAccel) }
                TaraHealthDot { label: "MAG";  healthy: healthRow._sensorOk(Vehicle.SysStatusSensor3dMag)  }
                TaraHealthDot { label: "BAR";  healthy: healthRow._sensorOk(Vehicle.SysStatusSensorAbsolutePressure) }
                TaraHealthDot { label: "GPS";  healthy: healthRow._sensorOk(Vehicle.SysStatusSensorGPS)    }
                TaraHealthDot { label: "AHRS"; healthy: healthRow._sensorOk(Vehicle.SysStatusSensorAHRS)  }
            }

        }   // Column
    }   // statusDock

    // ════════════════════════════════════════════════════════════════════════
    // CRITICAL BATTERY BANNER — <10%, shown below status dock, RTL prompt
    // ════════════════════════════════════════════════════════════════════════
    Rectangle {
        id: _critBattBanner
        property bool _show: _vehicleActive
                             && _activeVehicle !== null
                             && _activeVehicle.battery.percentRemaining.rawValue >= 0
                             && _activeVehicle.battery.percentRemaining.rawValue < 10

        visible:                  _show
        anchors.top:              statusDock.bottom
        anchors.topMargin:        _margins * 0.5
        anchors.horizontalCenter: statusDock.horizontalCenter
        width:                    statusDock.width
        height:                   ScreenTools.defaultFontPixelHeight * 2.2
        radius:                   ScreenTools.defaultFontPixelHeight * 0.4
        color:                    Qt.rgba(0.94, 0.27, 0.27, 0.25)
        border.color:             _colorAlert
        border.width:             1
        z:                        QGroundControl.zOrderTopMost

        SequentialAnimation on opacity {
            running: _critBattBanner._show
            loops:   Animation.Infinite
            NumberAnimation { to: 1.0; duration: 400; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.6; duration: 400; easing.type: Easing.InOutSine }
        }

        Row {
            anchors.centerIn: parent
            spacing: ScreenTools.defaultFontPixelWidth * 1.5
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text:           "⚡ BATTERY CRITICAL"
                color:          _colorAlert
                font.pixelSize: ScreenTools.defaultFontPixelHeight * 0.88
                font.weight:    Font.Bold
                font.letterSpacing: 1.5
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text:           "·"
                color:          Qt.rgba(0.94, 0.27, 0.27, 0.5)
                font.pixelSize: ScreenTools.defaultFontPixelHeight * 0.88
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text:           "RETURN TO HOME NOW"
                color:          "#FFFFFF"
                font.pixelSize: ScreenTools.defaultFontPixelHeight * 0.88
                font.weight:    Font.Bold
                font.letterSpacing: 1.5
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                globals.guidedControllerFlyView.closeAll()
                globals.guidedControllerFlyView.confirmAction(globals.guidedControllerFlyView.actionRTL)
            }
        }
    }

    // ── Mission progress strip ─────────────────────────────────────────────────
    Item {
        id:                       missionProgressStrip
        visible:                  _missionActive
        anchors.top:              statusDock.bottom
        anchors.topMargin:        _margins * 0.5
        anchors.horizontalCenter: statusDock.horizontalCenter
        width:                    statusDock.width
        height:                   ScreenTools.defaultFontPixelHeight * 1.8
        z:                        QGroundControl.zOrderTopMost

        // Track bar
        Rectangle {
            id: _progTrack
            anchors.top:  parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 3
            radius: 2
            color:  Qt.rgba(1, 1, 1, 0.1)

            Rectangle {
                width:  parent.width * Math.min(1.0, Math.max(0, _missionCurrent) / Math.max(1, _missionTotal))
                height: parent.height
                radius: parent.radius
                color:  _colorSignal

                Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
            }
        }

        // Route progress label
        Text {
            anchors.top:              _progTrack.bottom
            anchors.topMargin:        3
            anchors.horizontalCenter: parent.horizontalCenter
            text:            "Route Point " + Math.max(0, _missionCurrent) + " of " + _missionTotal
            color:           _colorSubtext
            font.pixelSize:  ScreenTools.smallFontPixelSize * 0.85
            font.letterSpacing: 1
        }
    }

    // ════════════════════════════════════════════════════════════════════════
    // GIMBAL / CAMERA PANEL — bottom-left, powered by SiYi backend
    // ════════════════════════════════════════════════════════════════════════
    Loader {
        id: gimbalPanel
        source:               "qrc:/qml/QGroundControl/FlightDisplay/TaraSiYiCameraPanel.qml"
        active:               true
        anchors.left:         parent.left
        anchors.leftMargin:   parentToolInsets.leftEdgeBottomInset + _margins
        anchors.bottom:       parent.bottom
        anchors.bottomMargin: parentToolInsets.bottomEdgeLeftInset + _margins
        z:                    QGroundControl.zOrderWidgets
    }

    // ════════════════════════════════════════════════════════════════════════
    // FLIGHT ACTION BAR — bottom-centre secondary actions
    // RTL is separated as a dedicated emergency button (bottom-right)
    // All pills use _actionPillH / _actionFontSz for 44px+ tablet compliance
    // ════════════════════════════════════════════════════════════════════════
    Row {
        id: flightActionsBar
        anchors.bottom:           parent.bottom
        anchors.bottomMargin:     parentToolInsets.bottomEdgeCenterInset + _margins * 3
        anchors.horizontalCenter: parent.horizontalCenter
        spacing:                  ScreenTools.defaultFontPixelWidth * 1.2
        z:                        QGroundControl.zOrderWidgets
        visible:                  _vehicleActive

        property var _gc: globals.guidedControllerFlyView

        // ── ARM ────────────────────────────────────────────────────────────
        Rectangle {
            visible:      flightActionsBar._gc.showArm
            width:        Math.max(_armLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * 4, _actionPillH * 2.5)
            height:       _actionPillH
            radius:       height * 0.5
            color:        Qt.rgba(0.94, 0.27, 0.27, 0.18)
            border.color: _colorAlert
            border.width: 1.5
            Text {
                id: _armLabel; anchors.centerIn: parent; text: qsTr("ARM")
                color: _colorAlert; font.pixelSize: _actionFontSz
                font.weight: Font.Bold; font.letterSpacing: 2
            }
            MouseArea { anchors.fill: parent; onClicked: { flightActionsBar._gc.closeAll(); flightActionsBar._gc.confirmAction(flightActionsBar._gc.actionArm) } }
        }

        // ── DISARM ─────────────────────────────────────────────────────────
        Rectangle {
            visible:      flightActionsBar._gc.showDisarm
            width:        Math.max(_disarmLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * 4, _actionPillH * 2.5)
            height:       _actionPillH
            radius:       height * 0.5
            color:        Qt.rgba(0.07, 0.11, 0.15, 0.85)
            border.color: _colorSubtext
            border.width: 1.5
            Text {
                id: _disarmLabel; anchors.centerIn: parent; text: qsTr("DISARM")
                color: _colorSubtext; font.pixelSize: _actionFontSz
                font.weight: Font.Medium; font.letterSpacing: 2
            }
            MouseArea { anchors.fill: parent; onClicked: { flightActionsBar._gc.closeAll(); flightActionsBar._gc.confirmAction(flightActionsBar._gc.actionDisarm) } }
        }

        // ── TAKEOFF ────────────────────────────────────────────────────────
        Rectangle {
            visible:      flightActionsBar._gc.showTakeoff
            width:        Math.max(_takeoffLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * 4, _actionPillH * 2.5)
            height:       _actionPillH
            radius:       height * 0.5
            color:        Qt.rgba(0.1, 0.44, 0.73, 0.18)
            border.color: _colorHorizon
            border.width: 1.5
            Text {
                id: _takeoffLabel; anchors.centerIn: parent; text: qsTr("TAKEOFF")
                color: _colorHorizon; font.pixelSize: _actionFontSz
                font.weight: Font.Medium; font.letterSpacing: 2
            }
            MouseArea { anchors.fill: parent; onClicked: { flightActionsBar._gc.closeAll(); flightActionsBar._gc.confirmAction(flightActionsBar._gc.actionTakeoff) } }
        }

        // ── LAND ───────────────────────────────────────────────────────────
        Rectangle {
            visible:      flightActionsBar._gc.showLand
            width:        Math.max(_landLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * 4, _actionPillH * 2.5)
            height:       _actionPillH
            radius:       height * 0.5
            color:        Qt.rgba(0.96, 0.62, 0.04, 0.18)
            border.color: _colorWarning
            border.width: 1.5
            Text {
                id: _landLabel; anchors.centerIn: parent; text: qsTr("LAND")
                color: _colorWarning; font.pixelSize: _actionFontSz
                font.weight: Font.Medium; font.letterSpacing: 2
            }
            MouseArea { anchors.fill: parent; onClicked: { flightActionsBar._gc.closeAll(); flightActionsBar._gc.confirmAction(flightActionsBar._gc.actionLand) } }
        }

        // ── PAUSE ──────────────────────────────────────────────────────────
        Rectangle {
            visible:      flightActionsBar._gc.showPause
            width:        Math.max(_pauseLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * 4, _actionPillH * 2.5)
            height:       _actionPillH
            radius:       height * 0.5
            color:        Qt.rgba(0.55, 0.60, 0.69, 0.15)
            border.color: _colorSubtext
            border.width: 1.5
            Text {
                id: _pauseLabel; anchors.centerIn: parent; text: qsTr("PAUSE")
                color: _colorSubtext; font.pixelSize: _actionFontSz
                font.weight: Font.Medium; font.letterSpacing: 2
            }
            MouseArea { anchors.fill: parent; onClicked: { flightActionsBar._gc.closeAll(); flightActionsBar._gc.confirmAction(flightActionsBar._gc.actionPause) } }
        }

        // ── HOLD ───────────────────────────────────────────────────────────
        Rectangle {
            visible:      flightActionsBar._gc.showHold
            width:        Math.max(_holdLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * 4, _actionPillH * 2.5)
            height:       _actionPillH
            radius:       height * 0.5
            color:        Qt.rgba(0.0, 0.83, 0.67, 0.12)
            border.color: _colorSignal
            border.width: 1.5
            Text {
                id: _holdLabel; anchors.centerIn: parent; text: qsTr("HOLD")
                color: _colorSignal; font.pixelSize: _actionFontSz
                font.weight: Font.Medium; font.letterSpacing: 2
            }
            MouseArea { anchors.fill: parent; onClicked: { flightActionsBar._gc.closeAll(); flightActionsBar._gc.confirmAction(flightActionsBar._gc.actionHold) } }
        }
    }   // flightActionsBar

    // ════════════════════════════════════════════════════════════════════════
    // RTL EMERGENCY BUTTON — bottom-right, dedicated, always-visible
    // Separated from action bar so it can never be confused with ARM/LAND
    // 64px circular target — glove/sunlight compliant
    // ════════════════════════════════════════════════════════════════════════
    Rectangle {
        id: _rtlEmergencyBtn
        anchors.right:        parent.right
        anchors.rightMargin:  parentToolInsets.rightEdgeBottomInset + _margins * 2
        anchors.bottom:       parent.bottom
        anchors.bottomMargin: parentToolInsets.bottomEdgeCenterInset + _margins * 2.5

        width:   Math.max(ScreenTools.defaultFontPixelHeight * 5, 64)
        height:  width
        radius:  width * 0.5
        z:       QGroundControl.zOrderWidgets

        // Show RTL only when airborne or naturally eligible
        visible: _vehicleActive && (_activeVehicle.flying || globals.guidedControllerFlyView.showRTL)

        // Pulse when airborne to draw attention
        property bool _airborne: _vehicleActive && _activeVehicle.flying
        color: _rtlBtnMa.containsMouse
               ? Qt.rgba(0.85, 0.08, 0.08, 1.0)
               : Qt.rgba(0.69, 0.08, 0.08, 0.95)

        // Outer glow ring
        Rectangle {
            anchors.centerIn: parent
            width:   parent.width + 6
            height:  width
            radius:  width * 0.5
            color:   "transparent"
            border.color: Qt.rgba(0.94, 0.27, 0.27, 0.5)
            border.width: 2
        }

        Column {
            anchors.centerIn: parent
            spacing: 2
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text:  "⬆"
                color: "#FFFFFF"
                font.pixelSize: _actionFontSz * 1.1
                font.weight:    Font.Bold
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text:  qsTr("RTL")
                color: "#FFFFFF"
                font.pixelSize: _actionFontSz * 0.9
                font.weight:    Font.Bold
                font.letterSpacing: 2.5
            }
        }

        MouseArea {
            id:           _rtlBtnMa
            anchors.fill: parent
            hoverEnabled: true
            onClicked: {
                globals.guidedControllerFlyView.closeAll()
                globals.guidedControllerFlyView.confirmAction(globals.guidedControllerFlyView.actionRTL)
            }
        }
    }

    // ════════════════════════════════════════════════════════════════════════
    // FLIGHT INSIGHTS PANEL — toggled from status dock tap
    // ════════════════════════════════════════════════════════════════════════
    property bool _insightsPanelOpen: false

    MouseArea {
        anchors.fill:            statusDock
        z:                       statusDock.z + 1
        propagateComposedEvents: true
        onClicked: {
            _insightsPanelOpen = !_insightsPanelOpen
            mouse.accepted = false
        }
    }

    Loader {
        id:                       insightsPanel
        source:                   "qrc:/qml/QGroundControl/FlightDisplay/TaraFlightInsights.qml"
        active:                   _insightsPanelOpen && _vehicleActive
        anchors.top:              missionProgressStrip.visible ? missionProgressStrip.bottom : statusDock.bottom
        anchors.topMargin:        _margins
        anchors.horizontalCenter: statusDock.horizontalCenter
        width:                    ScreenTools.defaultFontPixelWidth * 38
        height:                   ScreenTools.defaultFontPixelHeight * 22
        z:                        QGroundControl.zOrderTopMost
    }

    // ════════════════════════════════════════════════════════════════════════
    // Reusable components
    // ════════════════════════════════════════════════════════════════════════

    component TaraStatusChip: Item {
        property string iconText:   ""
        property color  iconColor:  _colorSubtext
        property string valueText:  "—"
        property color  valueColor: _colorText
        signal chipClicked()

        implicitWidth:  chipRow.implicitWidth
        implicitHeight: chipRow.implicitHeight

        Row {
            id: chipRow
            spacing: ScreenTools.defaultFontPixelWidth * 0.5
            anchors.verticalCenter: parent.verticalCenter
            Text { text: iconText;  color: iconColor;  font.pixelSize: ScreenTools.defaultFontPixelHeight * 0.88; anchors.verticalCenter: parent.verticalCenter }
            Text { text: valueText; color: valueColor; font.pixelSize: ScreenTools.defaultFontPixelHeight * 0.88; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
        }
        MouseArea { anchors.fill: parent; onClicked: parent.chipClicked() }
    }

    component TaraDivider: Rectangle {
        width:  1
        height: ScreenTools.defaultFontPixelHeight * 1.4
        color:  Qt.rgba(1, 1, 1, 0.12)
        anchors.verticalCenter: parent.verticalCenter
    }

    component TaraDataLabel: Column {
        property string label: ""
        property string value: "—"
        spacing: 1
        Text { text: label; color: _colorSubtext; font.pixelSize: ScreenTools.smallFontPixelSize * 0.85; font.letterSpacing: 1 }
        Text { text: value; color: _colorText;    font.pixelSize: ScreenTools.smallFontPixelSize; font.weight: Font.Medium }
    }

    component TaraHealthDot: Row {
        property string label:   ""
        property bool   healthy: false
        spacing: ScreenTools.defaultFontPixelWidth * 0.2
        Text { text: label; color: _colorSubtext; font.pixelSize: ScreenTools.smallFontPixelSize * 0.75; font.letterSpacing: 0.8; anchors.verticalCenter: parent.verticalCenter }
        Rectangle { width: ScreenTools.defaultFontPixelHeight * 0.45; height: width; radius: width * 0.5; color: healthy ? _colorSignal : _colorAlert; anchors.verticalCenter: parent.verticalCenter }
    }

}   // _root
