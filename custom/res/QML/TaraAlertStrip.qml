// TARA GCS — Alert Strip
// Full-width strip that shows the highest-severity active alert.
// Persists across all views. Severity-colored. Action button + dismiss.

import QtQuick          2.12
import QtQuick.Controls 2.4

import QGroundControl               1.0
import QGroundControl.Controls      1.0
import QGroundControl.ScreenTools   1.0

Item {
    id: _root

    // Must be bound to the TaraAlertSystem instance from TaraMainRootWindow
    property var alertSystem: null

    // ── Severity colors ───────────────────────────────────────────────────────
    readonly property var _bgColors: [
        Qt.rgba(0.04, 0.18, 0.35, 0.96),   // INFO    — deep blue
        Qt.rgba(0.22, 0.16, 0.00, 0.96),   // CAUTION — dark amber
        Qt.rgba(0.25, 0.10, 0.00, 0.96),   // WARNING — dark orange
        Qt.rgba(0.30, 0.03, 0.03, 0.96)    // CRITICAL— deep red
    ]
    readonly property var _fgColors: [
        "#2E8FE0",   // INFO
        "#F59E0B",   // CAUTION
        "#F97316",   // WARNING
        "#EF4444"    // CRITICAL
    ]
    readonly property var _iconChars: ["ℹ", "⚠", "⚠", "⚡"]

    // ── Current alert (reactive via alertSystem._revision) ───────────────────
    property var _alert: alertSystem ? alertSystem.topAlert() : null

    readonly property bool _hasAlert: _alert !== null && _alert !== undefined
    readonly property int  _sev:      _hasAlert ? _alert.severity : 0
    readonly property bool _critical: _sev === (alertSystem ? alertSystem.critical : 3)

    // Collapse when no alerts
    height: _hasAlert ? _stripH : 0
    clip:   true
    visible: true

    readonly property real _stripH: ScreenTools.defaultFontPixelHeight * 2.8

    Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    // ── Background ────────────────────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        color:        _hasAlert ? _bgColors[_sev] : "transparent"

        // Pulsing border for CRITICAL
        Rectangle {
            id: _criticalPulse
            anchors.fill: parent
            color:        "transparent"
            border.color: "#EF4444"
            border.width: 1.5
            opacity:      0
            visible:      _critical && _hasAlert

            SequentialAnimation on opacity {
                running: _criticalPulse.visible
                loops:   Animation.Infinite
                NumberAnimation { to: 1.0; duration: 400; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.3; duration: 400; easing.type: Easing.InOutSine }
            }
        }

        Row {
            anchors.fill:    parent
            anchors.margins: ScreenTools.defaultFontPixelWidth * 1.2
            spacing:         ScreenTools.defaultFontPixelWidth * 1.0

            // Severity icon
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text:           _hasAlert ? _iconChars[_sev] : ""
                color:          _hasAlert ? _fgColors[_sev] : "transparent"
                font.pixelSize: ScreenTools.defaultFontPixelHeight * 1.1
                font.weight:    Font.Medium
            }

            // Alert message — fills remaining space
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width:      parent.width
                            - (actionBtn.visible ? actionBtn.width + parent.spacing : 0)
                            - (dismissBtn.visible ? dismissBtn.width + parent.spacing : 0)
                            - ScreenTools.defaultFontPixelHeight * 1.4   // icon
                            - parent.spacing * 3
                text:           _hasAlert ? _alert.message : ""
                color:          _hasAlert ? _fgColors[_sev] : "transparent"
                font.pixelSize: ScreenTools.defaultFontPixelHeight * 0.88
                font.weight:    Font.Medium
                font.letterSpacing: 0.5
                elide:          Text.ElideRight
            }

            // Action button (e.g. "RTL")
            Rectangle {
                id: actionBtn
                visible:       _hasAlert && _alert.action !== ""
                anchors.verticalCenter: parent.verticalCenter
                width:         _aLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * 2.5
                height:        ScreenTools.defaultFontPixelHeight * 1.8
                radius:        height * 0.5
                color:         _hasAlert ? _fgColors[_sev] : "transparent"

                Text {
                    id: _aLabel
                    anchors.centerIn: parent
                    text:           _hasAlert ? _alert.action : ""
                    color:          "#0A0E1A"
                    font.pixelSize: ScreenTools.defaultFontPixelHeight * 0.82
                    font.weight:    Font.Bold
                    font.letterSpacing: 1.2
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (!_alert) return
                        if (_alert.action === "RTL") {
                            if (globals.guidedControllerFlyView)
                                globals.guidedControllerFlyView.confirmAction(
                                    globals.guidedControllerFlyView.actionRTL)
                        }
                    }
                }
            }

            // Dismiss button — not shown for CRITICAL
            Rectangle {
                id: dismissBtn
                visible:       _hasAlert && !_critical
                anchors.verticalCenter: parent.verticalCenter
                width:         ScreenTools.defaultFontPixelHeight * 1.6
                height:        ScreenTools.defaultFontPixelHeight * 1.6
                radius:        width * 0.5
                color:         Qt.rgba(1, 1, 1, 0.08)

                Text {
                    anchors.centerIn: parent
                    text:           "✕"
                    color:          Qt.rgba(1, 1, 1, 0.6)
                    font.pixelSize: ScreenTools.defaultFontPixelHeight * 0.72
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (alertSystem && _alert) alertSystem.dismissTop()
                    }
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked:    {}   // absorb — prevents map click-through on the strip
        }
    }
}
