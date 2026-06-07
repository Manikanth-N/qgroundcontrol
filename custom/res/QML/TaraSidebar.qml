import QtQuick          2.12
import QtQuick.Controls 2.4

import QGroundControl           1.0
import QGroundControl.Controls  1.0
import QGroundControl.Palette   1.0
import QGroundControl.ScreenTools 1.0

// TARA GCS — Left Sidebar Navigation
// Replaces QGC's horizontal top toolbar with a vertical nav rail.
//
// currentView:  0 = Fly, 1 = Plan, 2 = Tool (drawer open)
Item {
    id: _root

    property int  currentView:  0
    property bool _fleetOpen:  false

    // TARA brand colours
    readonly property color _colorBG:       "#0A0E1A"
    readonly property color _colorBorder:   "#1E2A3A"
    readonly property color _colorActive:   "#1A6FBB"
    readonly property color _colorHover:    "#1E2A3A"
    readonly property color _colorText:     "#F0F4FF"
    readonly property color _colorSubtext:  "#8B98B0"
    readonly property color _colorSignal:   "#00D4AA"

    QGCPalette { id: qgcPal; colorGroupEnabled: true }

    // ── Fleet alert monitoring ────────────────────────────────────────────────
    property bool _anyVehicleCritical: false

    Timer {
        interval: 3000
        repeat:   true
        running:  true
        onTriggered: {
            var vehicles = QGroundControl.multiVehicleManager.vehicles
            var crit = false
            for (var i = 0; i < vehicles.count; i++) {
                var v = vehicles.get(i)
                if (!v) continue
                var batt = v.battery.percentRemaining.rawValue
                if (batt >= 0 && batt < 15) { crit = true; break }
            }
            _root._anyVehicleCritical = crit
        }
    }

    // Main background panel
    Rectangle {
        anchors.fill: parent
        color:        _colorBG

        // Right edge border
        Rectangle {
            anchors.right:  parent.right
            anchors.top:    parent.top
            anchors.bottom: parent.bottom
            width:          1
            color:          _colorBorder
        }

        Column {
            id:             topSection
            anchors.top:    parent.top
            anchors.left:   parent.left
            anchors.right:  parent.right

            // ── Vehicle status cap — operational info replaces logo ────────
            Item {
                width:  parent.width
                height: ScreenTools.defaultFontPixelHeight * 3.2

                readonly property var  _v:     QGroundControl.multiVehicleManager.activeVehicle
                readonly property bool _armed: _v ? _v.armed : false
                readonly property color _dotColor: {
                    if (!_v)       return "#3A4A5A"
                    if (_v.armed)  return "#EF4444"
                    var bOk = _v.battery.percentRemaining.rawValue < 0 ||
                              _v.battery.percentRemaining.rawValue > 20
                    var gOk = _v.gps.count.rawValue >= 6
                    return (bOk && gOk) ? "#00D4AA" : "#F59E0B"
                }
                readonly property string _label: {
                    if (!_v) return "NO LINK"
                    return _v.armed ? "ARMED" : "LINKED"
                }

                Column {
                    anchors.centerIn: parent
                    spacing:          3

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 10; height: 10; radius: 5
                        color: parent.parent._dotColor
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text:           parent.parent._label
                        color:          _colorSubtext
                        font.pixelSize: ScreenTools.smallFontPixelSize * 0.72
                        font.letterSpacing: 0.8
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked:    mainWindow.showFlyView()
                }
            }

            // Divider
            Rectangle {
                width:  parent.width
                height: 1
                color:  _colorBorder
            }

            // ── Fly View ──────────────────────────────────────────────────
            TaraSidebarButton {
                icon:     "✈"
                label:    "FLY"
                active:   currentView === 0
                onClicked: mainWindow.showFlyView()
            }

            // ── Plan View ─────────────────────────────────────────────────
            TaraSidebarButton {
                icon:     "⬡"
                label:    "PLAN"
                active:   currentView === 1
                onClicked: mainWindow.showPlanView()
            }

            // ── Fleet Management ──────────────────────────────────────────
            TaraSidebarButton {
                id:          fleetBtn
                icon:        "⬡"
                label:       "FLEET"
                active:      _root._fleetOpen
                alertBadge:  _root._anyVehicleCritical
                onClicked:   _root._fleetOpen = !_root._fleetOpen
            }

            // ── Flight Records ────────────────────────────────────────────
            TaraSidebarButton {
                icon:      "◈"
                label:     "FLIGHTS"
                active:    currentView === 2
                onClicked: mainWindow.showAnalyzeTool()
            }
        }

        Column {
            id:             bottomSection
            anchors.bottom: parent.bottom
            anchors.left:   parent.left
            anchors.right:  parent.right

            // Divider
            Rectangle {
                width:  parent.width
                height: 1
                color:  _colorBorder
            }

            // ── Vehicle Setup ─────────────────────────────────────────────
            TaraSidebarButton {
                icon:      "⚙"
                label:     "SETUP"
                active:    currentView === 2
                onClicked: mainWindow.showSetupTool()
            }

            // ── App Settings ──────────────────────────────────────────────
            TaraSidebarButton {
                icon:      "☰"
                label:     "CONFIG"
                active:    false
                onClicked: mainWindow.showSettingsTool()
            }

            // Divider
            Rectangle {
                width:  parent.width
                height: 1
                color:  _colorBorder
            }

            // ── Version ───────────────────────────────────────────────────
            Item {
                width:  parent.width
                height: ScreenTools.defaultFontPixelHeight * 2.5

                Text {
                    anchors.centerIn:   parent
                    text:               "v" + QGroundControl.qgcVersion.split(" ")[0]
                    color:              _colorSubtext
                    font.pixelSize:     ScreenTools.smallFontPixelSize * 0.8
                    font.letterSpacing: 0.5
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
    }

    // ── Reusable sidebar button ───────────────────────────────────────────────
    component TaraSidebarButton: Item {
        id: _btn
        width:  parent.width
        height: parent.width  // square buttons

        property string icon:        ""
        property string label:       ""
        property bool   active:      false
        property bool   alertBadge:  false

        signal clicked()

        Rectangle {
            anchors.fill: parent
            color: {
                if (_btn.active)    return Qt.rgba(0.1, 0.44, 0.73, 0.25)   // #1A6FBB tint
                if (_ma.containsMouse) return "#1E2A3A"
                return "transparent"
            }

            // Active left-edge indicator bar
            Rectangle {
                anchors.left:   parent.left
                anchors.top:    parent.top
                anchors.bottom: parent.bottom
                width:          2
                color:          _btn.active ? "#1A6FBB" : "transparent"
            }

            Column {
                anchors.centerIn: parent
                spacing:          ScreenTools.defaultFontPixelHeight * 0.15

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text:       _btn.icon
                    color:      _btn.active ? "#1A6FBB" : "#8B98B0"
                    font.pixelSize: ScreenTools.defaultFontPixelHeight * 1.25
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text:            _btn.label
                    color:           _btn.active ? "#F0F4FF" : "#8B98B0"
                    font.pixelSize:  ScreenTools.smallFontPixelSize * 0.85
                    font.letterSpacing: 1.2
                }
            }
        }

        // Alert badge — red dot when critical condition exists
        Rectangle {
            visible:        _btn.alertBadge
            width:          8
            height:         8
            radius:         4
            color:          "#EF4444"
            anchors.top:    parent.top
            anchors.right:  parent.right
            anchors.topMargin:   5
            anchors.rightMargin: 5
            z:              1
        }

        MouseArea {
            id:           _ma
            anchors.fill: parent
            hoverEnabled: true
            onClicked:    _btn.clicked()
        }
    }

    // ── Fleet panel (floats to the right of the sidebar) ─────────────────────
    TaraFleetPanel {
        anchors.left:   _root.right
        anchors.top:    _root.top
        anchors.topMargin: ScreenTools.defaultFontPixelHeight * 0.5
        width:  ScreenTools.defaultFontPixelWidth * 34
        height: ScreenTools.defaultFontPixelHeight * 24
        visible: _fleetOpen
        z:      QGroundControl.zOrderTopMost + 1
    }

}   // _root
