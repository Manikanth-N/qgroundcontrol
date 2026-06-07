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
    property real _actionPillH:  ScreenTools.defaultFontPixelHeight * 2.6
    property real _actionFontSz: ScreenTools.defaultFontPixelHeight * 0.95

    // Sidebar width mirror — used to anchor status dock past sidebar
    readonly property real _sidebarW: Math.max(ScreenTools.defaultFontPixelWidth * 8, 72)
    readonly property real _fh:       ScreenTools.defaultFontPixelHeight

    // Status dock height — taller when vehicle connected (room for sensor dots)
    readonly property real _statusDockH: _fh * (_vehicleActive ? 5.5 : 3.2)

    // ── Rolling 2-minute battery drain tracker ────────────────────────────────
    property var  _battHistory:       []
    property real _battMinutesRemain: -1

    Timer {
        id: _battTracker
        interval: 10000   // sample every 10 seconds
        repeat:   true
        running:  _vehicleActive && _activeVehicle !== null && _activeVehicle.armed
        onTriggered: {
            if (!_vehicleActive) return
            var pct = _activeVehicle.battery.percentRemaining.rawValue
            if (pct < 0) return
            var now = Date.now()
            _battHistory.push({ ts: now, pct: pct })
            // Keep last 2 minutes
            var cutoff = now - 120000
            _battHistory = _battHistory.filter(function(s) { return s.ts >= cutoff })
            // Need at least 3 samples for meaningful rate
            if (_battHistory.length < 3) return
            var oldest   = _battHistory[0]
            var elapsedM = (now - oldest.ts) / 60000
            var drained  = oldest.pct - pct
            if (elapsedM > 0 && drained > 0) {
                var ratePerMin     = drained / elapsedM
                var usableRemain   = pct - 10   // keep 10% RTL reserve
                _battMinutesRemain = usableRemain / ratePerMin
            }
        }
    }

    Connections {
        target:               _activeVehicle
        ignoreUnknownSignals: true
        onArmedChanged: {
            if (_activeVehicle && !_activeVehicle.armed) {
                _battHistory       = []
                _battMinutesRemain = -1
            }
        }
    }

    // ── Battery at landing estimate (mission mode) ────────────────────────────
    property real _battAtLanding: {
        if (!_missionActive || _battMinutesRemain < 0 || !_vehicleActive) return -1
        if (!_missionController) return -1
        var remainFrac = (_missionTotal - _missionCurrent) / Math.max(1, _missionTotal)
        var totalMin   = _missionController.missionFlightStatus
                         ? _missionController.missionFlightStatus.totalTime / 60 : -1
        if (totalMin < 0 || totalMin < 0.01) return -1
        var remainMin  = totalMin * remainFrac
        var pct        = _activeVehicle.battery.percentRemaining.rawValue
        var usable     = pct - 10
        var ratePerMin = usable / _battMinutesRemain
        return Math.max(0, pct - (ratePerMin * remainMin))
    }

    // ── Alert watchers — fire into mainWindow.alertSystem ─────────────────────
    // Properties named without underscore prefix so QML onChange handlers are valid
    property real battPctMonitor: (_vehicleActive && _activeVehicle && _activeVehicle.battery && _activeVehicle.battery.percentRemaining)
                                   ? _activeVehicle.battery.percentRemaining.rawValue : -1
    onBattPctMonitorChanged: {
        var AS = mainWindow.alertSystem
        if (!AS) return
        var p = battPctMonitor
        if (!_vehicleActive || p < 0)  { AS.clearTag("battery"); return }
        if      (p < 10)  AS.add(AS.critical, "Battery " + Math.round(p) + "% · Return to Home immediately", "RTL", "battery")
        else if (p < 15)  AS.add(AS.warning,  "Battery " + Math.round(p) + "% · Return recommended",        "RTL", "battery")
        else if (p < 25)  AS.add(AS.caution,  "Battery " + Math.round(p) + "% · Monitor consumption",       "",    "battery")
        else              AS.clearTag("battery")
    }

    property int gpsCntMonitor: _vehicleActive ? _activeVehicle.gps.count.rawValue : -1
    onGpsCntMonitorChanged: {
        var AS = mainWindow.alertSystem
        if (!AS) return
        var c = gpsCntMonitor
        if (!_vehicleActive || c < 0) { AS.clearTag("gps"); return }
        if      (c < 6)  AS.add(AS.warning,  "GPS " + c + " sat · Position accuracy degraded", "", "gps")
        else if (c < 9)  AS.add(AS.caution,  "GPS " + c + " sat · Monitor satellite count",    "", "gps")
        else             AS.clearTag("gps")
    }

    property int rssiMonitor: _vehicleActive ? _activeVehicle.telemetryLRSSI : 0
    onRssiMonitorChanged: {
        var AS = mainWindow.alertSystem
        if (!AS) return
        var r = rssiMonitor
        if (!_vehicleActive || r === 0) { AS.clearTag("link"); return }
        if      (r < -90) AS.add(AS.critical, "Link signal critical · " + r + " dBm",  "", "link")
        else if (r < -85) AS.add(AS.warning,  "Link weak · " + r + " dBm",              "", "link")
        else if (r < -75) AS.add(AS.caution,  "Link marginal · " + r + " dBm",          "", "link")
        else              AS.clearTag("link")
    }

    // ── Phase 7A: Readiness score (0–100) ────────────────────────────────────
    property int _readinessScore: {
        if (!_vehicleActive || !_activeVehicle) return 0
        var score = 0
        if (_activeVehicle.battery && _activeVehicle.battery.percentRemaining) {
            var batt = _activeVehicle.battery.percentRemaining.rawValue
            if      (batt >= 50) score += 30
            else if (batt >= 20) score += 15
        }
        if (_activeVehicle.gps && _activeVehicle.gps.count) {
            var gps = _activeVehicle.gps.count.rawValue
            if      (gps >= 10) score += 25
            else if (gps >= 6)  score += 12
        }
        if (_activeVehicle.sensorsHealthBits !== undefined) {
            var bits    = _activeVehicle.sensorsHealthBits
            var gyroOk  = (bits & Vehicle.SysStatusSensor3dGyro)  !== 0
            var accelOk = (bits & Vehicle.SysStatusSensor3dAccel) !== 0
            var gpsSnOk = (bits & Vehicle.SysStatusSensorGPS)     !== 0
            if      (gyroOk && accelOk && gpsSnOk) score += 30
            else if (gyroOk && accelOk)            score += 15
        }
        var rssi = _activeVehicle.telemetryLRSSI
        if      (rssi === 0 || rssi >= -75) score += 15
        else if (rssi >= -85)               score += 8
        return score
    }

    property string _readinessLabel: {
        if (!_vehicleActive)        return "CONNECT AIRCRAFT"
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
                                ? (statusDock.y + statusDock.height
                                   + (_missionActive ? missionProgressStrip.height + _margins : 0)
                                   + _margins)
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
    // OPERATIONS CENTER — full-width status dock with 5 adaptive cells
    // Replaces 9 scattered chips with a structured, 2-second-readable strip.
    // ════════════════════════════════════════════════════════════════════════
    Rectangle {
        id: statusDock
        anchors.top:        parent.top
        anchors.topMargin:  _margins + parentToolInsets.topEdgeCenterInset
        anchors.left:       parent.left
        anchors.leftMargin: _sidebarW + _margins
        anchors.right:      parent.right
        anchors.rightMargin: _margins
        height:             _statusDockH
        radius:             _fh * 0.5
        color:              Qt.rgba(0.07, 0.11, 0.15, 0.88)
        border.color:       Qt.rgba(1, 1, 1, 0.06)
        border.width:       1
        visible:            true
        z:                  QGroundControl.zOrderTopMost

        // Alert severity border — pulses for CRITICAL
        readonly property int  _sev:        mainWindow.alertSystem ? mainWindow.alertSystem.highestSeverity : -1
        readonly property bool _isCritical: _sev >= 3

        Rectangle {
            id: _severityBorder
            anchors.fill: parent
            radius:       parent.radius
            color:        "transparent"
            border.width: parent._sev >= 1 ? 1.5 : 0
            border.color: {
                if (parent._sev >= 3) return "#EF4444"
                if (parent._sev >= 2) return "#F97316"
                if (parent._sev >= 1) return "#F59E0B"
                return "transparent"
            }
            opacity: _pulse

            property real _pulse: 1.0
            SequentialAnimation on _pulse {
                running: statusDock._isCritical
                loops:   Animation.Infinite
                NumberAnimation { to: 1.0; duration: 400; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.3; duration: 400; easing.type: Easing.InOutSine }
                onRunningChanged: { if (!running) _severityBorder._pulse = 1.0 }
            }
        }

        TaraStatusStrip {
            anchors.fill:    parent
            anchors.margins: _fh * 0.2
            activeVehicle:    _activeVehicle
            vehicleActive:    _vehicleActive
            battMinutesRemain: _battMinutesRemain
            missionActive:    _missionActive
            missionCurrent:   _missionCurrent
            missionTotal:     _missionTotal
            battAtLanding:    _battAtLanding
        }
    }   // statusDock

    // Critical battery banner removed — CRITICAL alert now fires via TaraAlertStrip
    // in TaraMainRootWindow (persistent across all views, with RTL action button).

    // Invisible spacer — id referenced by missionProgressStrip for anchoring
    Item { id: _critBattBanner; anchors.top: statusDock.bottom; height: 0; visible: false }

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
