import QtQuick          2.12
import QtQuick.Controls 2.4
import QtQuick.Layouts  1.12

import QGroundControl               1.0
import QGroundControl.Controls      1.0
import QGroundControl.Palette       1.0
import QGroundControl.ScreenTools   1.0

// TARA GCS — Plan View Overlay
// Floating Mission Stats bar + quick Upload/Download + Template launcher.
// Sits above PlanView in TaraMainRootWindow; visible only when planView is active.
Item {
    id: _root

    // Requires: planMasterController bound from parent
    property var missionController: globals.planMasterControllerPlanView
                                     ? globals.planMasterControllerPlanView.missionController
                                     : null

    property bool _hasMission: missionController ? missionController.visualItems.count > 1 : false

    // TARA palette
    readonly property color _colorBG:       Qt.rgba(0.07, 0.11, 0.15, 0.88)
    readonly property color _colorBorder:   Qt.rgba(1, 1, 1, 0.07)
    readonly property color _colorActive:   "#1A6FBB"
    readonly property color _colorSignal:   "#00D4AA"
    readonly property color _colorWarning:  "#F59E0B"
    readonly property color _colorText:     "#F0F4FF"
    readonly property color _colorSubtext:  "#8B98B0"

    // ════════════════════════════════════════════════════════════════════════
    // MISSION STATS BAR — bottom centre glassmorphic strip
    // ════════════════════════════════════════════════════════════════════════
    Rectangle {
        id:                     statsBar
        anchors.bottom:         parent.bottom
        anchors.bottomMargin:   ScreenTools.defaultFontPixelHeight * 1.2
        anchors.horizontalCenter: parent.horizontalCenter
        height:                 ScreenTools.defaultFontPixelHeight * 3.2
        width:                  statsRow.implicitWidth + ScreenTools.defaultFontPixelWidth * 3
        radius:                 height * 0.45
        color:                  _colorBG
        border.color:           _colorBorder
        border.width:           1
        z:                      QGroundControl.zOrderWidgets

        Row {
            id:               statsRow
            anchors.centerIn: parent
            spacing:          ScreenTools.defaultFontPixelWidth * 1.8

            // Route point count
            TaraMissionStat {
                icon:  "◈"
                label: "ROUTE POINTS"
                value: missionController ? Math.max(0, missionController.visualItems.count - 1) + "" : "—"
                highlight: _hasMission
            }

            TaraMissionDivider {}

            // Total distance
            TaraMissionStat {
                icon:  "→"
                label: "DISTANCE"
                value: {
                    if (!missionController || !_hasMission) return "—"
                    var d = missionController.missionDistance
                    return d >= 1000 ? (d / 1000).toFixed(2) + " km" : Math.round(d) + " m"
                }
                highlight: _hasMission
            }

            TaraMissionDivider {}

            // Estimated flight time
            TaraMissionStat {
                icon:  "⏱"
                label: "FLIGHT TIME"
                value: {
                    if (!missionController || !_hasMission) return "—"
                    var t = missionController.missionTime
                    if (t <= 0) return "—"
                    var m = Math.floor(t / 60)
                    var s = Math.round(t % 60)
                    return m + "m " + s + "s"
                }
                highlight: _hasMission
            }

            TaraMissionDivider {}

            // Mission status — no developer state names
            TaraMissionStat {
                icon:   missionController && missionController.dirty ? "●" : "○"
                label:  "MISSION"
                value:  missionController && missionController.dirty
                        ? "UNSAVED"
                        : (_hasMission ? "SAVED" : "NO MISSION")
                textColor: missionController && missionController.dirty
                           ? _colorWarning
                           : (_hasMission ? _colorSignal : _colorSubtext)
                highlight: false
            }
        }
    }

    // ════════════════════════════════════════════════════════════════════════
    // ACTION BAR — upload / download / clear buttons
    // ════════════════════════════════════════════════════════════════════════
    Rectangle {
        id:                     actionBar
        anchors.bottom:         statsBar.top
        anchors.bottomMargin:   ScreenTools.defaultFontPixelHeight * 0.5
        anchors.horizontalCenter: parent.horizontalCenter
        height:                 ScreenTools.defaultFontPixelHeight * 2.8
        width:                  actionRow.implicitWidth + ScreenTools.defaultFontPixelWidth * 2.5
        radius:                 height * 0.35
        color:                  _colorBG
        border.color:           _colorBorder
        border.width:           1
        z:                      QGroundControl.zOrderWidgets
        visible:                true

        Row {
            id:               actionRow
            anchors.centerIn: parent
            spacing:          ScreenTools.defaultFontPixelWidth * 1.2

            // Load from file
            TaraActionButton {
                label:   "OPEN MISSION"
                enabled: true
                onClicked: loadFileDialog.openForLoad()
            }

            Rectangle { width: 1; height: parent.height * 0.6; color: Qt.rgba(1,1,1,0.1); anchors.verticalCenter: parent.verticalCenter }

            // Save to file
            TaraActionButton {
                label:   "SAVE MISSION"
                enabled: _hasMission
                onClicked: saveFileDialog.openForSave()
            }

            Rectangle { width: 1; height: parent.height * 0.6; color: Qt.rgba(1,1,1,0.1); anchors.verticalCenter: parent.verticalCenter }

            // Upload to vehicle — gated through pre-flight checklist
            TaraActionButton {
                label:   "⬆  SEND TO AIRCRAFT"
                enabled: _hasMission && globals.activeVehicle
                primary: true
                onClicked: {
                    if (!globals.planMasterControllerPlanView) return
                    // Build warning list
                    var warnings = []
                    var v = globals.activeVehicle
                    if (v) {
                        var pb0  = (v.batteries && v.batteries.count > 0) ? v.batteries.get(0) : null
                        var batt = (pb0 && pb0.percentRemaining) ? pb0.percentRemaining.rawValue : -1
                        if (batt >= 0 && batt < 50)
                            warnings.push("⚡ Power " + Math.round(batt) + "% (recommend ≥50%)")
                        if (v.gps.count.rawValue < 6)
                            warnings.push("◉ GPS only " + v.gps.count.rawValue + " sats (recommend ≥6)")
                    }
                    if (warnings.length > 0) {
                        uploadChecklist.warnings = warnings
                        uploadChecklist.open()
                    } else {
                        globals.planMasterControllerPlanView.sendToVehicle()
                    }
                }
            }

            Rectangle { width: 1; height: parent.height * 0.6; color: Qt.rgba(1,1,1,0.1); anchors.verticalCenter: parent.verticalCenter }

            // Download from vehicle
            TaraActionButton {
                label:   "⬇  GET FROM AIRCRAFT"
                enabled: globals.activeVehicle !== null && globals.activeVehicle !== undefined
                onClicked: {
                    if (globals.planMasterControllerPlanView) {
                        globals.planMasterControllerPlanView.loadFromVehicle()
                    }
                }
            }

            Rectangle { width: 1; height: parent.height * 0.6; color: Qt.rgba(1,1,1,0.1); anchors.verticalCenter: parent.verticalCenter }

            // Clear mission — danger-styled, clearly destructive
            TaraActionButton {
                label:   "✕  CLEAR ALL"
                enabled: _hasMission
                danger:  true
                onClicked: {
                    if (globals.planMasterControllerPlanView) {
                        globals.planMasterControllerPlanView.removeAll()
                    }
                }
            }
        }
    }

    // ── Pre-upload checklist popup ────────────────────────────────────────────
    Popup {
        id:          uploadChecklist
        modal:       true
        focus:       true
        closePolicy: Popup.CloseOnEscape
        x:           Math.round((parent.width  - width)  * 0.5)
        y:           Math.round((parent.height - height) * 0.5)
        width:       ScreenTools.defaultFontPixelWidth * 36
        padding:     0

        property var warnings: []

        background: Rectangle {
            color:        Qt.rgba(0.07, 0.11, 0.15, 0.98)
            radius:       ScreenTools.defaultFontPixelWidth * 0.75
            border.color: Qt.rgba(0.94, 0.62, 0.04, 0.6)
            border.width: 1
        }

        Column {
            width:   parent.width
            padding: ScreenTools.defaultFontPixelWidth * 1.2
            spacing: ScreenTools.defaultFontPixelHeight * 0.5

            // Header
            Text {
                text:            "⚠  PRE-UPLOAD WARNINGS"
                color:           _colorWarning
                font.pixelSize:  ScreenTools.smallFontPixelSize
                font.letterSpacing: 1.5
                font.weight:     Font.Bold
                anchors.horizontalCenter: parent.horizontalCenter
                topPadding:      ScreenTools.defaultFontPixelHeight * 0.4
            }

            Rectangle {
                width: parent.width - ScreenTools.defaultFontPixelWidth * 2.4
                height: 1
                color: Qt.rgba(1,1,1,0.08)
                anchors.horizontalCenter: parent.horizontalCenter
            }

            // Warning items
            Repeater {
                model: uploadChecklist.warnings
                Text {
                    width:       uploadChecklist.width - ScreenTools.defaultFontPixelWidth * 2.4
                    text:        modelData
                    color:       _colorText
                    font.pixelSize: ScreenTools.smallFontPixelSize
                    wrapMode:    Text.WordWrap
                    leftPadding: ScreenTools.defaultFontPixelWidth * 0.4
                }
            }

            // Actions
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: ScreenTools.defaultFontPixelWidth * 1.5
                topPadding: ScreenTools.defaultFontPixelHeight * 0.3
                bottomPadding: ScreenTools.defaultFontPixelHeight * 0.4

                // Cancel
                Rectangle {
                    width:   _cancelLbl.implicitWidth + ScreenTools.defaultFontPixelWidth * 2.5
                    height:  _cancelLbl.implicitHeight + ScreenTools.defaultFontPixelHeight * 0.7
                    radius:  height * 0.4
                    color:   _cancelMa.containsMouse ? Qt.rgba(1,1,1,0.08) : "transparent"
                    border.color: _colorSubtext; border.width: 1
                    Text { id: _cancelLbl; anchors.centerIn: parent; text: "CANCEL"; color: _colorSubtext; font.pixelSize: ScreenTools.smallFontPixelSize; font.letterSpacing: 1 }
                    MouseArea { id: _cancelMa; anchors.fill: parent; hoverEnabled: true; onClicked: uploadChecklist.close() }
                }

                // Upload anyway
                Rectangle {
                    width:   _uploadLbl.implicitWidth + ScreenTools.defaultFontPixelWidth * 2.5
                    height:  _uploadLbl.implicitHeight + ScreenTools.defaultFontPixelHeight * 0.7
                    radius:  height * 0.4
                    color:   _uploadMa.containsMouse ? Qt.rgba(0.94, 0.62, 0.04, 0.35) : Qt.rgba(0.94, 0.62, 0.04, 0.15)
                    border.color: _colorWarning; border.width: 1
                    Text { id: _uploadLbl; anchors.centerIn: parent; text: "UPLOAD ANYWAY"; color: _colorWarning; font.pixelSize: ScreenTools.smallFontPixelSize; font.weight: Font.Bold; font.letterSpacing: 1 }
                    MouseArea {
                        id: _uploadMa; anchors.fill: parent; hoverEnabled: true
                        onClicked: {
                            uploadChecklist.close()
                            if (globals.planMasterControllerPlanView)
                                globals.planMasterControllerPlanView.sendToVehicle()
                        }
                    }
                }
            }
        }
    }

    // File dialogs — plan load/save
    QGCFileDialog {
        id:             loadFileDialog
        title:          qsTr("Open TARA Plan")
        selectExisting: true
        nameFilters:    globals.planMasterControllerPlanView
                            ? globals.planMasterControllerPlanView.loadNameFilters
                            : []
        onAcceptedForLoad: {
            if (globals.planMasterControllerPlanView)
                globals.planMasterControllerPlanView.loadFromFile(file)
        }
    }

    QGCFileDialog {
        id:             saveFileDialog
        title:          qsTr("Save TARA Plan")
        selectExisting: false
        nameFilters:    globals.planMasterControllerPlanView
                            ? globals.planMasterControllerPlanView.saveNameFilters
                            : []
        onAcceptedForSave: {
            if (globals.planMasterControllerPlanView)
                globals.planMasterControllerPlanView.saveToFile(file)
        }
    }

    // ════════════════════════════════════════════════════════════════════════
    // TEMPLATE LAUNCHER — top-right floating button
    // ════════════════════════════════════════════════════════════════════════
    Rectangle {
        id:                     templateButton
        anchors.top:            parent.top
        anchors.topMargin:      ScreenTools.defaultFontPixelHeight * 0.8
        anchors.right:          parent.right
        anchors.rightMargin:    ScreenTools.defaultFontPixelWidth * 1.5
        height:                 ScreenTools.defaultFontPixelHeight * 2.8
        width:                  templateLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * 2.5
        radius:                 height * 0.35
        color:                  _templateMa.containsMouse ? Qt.rgba(0.1, 0.44, 0.73, 0.35) : _colorBG
        border.color:           _colorActive
        border.width:           1
        z:                      QGroundControl.zOrderWidgets

        Text {
            id:                 templateLabel
            anchors.centerIn:   parent
            text:               "⊞  MISSION TEMPLATES"
            color:              _colorActive
            font.pixelSize:     ScreenTools.smallFontPixelSize
            font.letterSpacing: 1.2
            font.weight:        Font.Medium
        }

        MouseArea {
            id:          _templateMa
            anchors.fill: parent
            hoverEnabled: true
            onClicked:   templatePanel.visible = !templatePanel.visible
        }
    }

    // ════════════════════════════════════════════════════════════════════════
    // TEMPLATE PANEL — slides in from right
    // ════════════════════════════════════════════════════════════════════════
    Rectangle {
        id:                  templatePanel
        anchors.top:         templateButton.bottom
        anchors.topMargin:   ScreenTools.defaultFontPixelHeight * 0.4
        anchors.right:       parent.right
        anchors.rightMargin: ScreenTools.defaultFontPixelWidth * 1.5
        width:               ScreenTools.defaultFontPixelWidth * 28
        height:              templateColumn.implicitHeight + ScreenTools.defaultFontPixelHeight * 1.5
        radius:              ScreenTools.defaultFontPixelWidth * 0.75
        color:               Qt.rgba(0.07, 0.11, 0.15, 0.96)
        border.color:        Qt.rgba(1, 1, 1, 0.1)
        border.width:        1
        z:                   QGroundControl.zOrderTopMost
        visible:             false

        Column {
            id:                  templateColumn
            anchors.left:        parent.left
            anchors.right:       parent.right
            anchors.top:         parent.top
            anchors.margins:     ScreenTools.defaultFontPixelWidth * 0.8
            spacing:             ScreenTools.defaultFontPixelHeight * 0.3

            Text {
                text:            "SELECT MISSION TYPE"
                color:           _colorSubtext
                font.pixelSize:  ScreenTools.smallFontPixelSize * 0.9
                font.letterSpacing: 1.5
                leftPadding:     ScreenTools.defaultFontPixelWidth * 0.4
            }

            Rectangle { width: parent.width - ScreenTools.defaultFontPixelWidth; height: 1; color: Qt.rgba(1,1,1,0.08) }

            TaraTemplateEntry {
                icon:  "↗"
                title: "Waypoint Route"
                desc:  "Manually place waypoints on the map"
                onActivated: {
                    templatePanel.visible = false
                    mainWindow.showMessageDialog(
                        qsTr("Waypoint Route"),
                        qsTr("Click on the map in the Plan view to place waypoints. Use the action toolbar on the left to add, remove, or reorder waypoints."))
                }
            }

            TaraTemplateEntry {
                icon:  "⬡"
                title: "Area Survey"
                desc:  "Automated grid scan of a polygon area"
                onActivated: {
                    templatePanel.visible = false
                    mainWindow.showMessageDialog(
                        qsTr("Area Survey"),
                        qsTr("In the Plan view, use the left toolbar and select 'Survey'. Draw a polygon on the map — TARA will generate an optimised grid flight path automatically."))
                }
            }

            TaraTemplateEntry {
                icon:  "◎"
                title: "Orbit / Loiter"
                desc:  "Circle a point of interest"
                onActivated: {
                    templatePanel.visible = false
                    mainWindow.showMessageDialog(
                        qsTr("Orbit / Loiter"),
                        qsTr("Place a waypoint on the map, then set its command to 'Loiter Unlimited' in the item editor on the right panel."))
                }
            }

            TaraTemplateEntry {
                icon:  "⇆"
                title: "Corridor Scan"
                desc:  "Scan along a linear corridor"
                onActivated: {
                    templatePanel.visible = false
                    mainWindow.showMessageDialog(
                        qsTr("Corridor Scan"),
                        qsTr("In the Plan view, use the left toolbar and select 'Corridor Scan'. Draw the corridor centreline on the map — TARA will compute the transect passes automatically."))
                }
            }
        }
    }

    // Dismiss template panel on outside click
    MouseArea {
        anchors.fill: parent
        z:            QGroundControl.zOrderTopMost - 1
        visible:      templatePanel.visible
        onClicked:    templatePanel.visible = false
    }

    // ── Inline components ─────────────────────────────────────────────────────

    component TaraMissionStat: Item {
        property string icon:      ""
        property string label:     ""
        property string value:     "—"
        property color  textColor: _colorText
        property bool   highlight: false

        implicitWidth:  _statCol.implicitWidth
        implicitHeight: _statCol.implicitHeight

        Column {
            id:      _statCol
            spacing: 1
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text:            icon + " " + label
                color:           highlight ? _colorSubtext : Qt.rgba(0.55, 0.6, 0.69, 1)
                font.pixelSize:  ScreenTools.smallFontPixelSize * 0.8
                font.letterSpacing: 1
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text:            value
                color:           textColor
                font.pixelSize:  ScreenTools.smallFontPixelSize
                font.weight:     Font.Medium
            }
        }
    }

    component TaraMissionDivider: Rectangle {
        width:  1
        height: ScreenTools.defaultFontPixelHeight * 2
        color:  Qt.rgba(1, 1, 1, 0.1)
        anchors.verticalCenter: parent.verticalCenter
    }

    component TaraActionButton: Item {
        property string label:   ""
        property bool   enabled: true
        property bool   danger:  false
        property bool   primary: false   // primary = solid fill, larger height (UPLOAD)

        signal clicked()

        // Primary buttons are taller — create visual hierarchy
        implicitWidth:  _aLabel.implicitWidth + ScreenTools.defaultFontPixelWidth * (primary ? 4 : 2)
        implicitHeight: ScreenTools.defaultFontPixelHeight * (primary ? 3.0 : 2.2)

        Rectangle {
            anchors.fill: parent
            radius:       height * 0.3
            color: {
                if (!parent.enabled) return "transparent"
                if (parent.danger)   return (_aMa.containsMouse ? Qt.rgba(0.94, 0.27, 0.27, 0.35) : Qt.rgba(0.94, 0.27, 0.27, 0.15))
                if (parent.primary)  return (_aMa.containsMouse ? Qt.rgba(0.1, 0.44, 0.73, 0.95) : Qt.rgba(0.1, 0.44, 0.73, 0.85))
                return _aMa.containsMouse ? Qt.rgba(0.1, 0.44, 0.73, 0.2) : "transparent"
            }
            border.color: {
                if (!parent.enabled) return Qt.rgba(1,1,1,0.08)
                if (parent.danger)   return "#EF4444"
                if (parent.primary)  return "transparent"
                return _colorActive
            }
            border.width: 1
        }

        Text {
            id:              _aLabel
            anchors.centerIn: parent
            text:            label
            color: {
                if (!parent.enabled) return _colorSubtext
                if (parent.danger)   return "#EF4444"
                if (parent.primary)  return "#FFFFFF"
                return _colorActive
            }
            font.pixelSize:  parent.primary
                             ? ScreenTools.defaultFontPixelHeight * 0.95
                             : ScreenTools.smallFontPixelSize
            font.weight:     parent.primary ? Font.Bold : Font.Normal
            font.letterSpacing: parent.primary ? 1.5 : 1
        }

        MouseArea {
            id:           _aMa
            anchors.fill: parent
            hoverEnabled: true
            enabled:      parent.enabled
            onClicked:    parent.clicked()
        }
    }

    component TaraTemplateEntry: Item {
        property string icon:  ""
        property string title: ""
        property string desc:  ""

        signal activated()

        width:  parent.width
        height: _teRow.implicitHeight + ScreenTools.defaultFontPixelHeight * 0.6

        Rectangle {
            anchors.fill: parent
            radius:       ScreenTools.defaultFontPixelWidth * 0.4
            color:        _teMa.containsMouse ? Qt.rgba(0.1, 0.44, 0.73, 0.15) : "transparent"
        }

        Row {
            id:              _teRow
            anchors.centerIn: parent
            anchors.left:    parent.left
            anchors.right:   parent.right
            anchors.margins: ScreenTools.defaultFontPixelWidth * 0.6
            spacing:         ScreenTools.defaultFontPixelWidth * 0.8

            Text {
                text:           icon
                color:          _colorActive
                font.pixelSize: ScreenTools.defaultFontPixelHeight * 1.2
                anchors.verticalCenter: parent.verticalCenter
            }

            Column {
                spacing: 1
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    text:           title
                    color:          _colorText
                    font.pixelSize: ScreenTools.smallFontPixelSize
                    font.weight:    Font.Medium
                }
                Text {
                    text:           desc
                    color:          _colorSubtext
                    font.pixelSize: ScreenTools.smallFontPixelSize * 0.85
                }
            }
        }

        MouseArea {
            id:           _teMa
            anchors.fill: parent
            hoverEnabled: true
            onClicked:    parent.activated()
        }
    }

}   // _root
