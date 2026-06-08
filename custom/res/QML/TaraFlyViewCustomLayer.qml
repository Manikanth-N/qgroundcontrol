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
    // First battery fact group — access via batteries.get(0), not .battery
    readonly property var _batt0: (_vehicleActive && _activeVehicle && _activeVehicle.batteries.count > 0)
                                   ? _activeVehicle.batteries.get(0) : null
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
            if (!_vehicleActive || !_batt0 || !_batt0.percentRemaining) return
            var pct = _batt0.percentRemaining.rawValue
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
        if (!_batt0 || !_batt0.percentRemaining) return -1
        var pct        = _batt0.percentRemaining.rawValue
        var usable     = pct - 10
        var ratePerMin = usable / _battMinutesRemain
        return Math.max(0, pct - (ratePerMin * remainMin))
    }

    // ── Alert watchers — fire into mainWindow.alertSystem ─────────────────────
    // Properties named without underscore prefix so QML onChange handlers are valid
    property real battPctMonitor: (_batt0 && _batt0.percentRemaining)
                                   ? _batt0.percentRemaining.rawValue : -1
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

    property int gpsCntMonitor: (_vehicleActive && _activeVehicle && _activeVehicle.gps && _activeVehicle.gps.count)
                                ? _activeVehicle.gps.count.rawValue : -1
    onGpsCntMonitorChanged: {
        var AS = mainWindow.alertSystem
        if (!AS) return
        var c = gpsCntMonitor
        if (!_vehicleActive || c < 0) { AS.clearTag("gps"); return }
        if      (c < 6)  AS.add(AS.warning,  "GPS " + c + " satellites · Position accuracy degraded", "", "gps")
        else if (c < 9)  AS.add(AS.caution,  "GPS " + c + " satellites · Monitor satellite count",    "", "gps")
        else             AS.clearTag("gps")
    }

    property int rssiMonitor: _vehicleActive ? _activeVehicle.telemetryLRSSI : 0
    onRssiMonitorChanged: {
        var AS = mainWindow.alertSystem
        if (!AS) return
        var r = rssiMonitor
        if (!_vehicleActive || r === 0) { AS.clearTag("link"); return }
        if      (r < -90) AS.add(AS.critical, "Flight link critical · " + r + " dBm",  "", "link")
        else if (r < -85) AS.add(AS.warning,  "Flight link weak · " + r + " dBm",      "", "link")
        else if (r < -75) AS.add(AS.caution,  "Flight link marginal · " + r + " dBm",  "", "link")
        else              AS.clearTag("link")
    }

    // ── Readiness score (4 pillars, 0–100) ───────────────────────────────────
    // Kept for legacy reference; TaraStatusStrip computes and displays readiness.
    property int _readinessScore: {
        if (!_vehicleActive || !_activeVehicle) return 0
        var score = 0
        // Battery (30pts)
        if (_batt0 && _batt0.percentRemaining) {
            var batt = _batt0.percentRemaining.rawValue
            if      (batt >= 50) score += 30
            else if (batt >= 20) score += 15
        }
        // Navigation (30pts): GPS lock quality + satellite count
        if (_activeVehicle.gps) {
            var lck = _activeVehicle.gps.lock  ? _activeVehicle.gps.lock.rawValue  : 0
            var cnt = _activeVehicle.gps.count ? _activeVehicle.gps.count.rawValue : 0
            if      (lck >= 3 && cnt >= 8) score += 30
            else if (lck >= 3 && cnt >= 5) score += 20
            else if (lck >= 2)             score += 10
        }
        // Sensors (25pts): GPS 3D fix proves EKF operational → core sensors healthy
        if (_activeVehicle.gps) {
            var sLck = _activeVehicle.gps.lock ? _activeVehicle.gps.lock.rawValue : 0
            if      (sLck >= 3) score += 25
            else if (sLck >= 2) score += 12
            else if (_activeVehicle.sensorsHealthBits !== undefined) {
                var bits = _activeVehicle.sensorsHealthBits
                var n = ((bits & Vehicle.SysStatusSensor3dGyro)           !== 0 ? 1 : 0)
                      + ((bits & Vehicle.SysStatusSensor3dAccel)          !== 0 ? 1 : 0)
                      + ((bits & Vehicle.SysStatusSensorAbsolutePressure) !== 0 ? 1 : 0)
                      + ((bits & Vehicle.SysStatusSensorAHRS)             !== 0 ? 1 : 0)
                if      (n >= 3) score += 15
                else if (n >= 2) score += 8
            }
        }
        // Flight link (15pts)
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

    // ── Mission state ─────────────────────────────────────────────────────────
    property var  _missionController: globals.planMasterControllerFlyView
                                       ? globals.planMasterControllerFlyView.missionController
                                       : null
    // missionItemCount: populated when GCS syncs from vehicle in FlyView.
    // missionFlightMode: firmware-independent "Auto" equivalent; triggers sync automatically.
    property int  _missionTotal:   _missionController
                                    ? Math.max(0, _missionController.missionItemCount) : 0
    property int  _missionCurrent: _vehicleActive ? _activeVehicle.missionItemCurrentIndex : 0
    // missionActive: armed in Auto/mission flight mode.
    // ArduCopter 4.7+ StandardModes API returns "AUTO" (uppercase) or "Mission" for custom_mode=3.
    // Legacy plugin returns "Auto". Use toLowerCase() to match regardless of casing.
    // TEST MODE: temporarily using just _vehicleActive for Zone 3 click testing
    property bool _missionActive: _vehicleActive

    // Mission progress fraction (0.0–1.0), clamped
    readonly property real _missionFrac: (_missionTotal > 0)
        ? Math.min(1.0, Math.max(0.0, _missionCurrent / _missionTotal)) : 0.0

    // Total mission distance and remaining (metres)
    readonly property real _missionDistTotal: (_missionController && _missionController.missionDistance > 0)
        ? _missionController.missionDistance : -1
    readonly property real _missionDistRemain: (_missionDistTotal > 0)
        ? _missionDistTotal * (1.0 - _missionFrac) : -1

    // Total mission time and remaining (seconds)
    readonly property real _missionTimeTotal: (_missionController && _missionController.missionTime > 0)
        ? _missionController.missionTime : -1
    readonly property real _missionTimeRemain: (_missionTimeTotal > 0)
        ? _missionTimeTotal * (1.0 - _missionFrac) : -1

    // ── Mission Confidence Engine (Phase 9A P1.5) ────────────────────────────
    // 6-factor model: Battery(30) + GPS(20) + Link(15) + Wind(10) + Progress(15) + DrainTrend(10) = 100

    // Factor 1: Battery projection — how much left at mission completion (30 pts)
    readonly property int _battProjScore: {
        if (!_vehicleActive || !_batt0 || !_batt0.percentRemaining) return 0
        var bal = _battAtLanding
        if (bal >= 0) {
            if (bal >= 30) return 30
            if (bal >= 20) return 24
            if (bal >= 15) return 18
            if (bal >= 10) return 10
            if (bal >= 5)  return 5
            return 0
        }
        // No drain history yet — conservative proxy via current battery (capped at 20)
        var p = _batt0.percentRemaining.rawValue
        if (p < 0)  return 0
        if (p >= 60) return 20
        if (p >= 40) return 14
        if (p >= 20) return 7
        return 0
    }

    // Factor 2: GPS quality — lock level and satellite count (20 pts)
    readonly property int _gpsConfScore: {
        if (!_vehicleActive || !_activeVehicle || !_activeVehicle.gps) return 0
        var lck = _activeVehicle.gps.lock  ? _activeVehicle.gps.lock.rawValue  : 0
        var cnt = _activeVehicle.gps.count ? _activeVehicle.gps.count.rawValue : 0
        if (lck >= 3 && cnt >= 10) return 20
        if (lck >= 3 && cnt >= 8)  return 16
        if (lck >= 3 && cnt >= 6)  return 12
        if (lck >= 3)              return 8
        if (lck >= 2)              return 5
        return 0
    }

    // Factor 3: Flight link quality — telemetry RSSI (15 pts)
    readonly property int _linkConfScore: {
        if (!_vehicleActive) return 0
        var r = _activeVehicle.telemetryLRSSI
        if (r === 0 || r >= -70) return 15
        if (r >= -75)            return 13
        if (r >= -80)            return 9
        if (r >= -85)            return 4
        return 0
    }

    // Factor 4: Wind severity — high wind reduces mission completion confidence (10 pts)
    readonly property int _windScore: {
        if (!_vehicleActive || !_activeVehicle || !_activeVehicle.wind || !_activeVehicle.wind.speed) return 7
        var spd = _activeVehicle.wind.speed.rawValue
        if (spd < 0)  return 7   // no data — optimistic default
        if (spd < 4)  return 10
        if (spd < 7)  return 8
        if (spd < 10) return 5
        if (spd < 14) return 2
        return 0
    }

    // Factor 5: Mission progress — closer to done = higher completion confidence (15 pts)
    readonly property int _progressScore: {
        var f = _missionFrac
        if (f >= 0.90) return 15
        if (f >= 0.75) return 12
        if (f >= 0.60) return 10
        if (f >= 0.45) return 8
        if (f >= 0.30) return 6
        if (f >= 0.15) return 4
        return 2
    }

    // Factor 6: Drain trend — detects accelerating battery consumption (10 pts)
    // Splits _battHistory into halves and compares early vs late drain rate.
    readonly property int _drainTrendScore: {
        if (_battHistory.length < 4) return 7   // insufficient data — optimistic default
        var mid   = Math.floor(_battHistory.length / 2)
        var first = _battHistory.slice(0, mid)
        var last  = _battHistory.slice(mid)
        var e1 = (first[first.length - 1].ts - first[0].ts) / 60000
        var d1 = first[0].pct - first[first.length - 1].pct
        if (e1 <= 0) return 7
        var r1 = d1 / e1
        var e2 = (last[last.length - 1].ts - last[0].ts) / 60000
        var d2 = last[0].pct - last[last.length - 1].pct
        if (e2 <= 0 || r1 <= 0) return 7
        var accel = (d2 / e2 - r1) / r1   // relative acceleration
        if (accel <= 0.05) return 10
        if (accel <= 0.15) return 7
        if (accel <= 0.30) return 4
        return 0
    }

    // Composite confidence (0–100). Cap at 84 without confirmed drain history to
    // prevent HIGH/GOOD ratings before the battery trend is established.
    readonly property int _missionConfidence: {
        if (!_missionActive) return 0
        var raw = _battProjScore + _gpsConfScore + _linkConfScore + _windScore + _progressScore + _drainTrendScore
        if (_battAtLanding < 0 && raw > 84) return 84
        return Math.min(100, raw)
    }

    readonly property string _confidenceLabel: {
        var c = _missionConfidence
        if (c >= 95) return "HIGH"
        if (c >= 75) return "GOOD"
        if (c >= 50) return "CAUTION"
        return "CRITICAL"
    }

    readonly property color _confidenceColor: {
        var c = _missionConfidence
        if (c >= 95) return _colorSignal
        if (c >= 75) return "#4ADE80"
        if (c >= 50) return _colorWarning
        return _colorAlert
    }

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

    // ── Survey Overlay — mission decision strip ───────────────────────────────
    // Shows only when a mission is active. Answers 5 pilot decisions in ≤3s scan:
    // 1. Can I finish? (verdict badge)  2. Battery at completion  3. Progress %
    // 4. Active route point  5. Time remaining
    Item {
        id:      missionProgressStrip
        visible: _missionActive
        anchors.top:              statusDock.bottom
        anchors.topMargin:        _margins * 0.5
        anchors.horizontalCenter: statusDock.horizontalCenter
        width:                    statusDock.width
        height:                   _fh * 4.4
        z:                        QGroundControl.zOrderTopMost

        // Confidence colour — drives border, fill bar, and Zone 3 display
        readonly property color _vColor: _missionActive ? _confidenceColor : Qt.rgba(0.55, 0.6, 0.69, 0.7)

        // Background card
        Rectangle {
            anchors.fill: parent
            radius:        _fh * 0.55
            color:         Qt.rgba(0.04, 0.07, 0.12, 0.88)
            border.color:  parent._vColor
            border.width:  1
        }

        // ── Progress fill bar (full-width, bottom of card) ────────────────
        Item {
            id: _bar
            anchors.left:         parent.left
            anchors.right:        parent.right
            anchors.bottom:       parent.bottom
            anchors.leftMargin:   2
            anchors.rightMargin:  2
            anchors.bottomMargin: 2
            height: _fh * 0.38
            clip: true

            Rectangle {
                anchors.fill: parent
                radius: _fh * 0.35
                color: Qt.rgba(1, 1, 1, 0.06)
            }
            Rectangle {
                width:  parent.width * _missionFrac
                height: parent.height
                radius: _fh * 0.35
                color:  missionProgressStrip._vColor
                opacity: 0.55
                Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
            }
        }

        // ── Three-zone layout ──────────────────────────────────────────────
        Row {
            anchors.left:         parent.left
            anchors.right:        parent.right
            anchors.top:          parent.top
            anchors.bottom:       _bar.top
            anchors.margins:      _fh * 0.5
            anchors.bottomMargin: _fh * 0.25

            // ── Zone 1 (left 38%): Progress % ─────────────────────────────
            Item {
                width:  parent.width * 0.38
                height: parent.height

                Column {
                    anchors.centerIn: parent
                    spacing: _fh * 0.1

                    // Big percentage — primary visual anchor
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text:           Math.round(_missionFrac * 100) + "%"
                        color:          _colorText
                        font.pixelSize: _fh * 1.7
                        font.weight:    Font.Medium
                    }

                    // Progress bar (compact, horizontal)
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width:  _fh * 5.5
                        height: _fh * 0.32

                        Rectangle {
                            anchors.fill: parent
                            radius: height * 0.5
                            color: Qt.rgba(1, 1, 1, 0.08)
                        }
                        Rectangle {
                            width:  parent.width * _missionFrac
                            height: parent.height
                            radius: parent.radius
                            color:  missionProgressStrip._vColor
                            Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                        }
                    }

                    // Sub-label
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text:           "MISSION"
                        color:          Qt.rgba(0.55, 0.6, 0.69, 0.5)
                        font.pixelSize: ScreenTools.smallFontPixelSize * 0.78
                        font.letterSpacing: 1.0
                    }
                }
            }

            // Divider
            Rectangle {
                width:   1
                height:  parent.height * 0.7
                anchors.verticalCenter: parent.verticalCenter
                color:   Qt.rgba(1, 1, 1, 0.07)
            }

            // ── Zone 2 (centre 30%): Route Point + Time ───────────────────
            Item {
                width:  parent.width * 0.30
                height: parent.height

                Column {
                    anchors.centerIn: parent
                    spacing: _fh * 0.15

                    // Route point — answers "which segment?"
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: {
                            var cur = Math.max(0, _missionCurrent)
                            var tot = Math.max(1, _missionTotal)
                            return "RP " + cur + " / " + tot
                        }
                        color:          _colorText
                        font.pixelSize: _fh * 1.05
                        font.weight:    Font.Medium
                    }

                    // Time remaining
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: {
                            if (_missionTimeRemain <= 0) return "—"
                            var s = Math.round(_missionTimeRemain)
                            var m = Math.floor(s / 60)
                            var ss = s - m * 60
                            return m + ":" + (ss < 10 ? "0" : "") + ss + " left"
                        }
                        color:          _colorSubtext
                        font.pixelSize: _fh * 0.82
                    }
                }
            }

            // Divider
            Rectangle {
                width:   1
                height:  parent.height * 0.7
                anchors.verticalCenter: parent.verticalCenter
                color:   Qt.rgba(1, 1, 1, 0.07)
            }

            // ── Zone 3 (right 32%): Mission Confidence ────────────────────
            Item {
                id:     _zone3
                width:  parent.width - (parent.width * 0.38) - (parent.width * 0.30) - 2
                height: parent.height

                onWidthChanged:  Qt.callLater(function() { console.log("TARA Zone3 SETTLED: width=" + width + " height=" + height + " mapToGlobal=" + _zone3.mapToGlobal(0,0).x + "," + _zone3.mapToGlobal(0,0).y + " parent.width=" + parent.width + " fh=" + _fh + " sidebarW=" + _sidebarW + " margins=" + _margins + " statusDock.width=" + statusDock.width) })

                // DEBUG: visible bounds
                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(1, 0, 0, 0.25)
                    visible: true
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered:  console.log("TARA Zone3 HOVER ENTERED mapToGlobal=" + _zone3.mapToGlobal(0,0).x + "," + _zone3.mapToGlobal(0,0).y + " size=" + _zone3.width + "x" + _zone3.height)
                    onPressed:  console.log("TARA Zone3 PRESSED at " + mouse.x + "," + mouse.y)
                    onClicked: {
                        console.log("TARA Zone3 clicked w=" + _zone3.width + " h=" + _zone3.height)
                        confidencePopup.opened ? confidencePopup.close() : confidencePopup.open()
                    }
                    cursorShape: Qt.PointingHandCursor
                }

                Column {
                    anchors.centerIn: parent
                    spacing: _fh * 0.12

                    // Confidence percentage — primary number
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text:           _missionActive ? _missionConfidence + "%" : "—"
                        color:          missionProgressStrip._vColor
                        font.pixelSize: _fh * 1.05
                        font.weight:    Font.Medium
                    }

                    // Confidence label badge (HIGH / GOOD / CAUTION / CRITICAL)
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: _fh * 0.95
                        width:  _confBadgeText.implicitWidth + _fh * 1.2
                        radius: height * 0.5
                        color: {
                            var c = _missionConfidence
                            if (c >= 95) return Qt.rgba(0.0,  0.83, 0.67, 0.15)
                            if (c >= 75) return Qt.rgba(0.29, 0.87, 0.50, 0.12)
                            if (c >= 50) return Qt.rgba(0.96, 0.62, 0.04, 0.15)
                            if (c > 0)   return Qt.rgba(0.94, 0.27, 0.27, 0.18)
                            return Qt.rgba(0.55, 0.6, 0.69, 0.12)
                        }
                        border.color: missionProgressStrip._vColor
                        border.width: 1

                        Text {
                            id: _confBadgeText
                            anchors.centerIn: parent
                            text:           _missionActive ? _confidenceLabel : "ESTIMATING"
                            color:          missionProgressStrip._vColor
                            font.pixelSize: ScreenTools.smallFontPixelSize * 0.82
                            font.weight:    Font.Medium
                            font.letterSpacing: 0.8
                        }
                    }

                    // Sub-label + expand hint
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: _fh * 0.2
                        Text {
                            text:           "MISSION CONF"
                            color:          Qt.rgba(0.55, 0.6, 0.69, 0.5)
                            font.pixelSize: ScreenTools.smallFontPixelSize * 0.72
                            font.letterSpacing: 0.8
                        }
                        Text {
                            text:           "▾"
                            color:          Qt.rgba(0.55, 0.6, 0.69, 0.38)
                            font.pixelSize: ScreenTools.smallFontPixelSize * 0.72
                        }
                    }
                }
            }
        }
    }

    // ── Mission Confidence breakdown popup (tap Zone 3 to open) ─────────────
    Popup {
        id:          confidencePopup
        parent:      _root
        width:       _fh * 21
        padding:     _fh * 0.85
        x:           (parent.width  - width)  * 0.5
        y:           missionProgressStrip.y + missionProgressStrip.height + _margins * 2
        modal:       true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: Rectangle {
            color:        Qt.rgba(0.04, 0.07, 0.12, 0.96)
            radius:       _fh * 0.6
            border.color: _confidenceColor
            border.width: 1
        }

        contentItem: Column {
            spacing: _fh * 0.45
            width:   confidencePopup.width - confidencePopup.padding * 2

            // Header: label left, score right
            Item {
                width:  parent.width
                height: _popHdrScore.implicitHeight + _fh * 0.1
                Text {
                    anchors.left:           parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text:           "MISSION CONFIDENCE"
                    color:          _colorSubtext
                    font.pixelSize: ScreenTools.smallFontPixelSize * 0.78
                    font.letterSpacing: 1.2
                    font.weight:    Font.Medium
                }
                Text {
                    id: _popHdrScore
                    anchors.right:          parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text:           _missionConfidence + "%  " + _confidenceLabel
                    color:          _confidenceColor
                    font.pixelSize: ScreenTools.smallFontPixelSize * 0.78
                    font.weight:    Font.Bold
                }
            }

            Rectangle { width: parent.width; height: 1; color: Qt.rgba(1,1,1,0.08) }

            // Factor rows (label | fill bar | +score)
            Column {
                width:   parent.width
                spacing: _fh * 0.28

                // Battery
                Row {
                    width: parent.width; spacing: _fh * 0.4
                    Text { width: _fh*5.8; text: "Battery";     color: _colorSubtext; font.pixelSize: ScreenTools.smallFontPixelSize * 0.82 }
                    Item {
                        width: parent.width - _fh*5.8 - _fh*2.6 - parent.spacing*2
                        height: _fh * 0.5; anchors.verticalCenter: parent.verticalCenter
                        Rectangle { anchors.fill: parent; radius: height*0.5; color: Qt.rgba(1,1,1,0.07) }
                        Rectangle {
                            width: parent.width * Math.min(1.0, _battProjScore / 30)
                            height: parent.height; radius: height*0.5; opacity: 0.75
                            color: _battProjScore >= 24 ? _colorSignal : _battProjScore >= 12 ? _colorWarning : _colorAlert
                            Behavior on width { NumberAnimation { duration: 300 } }
                        }
                    }
                    Text { width: _fh*2.6; text: "+" + _battProjScore;   color: _colorText; font.pixelSize: ScreenTools.smallFontPixelSize*0.82; font.weight: Font.Medium; horizontalAlignment: Text.AlignRight }
                }

                // GPS
                Row {
                    width: parent.width; spacing: _fh * 0.4
                    Text { width: _fh*5.8; text: "GPS";         color: _colorSubtext; font.pixelSize: ScreenTools.smallFontPixelSize * 0.82 }
                    Item {
                        width: parent.width - _fh*5.8 - _fh*2.6 - parent.spacing*2
                        height: _fh * 0.5; anchors.verticalCenter: parent.verticalCenter
                        Rectangle { anchors.fill: parent; radius: height*0.5; color: Qt.rgba(1,1,1,0.07) }
                        Rectangle {
                            width: parent.width * Math.min(1.0, _gpsConfScore / 20)
                            height: parent.height; radius: height*0.5; opacity: 0.75
                            color: _gpsConfScore >= 16 ? _colorSignal : _gpsConfScore >= 10 ? _colorWarning : _colorAlert
                            Behavior on width { NumberAnimation { duration: 300 } }
                        }
                    }
                    Text { width: _fh*2.6; text: "+" + _gpsConfScore;    color: _colorText; font.pixelSize: ScreenTools.smallFontPixelSize*0.82; font.weight: Font.Medium; horizontalAlignment: Text.AlignRight }
                }

                // Link
                Row {
                    width: parent.width; spacing: _fh * 0.4
                    Text { width: _fh*5.8; text: "Link";        color: _colorSubtext; font.pixelSize: ScreenTools.smallFontPixelSize * 0.82 }
                    Item {
                        width: parent.width - _fh*5.8 - _fh*2.6 - parent.spacing*2
                        height: _fh * 0.5; anchors.verticalCenter: parent.verticalCenter
                        Rectangle { anchors.fill: parent; radius: height*0.5; color: Qt.rgba(1,1,1,0.07) }
                        Rectangle {
                            width: parent.width * Math.min(1.0, _linkConfScore / 15)
                            height: parent.height; radius: height*0.5; opacity: 0.75
                            color: _linkConfScore >= 12 ? _colorSignal : _linkConfScore >= 7 ? _colorWarning : _colorAlert
                            Behavior on width { NumberAnimation { duration: 300 } }
                        }
                    }
                    Text { width: _fh*2.6; text: "+" + _linkConfScore;   color: _colorText; font.pixelSize: ScreenTools.smallFontPixelSize*0.82; font.weight: Font.Medium; horizontalAlignment: Text.AlignRight }
                }

                // Wind
                Row {
                    width: parent.width; spacing: _fh * 0.4
                    Text { width: _fh*5.8; text: "Wind";        color: _colorSubtext; font.pixelSize: ScreenTools.smallFontPixelSize * 0.82 }
                    Item {
                        width: parent.width - _fh*5.8 - _fh*2.6 - parent.spacing*2
                        height: _fh * 0.5; anchors.verticalCenter: parent.verticalCenter
                        Rectangle { anchors.fill: parent; radius: height*0.5; color: Qt.rgba(1,1,1,0.07) }
                        Rectangle {
                            width: parent.width * Math.min(1.0, _windScore / 10)
                            height: parent.height; radius: height*0.5; opacity: 0.75
                            color: _windScore >= 8 ? _colorSignal : _windScore >= 4 ? _colorWarning : _colorAlert
                            Behavior on width { NumberAnimation { duration: 300 } }
                        }
                    }
                    Text { width: _fh*2.6; text: "+" + _windScore;       color: _colorText; font.pixelSize: ScreenTools.smallFontPixelSize*0.82; font.weight: Font.Medium; horizontalAlignment: Text.AlignRight }
                }

                // Progress
                Row {
                    width: parent.width; spacing: _fh * 0.4
                    Text { width: _fh*5.8; text: "Progress";    color: _colorSubtext; font.pixelSize: ScreenTools.smallFontPixelSize * 0.82 }
                    Item {
                        width: parent.width - _fh*5.8 - _fh*2.6 - parent.spacing*2
                        height: _fh * 0.5; anchors.verticalCenter: parent.verticalCenter
                        Rectangle { anchors.fill: parent; radius: height*0.5; color: Qt.rgba(1,1,1,0.07) }
                        Rectangle {
                            width: parent.width * Math.min(1.0, _progressScore / 15)
                            height: parent.height; radius: height*0.5; opacity: 0.75
                            color: _progressScore >= 12 ? _colorSignal : _progressScore >= 7 ? _colorWarning : _colorAlert
                            Behavior on width { NumberAnimation { duration: 300 } }
                        }
                    }
                    Text { width: _fh*2.6; text: "+" + _progressScore;   color: _colorText; font.pixelSize: ScreenTools.smallFontPixelSize*0.82; font.weight: Font.Medium; horizontalAlignment: Text.AlignRight }
                }

                // Drain Trend
                Row {
                    width: parent.width; spacing: _fh * 0.4
                    Text { width: _fh*5.8; text: "Drain Trend"; color: _colorSubtext; font.pixelSize: ScreenTools.smallFontPixelSize * 0.82 }
                    Item {
                        width: parent.width - _fh*5.8 - _fh*2.6 - parent.spacing*2
                        height: _fh * 0.5; anchors.verticalCenter: parent.verticalCenter
                        Rectangle { anchors.fill: parent; radius: height*0.5; color: Qt.rgba(1,1,1,0.07) }
                        Rectangle {
                            width: parent.width * Math.min(1.0, _drainTrendScore / 10)
                            height: parent.height; radius: height*0.5; opacity: 0.75
                            color: _drainTrendScore >= 8 ? _colorSignal : _drainTrendScore >= 5 ? _colorWarning : _colorAlert
                            Behavior on width { NumberAnimation { duration: 300 } }
                        }
                    }
                    Text { width: _fh*2.6; text: "+" + _drainTrendScore; color: _colorText; font.pixelSize: ScreenTools.smallFontPixelSize*0.82; font.weight: Font.Medium; horizontalAlignment: Text.AlignRight }
                }
            }

            Rectangle { width: parent.width; height: 1; color: Qt.rgba(1,1,1,0.08) }

            // Total row
            Item {
                width:  parent.width
                height: _popTotal.implicitHeight
                Text {
                    anchors.left:           parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text:           "TOTAL"
                    color:          _colorSubtext
                    font.pixelSize: ScreenTools.smallFontPixelSize * 0.78
                    font.letterSpacing: 0.8
                }
                Text {
                    id: _popTotal
                    anchors.right:          parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text:           _missionConfidence + " / 100"
                    color:          _confidenceColor
                    font.pixelSize: ScreenTools.smallFontPixelSize * 0.82
                    font.weight:    Font.Bold
                }
            }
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
