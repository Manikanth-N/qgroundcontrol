import QtQuick          2.12
import QtQuick.Controls 2.4
import QtQuick.Layouts  1.12

import QGroundControl               1.0
import QGroundControl.Controls      1.0
import QGroundControl.Palette       1.0
import QGroundControl.ScreenTools   1.0
import QGroundControl.Vehicle       1.0

// TARA GCS — Flight Insights Panel
// Shows live vehicle diagnostics and recent console messages.
// Opened from the status dock / a dedicated button in the FlyView overlay.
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

    property var _av: QGroundControl.multiVehicleManager.activeVehicle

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
            width: parent.width
            spacing: ScreenTools.defaultFontPixelWidth * 0.5

            Text {
                text:           "◈  FLIGHT INSIGHTS"
                color:          _colorActive
                font.pixelSize: ScreenTools.smallFontPixelSize
                font.letterSpacing: 1.5
                font.weight:    Font.Medium
                anchors.verticalCenter: parent.verticalCenter
            }

            Item { width: 1 }
        }

        Rectangle { width: parent.width; height: 1; color: _colorBorder }

        // ── Launch readiness grid ─────────────────────────────────────────────
        Text {
            text:           "LAUNCH READINESS"
            color:          _colorSubtext
            font.pixelSize: ScreenTools.smallFontPixelSize * 0.8
            font.letterSpacing: 1.2
        }

        Grid {
            width:   parent.width
            columns: 2
            spacing: ScreenTools.defaultFontPixelHeight * 0.3

            // GPS
            TaraReadinessItem {
                label:  "GPS"
                value:  _av ? (_av.gps.count.rawValue + " sat") : "—"
                status: {
                    if (!_av) return 0
                    var cnt = _av.gps.count.rawValue
                    if (cnt >= 9)  return 2  // good
                    if (cnt >= 6)  return 1  // warn
                    return 0                 // bad
                }
            }

            // Battery
            TaraReadinessItem {
                label:  "POWER"
                readonly property var _fib0: (_av && _av.batteries.count > 0) ? _av.batteries.get(0) : null
                readonly property real _fip: (_fib0 && _fib0.percentRemaining) ? _fib0.percentRemaining.rawValue : -1
                value:  _fip >= 0 ? Math.round(_fip) + "%" : "—"
                status: {
                    if (_fip < 0) return 0
                    if (_fip > 50) return 2
                    if (_fip > 25) return 1
                    return 0
                }
            }

            // Mode
            TaraReadinessItem {
                label:  "MODE"
                value:  _av ? _av.flightMode : "—"
                status: _av ? 2 : 0
            }

            // MAVLink link quality
            TaraReadinessItem {
                label:  "LINK"
                value:  _av ? (100 - Math.round(
                    Math.min(_av.mavlinkLossPercent, 100))) + "%" : "—"
                status: {
                    if (!_av) return 0
                    var q = 100 - _av.mavlinkLossPercent
                    if (q >= 90) return 2
                    if (q >= 70) return 1
                    return 0
                }
            }

            // Sensors (all healthy?)
            TaraReadinessItem {
                label:  "SENSORS"
                value: {
                    if (!_av) return "—"
                    var need = Vehicle.SysStatusSensor3dGyro | Vehicle.SysStatusSensor3dAccel |
                               Vehicle.SysStatusSensorGPS    | Vehicle.SysStatusSensorAHRS
                    var ok = (_av.sensorsHealthBits & need) === need
                    return ok ? "PASS" : "FAIL"
                }
                status: {
                    if (!_av) return 0
                    var need = Vehicle.SysStatusSensor3dGyro | Vehicle.SysStatusSensor3dAccel |
                               Vehicle.SysStatusSensorGPS    | Vehicle.SysStatusSensorAHRS
                    return ((_av.sensorsHealthBits & need) === need) ? 2 : 0
                }
            }

            // Armed state
            TaraReadinessItem {
                label:  "ARMED"
                value:  _av ? (_av.armed ? "ARMED" : "DISARMED") : "—"
                status: _av ? (_av.armed ? 1 : 2) : 0
            }
        }

        Rectangle { width: parent.width; height: 1; color: _colorBorder }

        // ── MAVLink stats ─────────────────────────────────────────────────────
        Text {
            text:           "MAVLINK STATS"
            color:          _colorSubtext
            font.pixelSize: ScreenTools.smallFontPixelSize * 0.8
            font.letterSpacing: 1.2
        }

        Row {
            spacing: ScreenTools.defaultFontPixelWidth * 2

            TaraStatPair {
                label: "RX"
                value: _av ? _av.mavlinkReceivedCount + "" : "—"
            }
            TaraStatPair {
                label: "TX"
                value: _av ? _av.mavlinkSentCount + "" : "—"
            }
            TaraStatPair {
                label: "LOST"
                value: _av ? _av.mavlinkLossCount + "" : "—"
            }
        }

        Rectangle { width: parent.width; height: 1; color: _colorBorder }

        // ── Recent vehicle messages ───────────────────────────────────────────
        Text {
            text:           "VEHICLE MESSAGES"
            color:          _colorSubtext
            font.pixelSize: ScreenTools.smallFontPixelSize * 0.8
            font.letterSpacing: 1.2
        }

        Rectangle {
            width:  parent.width
            height: ScreenTools.defaultFontPixelHeight * 4.5
            color:  _colorStation
            radius: ScreenTools.defaultFontPixelWidth * 0.3

            Text {
                anchors.fill:    parent
                anchors.margins: ScreenTools.defaultFontPixelWidth * 0.5
                text:            _av ? _av.formattedMessages : qsTr("No vehicle connected.")
                color:           _colorSubtext
                font.pixelSize:  ScreenTools.smallFontPixelSize * 0.85
                wrapMode:        Text.WordWrap
                verticalAlignment: Text.AlignBottom
                clip:            true
            }
        }

    }   // Column

    // ── Inline components ─────────────────────────────────────────────────────

    component TaraReadinessItem: Item {
        property string label:  ""
        property string value:  "—"
        property int    status: 0   // 0=bad, 1=warn, 2=good

        width:  (_root.width / 2) - ScreenTools.defaultFontPixelWidth * 0.75
        height: ScreenTools.defaultFontPixelHeight * 1.8

        Rectangle {
            anchors.fill: parent
            color:        Qt.rgba(0.12, 0.17, 0.23, 1)
            radius:       ScreenTools.defaultFontPixelWidth * 0.3
        }

        Row {
            anchors.centerIn: parent
            anchors.left:     parent.left
            anchors.right:    parent.right
            anchors.margins:  ScreenTools.defaultFontPixelWidth * 0.5
            spacing:          ScreenTools.defaultFontPixelWidth * 0.4

            Rectangle {
                width:  ScreenTools.defaultFontPixelHeight * 0.4
                height: width
                radius: width * 0.5
                color:  status === 2 ? "#00D4AA" : (status === 1 ? "#F59E0B" : "#EF4444")
                anchors.verticalCenter: parent.verticalCenter
            }
            Column {
                spacing: 0
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    text:           label
                    color:          _colorSubtext
                    font.pixelSize: ScreenTools.smallFontPixelSize * 0.75
                    font.letterSpacing: 1
                }
                Text {
                    text:           value
                    color:          _colorText
                    font.pixelSize: ScreenTools.smallFontPixelSize
                    font.weight:    Font.Medium
                }
            }
        }
    }

    component TaraStatPair: Column {
        property string label: ""
        property string value: "—"
        spacing: 1

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text:            label
            color:           _colorSubtext
            font.pixelSize:  ScreenTools.smallFontPixelSize * 0.75
            font.letterSpacing: 1
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text:            value
            color:           _colorText
            font.pixelSize:  ScreenTools.smallFontPixelSize
            font.weight:     Font.Medium
        }
    }

}   // _root
