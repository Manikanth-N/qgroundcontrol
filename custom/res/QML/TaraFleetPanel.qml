import QtQuick          2.12
import QtQuick.Controls 2.4
import QtQuick.Layouts  1.12

import QGroundControl               1.0
import QGroundControl.Controls      1.0
import QGroundControl.Palette       1.0
import QGroundControl.ScreenTools   1.0
import QGroundControl.Vehicle       1.0

// TARA GCS — Fleet Management Panel
// Lists all connected vehicles. Tap a card to make it the active vehicle.
Rectangle {
    id: _root

    // TARA palette
    readonly property color _colorBG:       Qt.rgba(0.07, 0.11, 0.15, 0.95)
    readonly property color _colorBorder:   Qt.rgba(1, 1, 1, 0.08)
    readonly property color _colorActive:   "#1A6FBB"
    readonly property color _colorSignal:   "#00D4AA"
    readonly property color _colorWarning:  "#F59E0B"
    readonly property color _colorAlert:    "#EF4444"
    readonly property color _colorText:     "#F0F4FF"
    readonly property color _colorSubtext:  "#8B98B0"
    readonly property color _colorStation:  "#1E2A3A"
    readonly property color _colorSelected: Qt.rgba(0.1, 0.44, 0.73, 0.2)

    property var _mgr: QGroundControl.multiVehicleManager
    property int _count: _mgr.vehicles.count

    color:        _colorBG
    border.color: _colorBorder
    border.width: 1
    radius:       ScreenTools.defaultFontPixelWidth * 0.75

    Column {
        anchors.fill:    parent
        anchors.margins: ScreenTools.defaultFontPixelWidth * 0.75
        spacing:         ScreenTools.defaultFontPixelHeight * 0.3

        // ── Header ───────────────────────────────────────────────────────────
        Row {
            width:   parent.width
            spacing: ScreenTools.defaultFontPixelWidth * 0.5

            Text {
                text:           "⬡  FLEET  (" + _count + ")"
                color:          _colorActive
                font.pixelSize: ScreenTools.smallFontPixelSize
                font.letterSpacing: 1.5
                font.weight:    Font.Medium
            }
        }

        Rectangle { width: parent.width; height: 1; color: _colorBorder }

        // ── Empty state ───────────────────────────────────────────────────────
        Column {
            width:   parent.width
            visible: _count === 0
            spacing: ScreenTools.defaultFontPixelHeight * 0.4

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text:           "⬡"
                color:          Qt.rgba(0.55, 0.6, 0.69, 0.4)
                font.pixelSize: ScreenTools.defaultFontPixelHeight * 2
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text:           "No aircraft connected"
                color:          _colorSubtext
                font.pixelSize: ScreenTools.smallFontPixelSize
                font.weight:    Font.Medium
            }
            Text {
                width:          parent.width
                anchors.horizontalCenter: parent.horizontalCenter
                text:           "Go to Settings → Connections\nto add your aircraft link"
                color:          Qt.rgba(0.55, 0.6, 0.69, 0.7)
                font.pixelSize: ScreenTools.smallFontPixelSize * 0.85
                horizontalAlignment: Text.AlignHCenter
                wrapMode:       Text.WordWrap
            }
        }

        // ── Vehicle list ──────────────────────────────────────────────────────
        Repeater {
            model: _mgr.vehicles

            delegate: TaraVehicleCard {
                width:   parent.width
                vehicle: modelData
                isActive: _mgr.activeVehicle === modelData
                onActivate: _mgr.activeVehicle = vehicle
            }
        }

        Rectangle { width: parent.width; height: 1; color: _colorBorder; visible: _count > 0 }

        // ── Link broadcast indicator (minimal, not a primary control) ───────────
        Row {
            spacing: ScreenTools.defaultFontPixelWidth * 0.6
            anchors.right: parent.right

            Rectangle {
                width:  6; height: 6; radius: 3
                color:  _mgr.gcsHeartBeatEnabled ? _colorSignal : _colorSubtext
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text:           "Broadcasting"
                color:          Qt.rgba(0.55, 0.6, 0.69, 0.5)
                font.pixelSize: ScreenTools.smallFontPixelSize * 0.75
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    // ── Vehicle card component ────────────────────────────────────────────────
    component TaraVehicleCard: Item {
        property var    vehicle:  null
        property bool   isActive: false

        signal activate()

        height: _cardCol.implicitHeight + ScreenTools.defaultFontPixelHeight * 0.8

        Rectangle {
            anchors.fill: parent
            radius:       ScreenTools.defaultFontPixelWidth * 0.4
            color:        isActive ? _colorSelected : Qt.rgba(0.12, 0.17, 0.23, 1)
            border.color: isActive ? _colorActive : Qt.rgba(1,1,1,0.06)
            border.width: isActive ? 1 : 0
        }

        Column {
            id:              _cardCol
            anchors.left:    parent.left
            anchors.right:   parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: ScreenTools.defaultFontPixelWidth * 0.7
            spacing:         ScreenTools.defaultFontPixelHeight * 0.2

            // Top row: SYSID + mode + armed badge
            Row {
                spacing: ScreenTools.defaultFontPixelWidth * 0.8
                anchors.left: parent.left

                Text {
                    text:           vehicle ? "UAV-" + vehicle.id : "—"
                    color:          isActive ? _colorActive : _colorText
                    font.pixelSize: ScreenTools.smallFontPixelSize
                    font.weight:    Font.Medium
                }
                Text {
                    text:           vehicle ? vehicle.flightMode : "—"
                    color:          _colorSubtext
                    font.pixelSize: ScreenTools.smallFontPixelSize * 0.9
                    anchors.verticalCenter: parent.verticalCenter
                }
                Rectangle {
                    width:   armedLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * 0.8
                    height:  armedLabel.implicitHeight + 2
                    radius:  height * 0.5
                    color:   vehicle && vehicle.armed ? Qt.rgba(0, 0.55, 0.42, 0.3) : Qt.rgba(0.94, 0.27, 0.27, 0.2)
                    border.color: vehicle && vehicle.armed ? _colorSignal : _colorAlert
                    border.width: 1
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id:              armedLabel
                        anchors.centerIn: parent
                        text:            vehicle ? (vehicle.armed ? "ARMED" : "DISARMED") : "—"
                        color:           vehicle && vehicle.armed ? _colorSignal : _colorAlert
                        font.pixelSize:  ScreenTools.smallFontPixelSize * 0.75
                        font.letterSpacing: 0.8
                    }
                }
            }

            // Bottom row: Battery | GPS | Alt
            Row {
                spacing: ScreenTools.defaultFontPixelWidth * 1.2

                TaraFleetStat {
                    icon:  "⚡"
                    readonly property var _fb0: (vehicle && vehicle.batteries.count > 0) ? vehicle.batteries.get(0) : null
                    readonly property real _fp: (_fb0 && _fb0.percentRemaining) ? _fb0.percentRemaining.rawValue : -1
                    value: _fp >= 0 ? Math.round(_fp) + "%" : "—"
                    warn:  _fp >= 0 && _fp < 30
                    crit:  _fp >= 0 && _fp < 15
                }
                TaraFleetStat {
                    icon:  "◉"
                    value: vehicle ? vehicle.gps.count.rawValue + " sat" : "—"
                    warn:  vehicle ? vehicle.gps.count.rawValue < 9  : false
                    crit:  vehicle ? vehicle.gps.count.rawValue < 6  : false
                }
                TaraFleetStat {
                    icon:  "▲"
                    value: vehicle ? vehicle.altitudeRelative.rawValue.toFixed(1) + " m" : "—"
                    warn:  false
                    crit:  false
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked:    parent.activate()
        }
    }

    component TaraFleetStat: Row {
        property string icon:  ""
        property string value: "—"
        property bool   warn:  false
        property bool   crit:  false
        spacing: ScreenTools.defaultFontPixelWidth * 0.2

        Text {
            text:           icon
            color:          crit ? _colorAlert : (warn ? _colorWarning : _colorSubtext)
            font.pixelSize: ScreenTools.smallFontPixelSize * 0.85
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text:           value
            color:          crit ? _colorAlert : (warn ? _colorWarning : _colorText)
            font.pixelSize: ScreenTools.smallFontPixelSize * 0.85
            font.weight:    Font.Medium
            anchors.verticalCenter: parent.verticalCenter
        }
    }

}   // _root
