/**
 * TARA GCS — Fly View Custom Layer
 *
 * This overlay sits on top of the standard QGC FlyView widget layer.
 * It provides:
 *   1. TARA status dock      — top-centre glassmorphic telemetry strip
 *   2. TARA gimbal panel     — bottom-left SIYI camera controls
 *   3. Proper tool insets    — prevents layout collision with QGC widgets
 *
 * The layer receives:
 *   parentToolInsets  — insets already used by QGC widgets below
 *   mapControl        — reference to the map control
 *
 * It exposes:
 *   totalToolInsets   — our insets so layers above us can position correctly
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

    // ── Required interface (provided by FlyView.qml) ─────────────────────────
    property var parentToolInsets
    property var totalToolInsets:   _toolInsets
    property var mapControl

    // ── Internal ─────────────────────────────────────────────────────────────
    property var  _activeVehicle:   QGroundControl.multiVehicleManager.activeVehicle
    property bool _vehicleActive:   _activeVehicle !== null && _activeVehicle !== undefined
    property real _margins:         ScreenTools.defaultFontPixelWidth * 0.75
    property real _statusBarHeight: ScreenTools.defaultFontPixelHeight * (_vehicleActive ? 4.2 : 3.0)
    property real _panelWidth:      ScreenTools.defaultFontPixelWidth  * 22

    // TARA brand colours (self-contained — no dependency on QGCPalette branding)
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

    // ── Tool insets — tell layers above what we occupy ────────────────────────
    QGCToolInsets {
        id: _toolInsets
        // We add a status bar at the top, so claim that space
        topEdgeCenterInset:     statusDock.visible ? statusDock.height + _margins * 2 : parentToolInsets.topEdgeCenterInset
        topEdgeLeftInset:       parentToolInsets.topEdgeLeftInset
        topEdgeRightInset:      parentToolInsets.topEdgeRightInset
        // We add a gimbal panel at bottom-left
        bottomEdgeLeftInset:    (gimbalPanel.item && gimbalPanel.item.implicitHeight > 0) ? gimbalPanel.item.implicitHeight + _margins * 2 : parentToolInsets.bottomEdgeLeftInset
        bottomEdgeCenterInset:  parentToolInsets.bottomEdgeCenterInset
        bottomEdgeRightInset:   parentToolInsets.bottomEdgeRightInset
        leftEdgeTopInset:       parentToolInsets.leftEdgeTopInset
        leftEdgeCenterInset:    parentToolInsets.leftEdgeCenterInset
        leftEdgeBottomInset:    parentToolInsets.leftEdgeBottomInset
        rightEdgeTopInset:      parentToolInsets.rightEdgeTopInset
        rightEdgeCenterInset:   parentToolInsets.rightEdgeCenterInset
        rightEdgeBottomInset:   parentToolInsets.rightEdgeBottomInset
    }

    // ════════════════════════════════════════════════════════════════════════
    // STATUS DOCK — top-centre glassmorphic strip
    // Shows: Vehicle ID | Mode | Altitude | Speed | Battery | GPS
    // ════════════════════════════════════════════════════════════════════════
    Rectangle {
        id: statusDock
        anchors.top:              parent.top
        anchors.topMargin:        _margins + parentToolInsets.topEdgeCenterInset
        anchors.horizontalCenter: parent.horizontalCenter
        width:                    Math.max(statusRow.implicitWidth, healthRow.implicitWidth) + ScreenTools.defaultFontPixelWidth * 3
        height:                   _statusBarHeight
        radius:                   ScreenTools.defaultFontPixelHeight * 0.6
        color:                    Qt.rgba(0.07, 0.11, 0.15, 0.85)
        border.color:             Qt.rgba(1, 1, 1, 0.06)
        border.width:             1
        visible:                  true
        z:                        QGroundControl.zOrderTopMost

        layer.enabled: _vehicleActive
        layer.effect: null

        Column {
            anchors.centerIn: parent
            spacing:          ScreenTools.defaultFontPixelHeight * 0.2

        Row {
            id:             statusRow
            anchors.horizontalCenter: parent.horizontalCenter
            spacing:        ScreenTools.defaultFontPixelWidth * 1.5

            // ── Vehicle callsign / connection status ───────────────────────
            TaraStatusChip {
                iconText: "⬡"
                iconColor: _vehicleActive ? _colorSignal : _colorSubtext
                valueText: _vehicleActive
                            ? (_activeVehicle.id > 0 ? "SYSID " + _activeVehicle.id : "CONNECTED")
                            : "NO VEHICLE"
                valueColor: _vehicleActive ? _colorText : _colorSubtext
            }

            TaraDivider {}

            // ── Flight mode ───────────────────────────────────────────────
            TaraStatusChip {
                visible:     _vehicleActive
                iconText:    "◈"
                iconColor:   _colorHorizon
                valueText:   _vehicleActive ? _activeVehicle.flightMode : "—"
                valueColor:  _colorText
                onChipClicked: {
                    if (_vehicleActive) {
                        mainWindow.showSetupTool()
                    }
                }
            }

            TaraDivider { visible: _vehicleActive }

            // ── Altitude ──────────────────────────────────────────────────
            TaraStatusChip {
                visible:    _vehicleActive
                iconText:   "▲"
                iconColor:  altColor()
                valueText:  _vehicleActive
                             ? (_activeVehicle.altitudeRelative.rawValue.toFixed(1) + " m")
                             : "—"
                valueColor: altColor()

                function altColor() {
                    if (!_vehicleActive) return _colorSubtext
                    var alt = _activeVehicle.altitudeRelative.rawValue
                    if (alt > 100) return _colorWarning
                    return _colorText
                }
            }

            TaraDivider { visible: _vehicleActive }

            // ── Ground speed ──────────────────────────────────────────────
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

            // ── Battery ───────────────────────────────────────────────────
            TaraStatusChip {
                visible:    _vehicleActive
                iconText:   "⚡"
                iconColor:  battColor()
                valueText:  _vehicleActive && _activeVehicle.battery.percentRemaining.rawValue >= 0
                             ? Math.round(_activeVehicle.battery.percentRemaining.rawValue) + "%"
                             : "—"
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

            // ── GPS ───────────────────────────────────────────────────────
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

            // ── Link RSSI ─────────────────────────────────────────────────────
            TaraStatusChip {
                visible:    _vehicleActive
                iconText:   "▲▼"
                iconColor:  rssiColor()
                valueText: {
                    if (!_vehicleActive) return "—"
                    var r = _activeVehicle.telemetryLRSSI
                    return (r !== 0) ? r + " dB" : "—"
                }
                valueColor: rssiColor()

                function rssiColor() {
                    if (!_vehicleActive) return _colorSubtext
                    var r = _activeVehicle.telemetryLRSSI
                    if (r === 0)   return _colorSubtext
                    if (r < -85)   return _colorAlert
                    if (r < -75)   return _colorWarning
                    return _colorSignal
                }
            }
        }   // statusRow

        // ── Sensor health dots — visible only when vehicle connected ──────────
        Row {
            id:               healthRow
            visible:          _vehicleActive
            anchors.horizontalCenter: parent.horizontalCenter
            spacing:          ScreenTools.defaultFontPixelWidth * 0.6

            function _sensorOk(bit) {
                if (!_activeVehicle) return false
                return (_activeVehicle.sensorsHealthBits & bit) !== 0
            }

            // Gyro
            TaraHealthDot { label: "GYR"; healthy: healthRow._sensorOk(Vehicle.SysStatusSensor3dGyro) }
            // Accel
            TaraHealthDot { label: "ACC"; healthy: healthRow._sensorOk(Vehicle.SysStatusSensor3dAccel) }
            // Mag
            TaraHealthDot { label: "MAG"; healthy: healthRow._sensorOk(Vehicle.SysStatusSensor3dMag)  }
            // Baro
            TaraHealthDot { label: "BAR"; healthy: healthRow._sensorOk(Vehicle.SysStatusSensorAbsolutePressure) }
            // GPS
            TaraHealthDot { label: "GPS"; healthy: healthRow._sensorOk(Vehicle.SysStatusSensorGPS)    }
            // AHRS
            TaraHealthDot { label: "AHRS"; healthy: healthRow._sensorOk(Vehicle.SysStatusSensorAHRS)  }
        }

        }   // Column
    }   // statusDock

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
    // FLIGHT ACTION BAR — bottom-centre, TARA-styled arm/flight action buttons
    // Replaces QGC FlyViewToolStrip action buttons. Uses GuidedActionsController
    // for safety-checked confirmations (GuidedActionList dialog still appears).
    // ════════════════════════════════════════════════════════════════════════
    Row {
        id: flightActionsBar
        anchors.bottom:           parent.bottom
        anchors.bottomMargin:     parentToolInsets.bottomEdgeCenterInset + _margins * 3
        anchors.horizontalCenter: parent.horizontalCenter
        spacing:                  ScreenTools.defaultFontPixelWidth * 0.8
        z:                        QGroundControl.zOrderWidgets
        visible:                  _vehicleActive

        property var _gc: globals.guidedControllerFlyView

        // ── ARM ──────────────────────────────────────────────────────────────
        Rectangle {
            visible:       flightActionsBar._gc.showArm
            width:         _armLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * 2.5
            height:        _armLabel.implicitHeight + ScreenTools.defaultFontPixelHeight * 0.7
            radius:        height * 0.5
            color:         Qt.rgba(0.94, 0.27, 0.27, 0.15)
            border.color:  _colorAlert
            border.width:  1

            Text {
                id:              _armLabel
                anchors.centerIn: parent
                text:            qsTr("ARM")
                color:           _colorAlert
                font.pixelSize:  ScreenTools.smallFontPixelSize
                font.weight:     Font.Bold
                font.letterSpacing: 1.5
            }
            MouseArea {
                anchors.fill: parent
                onClicked: { flightActionsBar._gc.closeAll(); flightActionsBar._gc.confirmAction(flightActionsBar._gc.actionArm) }
            }
        }

        // ── DISARM ───────────────────────────────────────────────────────────
        Rectangle {
            visible:       flightActionsBar._gc.showDisarm
            width:         _disarmLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * 2.5
            height:        _disarmLabel.implicitHeight + ScreenTools.defaultFontPixelHeight * 0.7
            radius:        height * 0.5
            color:         Qt.rgba(0.07, 0.11, 0.15, 0.82)
            border.color:  _colorSubtext
            border.width:  1

            Text {
                id:              _disarmLabel
                anchors.centerIn: parent
                text:            qsTr("DISARM")
                color:           _colorSubtext
                font.pixelSize:  ScreenTools.smallFontPixelSize
                font.weight:     Font.Medium
                font.letterSpacing: 1.5
            }
            MouseArea {
                anchors.fill: parent
                onClicked: { flightActionsBar._gc.closeAll(); flightActionsBar._gc.confirmAction(flightActionsBar._gc.actionDisarm) }
            }
        }

        // ── TAKEOFF ──────────────────────────────────────────────────────────
        Rectangle {
            visible:       flightActionsBar._gc.showTakeoff
            width:         _takeoffLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * 2.5
            height:        _takeoffLabel.implicitHeight + ScreenTools.defaultFontPixelHeight * 0.7
            radius:        height * 0.5
            color:         Qt.rgba(0.1, 0.44, 0.73, 0.15)
            border.color:  _colorHorizon
            border.width:  1

            Text {
                id:              _takeoffLabel
                anchors.centerIn: parent
                text:            qsTr("TAKEOFF")
                color:           _colorHorizon
                font.pixelSize:  ScreenTools.smallFontPixelSize
                font.weight:     Font.Medium
                font.letterSpacing: 1.5
            }
            MouseArea {
                anchors.fill: parent
                onClicked: { flightActionsBar._gc.closeAll(); flightActionsBar._gc.confirmAction(flightActionsBar._gc.actionTakeoff) }
            }
        }

        // ── LAND ─────────────────────────────────────────────────────────────
        Rectangle {
            visible:       flightActionsBar._gc.showLand
            width:         _landLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * 2.5
            height:        _landLabel.implicitHeight + ScreenTools.defaultFontPixelHeight * 0.7
            radius:        height * 0.5
            color:         Qt.rgba(0.96, 0.62, 0.04, 0.15)
            border.color:  _colorWarning
            border.width:  1

            Text {
                id:              _landLabel
                anchors.centerIn: parent
                text:            qsTr("LAND")
                color:           _colorWarning
                font.pixelSize:  ScreenTools.smallFontPixelSize
                font.weight:     Font.Medium
                font.letterSpacing: 1.5
            }
            MouseArea {
                anchors.fill: parent
                onClicked: { flightActionsBar._gc.closeAll(); flightActionsBar._gc.confirmAction(flightActionsBar._gc.actionLand) }
            }
        }

        // ── RTL ──────────────────────────────────────────────────────────────
        Rectangle {
            visible:       flightActionsBar._gc.showRTL
            width:         _rtlLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * 2.5
            height:        _rtlLabel.implicitHeight + ScreenTools.defaultFontPixelHeight * 0.7
            radius:        height * 0.5
            color:         Qt.rgba(0.18, 0.56, 0.88, 0.15)
            border.color:  "#2E8FE0"
            border.width:  1

            Text {
                id:              _rtlLabel
                anchors.centerIn: parent
                text:            qsTr("RTL")
                color:           "#2E8FE0"
                font.pixelSize:  ScreenTools.smallFontPixelSize
                font.weight:     Font.Medium
                font.letterSpacing: 1.5
            }
            MouseArea {
                anchors.fill: parent
                onClicked: { flightActionsBar._gc.closeAll(); flightActionsBar._gc.confirmAction(flightActionsBar._gc.actionRTL) }
            }
        }

        // ── PAUSE ────────────────────────────────────────────────────────────
        Rectangle {
            visible:       flightActionsBar._gc.showPause
            width:         _pauseLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * 2.5
            height:        _pauseLabel.implicitHeight + ScreenTools.defaultFontPixelHeight * 0.7
            radius:        height * 0.5
            color:         Qt.rgba(0.55, 0.60, 0.69, 0.15)
            border.color:  _colorSubtext
            border.width:  1

            Text {
                id:              _pauseLabel
                anchors.centerIn: parent
                text:            qsTr("PAUSE")
                color:           _colorSubtext
                font.pixelSize:  ScreenTools.smallFontPixelSize
                font.weight:     Font.Medium
                font.letterSpacing: 1.5
            }
            MouseArea {
                anchors.fill: parent
                onClicked: { flightActionsBar._gc.closeAll(); flightActionsBar._gc.confirmAction(flightActionsBar._gc.actionPause) }
            }
        }

        // ── HOLD ─────────────────────────────────────────────────────────────
        Rectangle {
            visible:       flightActionsBar._gc.showHold
            width:         _holdLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * 2.5
            height:        _holdLabel.implicitHeight + ScreenTools.defaultFontPixelHeight * 0.7
            radius:        height * 0.5
            color:         Qt.rgba(0.0, 0.83, 0.67, 0.12)
            border.color:  _colorSignal
            border.width:  1

            Text {
                id:              _holdLabel
                anchors.centerIn: parent
                text:            qsTr("HOLD")
                color:           _colorSignal
                font.pixelSize:  ScreenTools.smallFontPixelSize
                font.weight:     Font.Medium
                font.letterSpacing: 1.5
            }
            MouseArea {
                anchors.fill: parent
                onClicked: { flightActionsBar._gc.closeAll(); flightActionsBar._gc.confirmAction(flightActionsBar._gc.actionHold) }
            }
        }
    }   // flightActionsBar

    // ════════════════════════════════════════════════════════════════════════
    // TARA branding watermark — bottom-right corner, subtle
    // ════════════════════════════════════════════════════════════════════════
    Row {
        anchors.right:        parent.right
        anchors.bottom:       parent.bottom
        anchors.rightMargin:  parentToolInsets.rightEdgeBottomInset + _margins * 2
        anchors.bottomMargin: parentToolInsets.bottomEdgeRightInset + _margins
        spacing:              ScreenTools.defaultFontPixelWidth * 0.4
        z:                    QGroundControl.zOrderWidgets
        opacity:              0.35

        Text {
            text:       "TARA GCS"
            color:      _colorSubtext
            font.pixelSize:    ScreenTools.smallFontPixelSize
            font.letterSpacing: 2
            font.weight:       Font.Medium
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    // ════════════════════════════════════════════════════════════════════════
    // FLIGHT INSIGHTS PANEL — toggled from the status dock tap area
    // ════════════════════════════════════════════════════════════════════════
    property bool _insightsPanelOpen: false

    // Tap anywhere on the status dock to open/close insights
    MouseArea {
        anchors.fill:    statusDock
        z:               statusDock.z + 1
        propagateComposedEvents: true
        onClicked: {
            _insightsPanelOpen = !_insightsPanelOpen
            mouse.accepted = false  // let chip click-throughs still work
        }
    }

    Loader {
        id:                 insightsPanel
        source:             "qrc:/qml/QGroundControl/FlightDisplay/TaraFlightInsights.qml"
        active:             _insightsPanelOpen && _vehicleActive
        anchors.top:        statusDock.bottom
        anchors.topMargin:  _margins
        anchors.horizontalCenter: statusDock.horizontalCenter
        width:              ScreenTools.defaultFontPixelWidth * 38
        height:             ScreenTools.defaultFontPixelHeight * 22
        z:                  QGroundControl.zOrderTopMost
    }

    // ════════════════════════════════════════════════════════════════════════
    // Internal reusable components
    // ════════════════════════════════════════════════════════════════════════

    // ── Status chip: icon + value ─────────────────────────────────────────
    component TaraStatusChip: Item {
        property string iconText:    ""
        property color  iconColor:   _colorSubtext
        property string valueText:   "—"
        property color  valueColor:  _colorText
        signal chipClicked()

        implicitWidth:  chipRow.implicitWidth
        implicitHeight: chipRow.implicitHeight

        Row {
            id: chipRow
            spacing: ScreenTools.defaultFontPixelWidth * 0.4
            anchors.verticalCenter: parent.verticalCenter

            Text {
                text:             iconText
                color:            iconColor
                font.pixelSize:   ScreenTools.smallFontPixelSize
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text:             valueText
                color:            valueColor
                font.pixelSize:   ScreenTools.smallFontPixelSize
                font.weight:      Font.Medium
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked:    parent.chipClicked()
        }
    }

    // ── Vertical divider ──────────────────────────────────────────────────
    component TaraDivider: Rectangle {
        width:  1
        height: ScreenTools.defaultFontPixelHeight * 1.4
        color:  Qt.rgba(1, 1, 1, 0.12)
        anchors.verticalCenter: parent.verticalCenter
    }

    // ── Data label (label + value stacked) ───────────────────────────────
    component TaraDataLabel: Column {
        property string label: ""
        property string value: "—"
        spacing: 1

        Text {
            text:           label
            color:          _colorSubtext
            font.pixelSize: ScreenTools.smallFontPixelSize * 0.85
            font.letterSpacing: 1
        }
        Text {
            text:           value
            color:          _colorText
            font.pixelSize: ScreenTools.smallFontPixelSize
            font.weight:    Font.Medium
        }
    }

    // ── Sensor health dot (label + colour dot) ───────────────────────────
    component TaraHealthDot: Row {
        property string label:   ""
        property bool   healthy: false
        spacing: ScreenTools.defaultFontPixelWidth * 0.2

        Text {
            text:            label
            color:           _colorSubtext
            font.pixelSize:  ScreenTools.smallFontPixelSize * 0.75
            font.letterSpacing: 0.8
            anchors.verticalCenter: parent.verticalCenter
        }
        Rectangle {
            width:  ScreenTools.defaultFontPixelHeight * 0.45
            height: width
            radius: width * 0.5
            color:  healthy ? _colorSignal : _colorAlert
            anchors.verticalCenter: parent.verticalCenter
        }
    }

}   // _root
