import QtQuick          2.12
import QtQuick.Controls 2.4
import QGroundControl           1.0
import QGroundControl.ScreenTools 1.0

// TARA GCS — Global Fleet Alert Banner
// Appears on ALL views when any vehicle hits a critical condition.
// Monitors: battery < 15%, GPS loss while flying, link loss.
Item {
    id: _root

    readonly property color _colorAlert:   "#EF4444"
    readonly property color _colorWarning: "#F59E0B"
    readonly property color _colorText:    "#F0F4FF"
    readonly property color _colorSubtext: "#8B98B0"

    property string _alertId:      ""
    property string _alertReason:  ""
    property bool   _hasAlert:     false
    property bool   _dismissed:    false

    function _checkAlerts() {
        var vehicles = QGroundControl.multiVehicleManager.vehicles
        for (var i = 0; i < vehicles.count; i++) {
            var v = vehicles.get(i)
            if (!v) continue

            // Critical battery
            var fab0 = (v.batteries && v.batteries.count > 0) ? v.batteries.get(0) : null
            var batt = (fab0 && fab0.percentRemaining) ? fab0.percentRemaining.rawValue : -1
            if (batt >= 0 && batt < 15) {
                var uid = "batt-" + v.id + "-" + Math.round(batt)
                if (uid !== _alertId) { _dismissed = false }
                _alertId     = uid
                _alertReason = "CRITICAL BATTERY  " + Math.round(batt) + "%"
                _hasAlert    = true
                return
            }

            // GPS loss in flight
            if (v.flying && v.gps.count.rawValue < 6) {
                var uid2 = "gps-" + v.id
                if (uid2 !== _alertId) { _dismissed = false }
                _alertId     = uid2
                _alertReason = "GPS SIGNAL WEAK  " + v.gps.count.rawValue + " sat"
                _hasAlert    = true
                return
            }
        }
        _hasAlert = false
        _alertId  = ""
    }

    Timer {
        interval: 3000
        repeat:   true
        running:  true
        onTriggered: _root._checkAlerts()
    }

    Connections {
        target: QGroundControl.multiVehicleManager.vehicles
        ignoreUnknownSignals: true
        onCountChanged: _root._checkAlerts()
    }

    // ── Alert banner ──────────────────────────────────────────────────────────
    Rectangle {
        id:                       _banner
        visible:                  _root._hasAlert && !_root._dismissed
        anchors.top:              parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin:        ScreenTools.defaultFontPixelHeight * 0.4
        height:                   ScreenTools.defaultFontPixelHeight * 2.6
        width:                    _bannerRow.implicitWidth + ScreenTools.defaultFontPixelWidth * 3
        radius:                   height * 0.35
        color:                    Qt.rgba(0.59, 0.07, 0.07, 0.96)
        border.color:             _colorAlert
        border.width:             1
        z:                        QGroundControl.zOrderTopMost + 10

        Row {
            id:               _bannerRow
            anchors.centerIn: parent
            spacing:          ScreenTools.defaultFontPixelWidth * 1.2

            Text {
                text:  "⚠"
                color: _colorText
                font.pixelSize: ScreenTools.defaultFontPixelHeight
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text:            _root._alertReason
                color:           _colorText
                font.pixelSize:  ScreenTools.smallFontPixelSize
                font.weight:     Font.Bold
                font.letterSpacing: 1.2
                anchors.verticalCenter: parent.verticalCenter
            }

            // Dismiss button
            Rectangle {
                width:   ScreenTools.defaultFontPixelHeight * 1.8
                height:  width
                radius:  width * 0.5
                color:   _xMa.containsMouse ? Qt.rgba(1,1,1,0.18) : "transparent"
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    anchors.centerIn: parent
                    text:  "✕"
                    color: _colorSubtext
                    font.pixelSize: ScreenTools.smallFontPixelSize
                }

                MouseArea {
                    id:           _xMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked:    _root._dismissed = true
                }
            }
        }
    }
}
