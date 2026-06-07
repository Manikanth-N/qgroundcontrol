/**
 * TARA GCS — Flight Records View
 * Replaces QGC AnalyzeView.qml (QC1 TableView with white background).
 * Dark-themed, operator-focused, QC2 native.
 *
 * Operator section: Flight Records (log list + download)
 * Advanced section: Photo Mapping, Signal Diagnostics, Console (in separate windows)
 */

import QtQuick          2.12
import QtQuick.Controls 2.4
import QtQuick.Layouts  1.12
import QtQuick.Dialogs  1.2

import QGroundControl               1.0
import QGroundControl.Palette       1.0
import QGroundControl.Controls      1.0
import QGroundControl.Controllers   1.0
import QGroundControl.ScreenTools   1.0

Rectangle {
    id: _root
    color: "#0A0E1A"

    signal popout()

    readonly property color _colorBG:       "#0A0E1A"
    readonly property color _colorSurface:  "#111827"
    readonly property color _colorBorder:   "#1E2A3A"
    readonly property color _colorHorizon:  "#1A6FBB"
    readonly property color _colorSignal:   "#00D4AA"
    readonly property color _colorWarning:  "#F59E0B"
    readonly property color _colorAlert:    "#EF4444"
    readonly property color _colorText:     "#F0F4FF"
    readonly property color _colorSubtext:  "#8B98B0"

    readonly property real _fs:  ScreenTools.defaultFontPixelHeight
    readonly property real _fw:  ScreenTools.defaultFontPixelWidth

    LogDownloadController {
        id: logController
    }

    GeoTagController {
        id: geoController
    }

    // ── Advanced panel toggle ────────────────────────────────────────────────
    property bool _advancedOpen: false

    ColumnLayout {
        anchors.fill:    parent
        anchors.margins: _fw * 1.5
        spacing:         _fs * 0.8

        // ── Section header ──────────────────────────────────────────────────
        Row {
            Layout.fillWidth: true
            spacing: _fw * 2

            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    text:           qsTr("Flight Records")
                    color:          _colorText
                    font.pixelSize: _fs * 1.4
                    font.weight:    Font.Medium
                    font.letterSpacing: 0.5
                }
                Text {
                    text:           logController.model.count > 0
                                    ? qsTr("%1 flights on aircraft").arg(logController.model.count)
                                    : qsTr("Connect aircraft and tap Refresh")
                    color:          _colorSubtext
                    font.pixelSize: _fs * 0.85
                }
            }

            Item { Layout.fillWidth: true }

            // Selection counter
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: _selectedCount > 0
                text:    _selectedCount + " selected"
                color:   _colorHorizon
                font.pixelSize: _fs * 0.9
                property int _selectedCount: {
                    var n = 0
                    for (var i = 0; i < logController.model.count; i++) {
                        var o = logController.model.get(i)
                        if (o && o.selected) n++
                    }
                    return n
                }
            }

            // Refresh button
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width:   _refreshLabel.implicitWidth + _fw * 3
                height:  _fs * 2.4
                radius:  height * 0.5
                color:   _refreshMa.containsMouse
                         ? Qt.rgba(0.1, 0.44, 0.73, 0.35)
                         : Qt.rgba(0.1, 0.44, 0.73, 0.2)
                border.color: _colorHorizon
                border.width: 1.5
                enabled: !logController.requestingList && !logController.downloadingLogs

                Text {
                    id: _refreshLabel
                    anchors.centerIn: parent
                    text:           logController.requestingList ? qsTr("Loading…") : qsTr("Refresh")
                    color:          _colorHorizon
                    font.pixelSize: _fs * 0.9
                    font.weight:    Font.Medium
                    font.letterSpacing: 1
                }
                MouseArea {
                    id: _refreshMa; anchors.fill: parent; hoverEnabled: true
                    onClicked: {
                        if (!QGroundControl.multiVehicleManager.activeVehicle ||
                             QGroundControl.multiVehicleManager.activeVehicle.isOfflineEditingVehicle) {
                            mainWindow.showMessageDialog(
                                qsTr("No Aircraft Connected"),
                                qsTr("Connect to your aircraft to access flight records.")
                            )
                        } else {
                            logController.refresh()
                        }
                    }
                }
            }
        }

        // Divider
        Rectangle { Layout.fillWidth: true; height: 1; color: _colorBorder }

        // ── Column headers ──────────────────────────────────────────────────
        Row {
            Layout.fillWidth: true
            leftPadding:  _fw * 1.5
            rightPadding: _fw * 1.5
            spacing:      0

            Text {
                width:          _fw * 6
                text:           qsTr("#")
                color:          _colorSubtext
                font.pixelSize: _fs * 0.78
                font.letterSpacing: 0.8
            }
            Text {
                width:          _fw * 28
                text:           qsTr("DATE & TIME")
                color:          _colorSubtext
                font.pixelSize: _fs * 0.78
                font.letterSpacing: 0.8
            }
            Text {
                width:          _fw * 14
                text:           qsTr("SIZE")
                color:          _colorSubtext
                font.pixelSize: _fs * 0.78
                font.letterSpacing: 0.8
            }
            Text {
                text:           qsTr("STATUS")
                color:          _colorSubtext
                font.pixelSize: _fs * 0.78
                font.letterSpacing: 0.8
            }
        }

        // ── Log list ────────────────────────────────────────────────────────
        Rectangle {
            Layout.fillWidth:  true
            Layout.fillHeight: true
            color:             _colorSurface
            radius:            _fs * 0.5
            border.color:      _colorBorder
            border.width:      1
            clip:              true

            // Loading overlay
            Item {
                anchors.centerIn: parent
                visible: logController.requestingList
                Column {
                    anchors.centerIn: parent
                    spacing: _fs * 0.8
                    BusyIndicator {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width:  _fs * 2.5
                        height: width
                        running: logController.requestingList
                        palette.dark: _colorHorizon
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text:           qsTr("Loading flight records…")
                        color:          _colorSubtext
                        font.pixelSize: _fs * 0.9
                    }
                }
            }

            // Empty state
            Item {
                anchors.centerIn: parent
                visible: !logController.requestingList && logController.model.count === 0
                Column {
                    anchors.centerIn: parent
                    spacing: _fs * 0.6
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text:           "◈"
                        color:          _colorBorder
                        font.pixelSize: _fs * 3
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text:           qsTr("No flight records found")
                        color:          _colorSubtext
                        font.pixelSize: _fs * 1.0
                        font.weight:    Font.Medium
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text:           qsTr("Connect your aircraft and tap Refresh")
                        color:          Qt.rgba(0.55, 0.6, 0.69, 0.7)
                        font.pixelSize: _fs * 0.85
                    }
                }
            }

            // Log rows
            ListView {
                id: _logListView
                anchors.fill:      parent
                anchors.margins:   1
                clip:              true
                model:             logController.model
                visible:           !logController.requestingList && logController.model.count > 0

                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                }

                delegate: Rectangle {
                    id: _row
                    width:  ListView.view.width
                    height: _fs * 3.2

                    property var  _log:      logController.model.get(index)
                    property bool _selected: _log ? _log.selected : false
                    property bool _hovered:  _rowMa.containsMouse

                    color: {
                        if (_selected) return Qt.rgba(0.1, 0.44, 0.73, 0.2)
                        if (_hovered)  return Qt.rgba(1, 1, 1, 0.04)
                        return "transparent"
                    }

                    // Bottom divider
                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.left:   parent.left
                        anchors.right:  parent.right
                        height:         1
                        color:          _colorBorder
                        opacity:        0.5
                    }

                    // Selection indicator bar (left edge)
                    Rectangle {
                        anchors.left:   parent.left
                        anchors.top:    parent.top
                        anchors.bottom: parent.bottom
                        width:          2
                        color:          _colorHorizon
                        visible:        _selected
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left:           parent.left
                        anchors.right:          parent.right
                        anchors.leftMargin:     _fw * 1.5
                        anchors.rightMargin:    _fw * 1.5
                        spacing:                0

                        // ID
                        Text {
                            width:          _fw * 6
                            anchors.verticalCenter: parent.verticalCenter
                            text:           _log ? "#" + _log.id : ""
                            color:          _selected ? _colorHorizon : _colorSubtext
                            font.pixelSize: _fs * 0.85
                            font.weight:    _selected ? Font.Medium : Font.Normal
                        }

                        // Date / time
                        Text {
                            width:          _fw * 28
                            anchors.verticalCenter: parent.verticalCenter
                            text: {
                                if (!_log || !_log.received) return "—"
                                var d = _log.time
                                if (!d || d.getUTCFullYear() < 2010) return "Date unknown"
                                return d.toLocaleString(undefined, "short")
                            }
                            color:          _colorText
                            font.pixelSize: _fs * 0.9
                            font.weight:    _selected ? Font.Medium : Font.Normal
                            elide:          Text.ElideRight
                        }

                        // Size
                        Text {
                            width:          _fw * 14
                            anchors.verticalCenter: parent.verticalCenter
                            text:           _log ? _log.sizeStr : "—"
                            color:          _colorSubtext
                            font.pixelSize: _fs * 0.85
                        }

                        // Status
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width:   _statusTxt.implicitWidth + _fw * 2
                            height:  _fs * 1.6
                            radius:  height * 0.5
                            visible: _log && _log.status && _log.status.length > 0
                            color: {
                                if (!_log) return "transparent"
                                var s = _log.status
                                if (s === "Downloaded") return Qt.rgba(0.0, 0.83, 0.67, 0.15)
                                if (s === "Downloading") return Qt.rgba(0.1, 0.44, 0.73, 0.15)
                                return Qt.rgba(0.55, 0.6, 0.69, 0.1)
                            }
                            border.color: {
                                if (!_log) return "transparent"
                                var s = _log.status
                                if (s === "Downloaded") return _colorSignal
                                if (s === "Downloading") return _colorHorizon
                                return _colorSubtext
                            }
                            border.width: 1
                            Text {
                                id: _statusTxt
                                anchors.centerIn: parent
                                text:           _log ? _log.status : ""
                                color: {
                                    if (!_log) return _colorSubtext
                                    var s = _log.status
                                    if (s === "Downloaded") return _colorSignal
                                    if (s === "Downloading") return _colorHorizon
                                    return _colorSubtext
                                }
                                font.pixelSize: _fs * 0.75
                                font.weight:    Font.Medium
                                font.letterSpacing: 0.5
                            }
                        }
                    }

                    MouseArea {
                        id:           _rowMa
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            if (_log) _log.selected = !_log.selected
                        }
                    }
                }
            }
        }

        // ── Action bar ──────────────────────────────────────────────────────
        Row {
            Layout.fillWidth: true
            spacing:          _fw * 1.5

            // Download selected (primary)
            Rectangle {
                property int _selCount: {
                    var n = 0
                    for (var i = 0; i < logController.model.count; i++) {
                        var o = logController.model.get(i)
                        if (o && o.selected) n++
                    }
                    return n
                }
                width:   _dlLabel.implicitWidth + _fw * 4
                height:  _fs * 2.8
                radius:  height * 0.5
                enabled: _selCount > 0 && !logController.requestingList && !logController.downloadingLogs
                color:   enabled
                         ? (_dlMa.containsMouse ? Qt.rgba(0.1, 0.44, 0.73, 0.9) : Qt.rgba(0.1, 0.44, 0.73, 0.75))
                         : Qt.rgba(0.1, 0.44, 0.73, 0.25)
                Text {
                    id: _dlLabel
                    anchors.centerIn: parent
                    text:           logController.downloadingLogs
                                    ? qsTr("Downloading…")
                                    : (_selCount > 0
                                       ? qsTr("Download %1 flight%2").arg(_selCount).arg(_selCount > 1 ? "s" : "")
                                       : qsTr("Select flights to download"))
                    color:          parent.enabled ? "#FFFFFF" : _colorSubtext
                    font.pixelSize: _fs * 0.9
                    font.weight:    Font.Medium
                    font.letterSpacing: 0.5
                }
                MouseArea {
                    id:           _dlMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        if (!parent.enabled) return
                        if (ScreenTools.isMobile) {
                            logController.download()
                        } else {
                            folderDialog.open()
                        }
                    }
                }
            }

            // Select all
            Rectangle {
                width:   _selAllLabel.implicitWidth + _fw * 3
                height:  _fs * 2.8
                radius:  height * 0.5
                color:   "transparent"
                border.color: _colorSubtext
                border.width: 1
                visible: logController.model.count > 0
                Text {
                    id: _selAllLabel
                    anchors.centerIn: parent
                    text:           qsTr("Select All")
                    color:          _colorSubtext
                    font.pixelSize: _fs * 0.85
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        for (var i = 0; i < logController.model.count; i++) {
                            var o = logController.model.get(i)
                            if (o) o.selected = true
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true; width: 1 }

            // Cancel (when active)
            Rectangle {
                visible: logController.requestingList || logController.downloadingLogs
                width:   _cancelLabel.implicitWidth + _fw * 3
                height:  _fs * 2.8
                radius:  height * 0.5
                color:   "transparent"
                border.color: _colorSubtext
                border.width: 1
                Text {
                    id: _cancelLabel
                    anchors.centerIn: parent
                    text:  qsTr("Cancel")
                    color: _colorSubtext
                    font.pixelSize: _fs * 0.85
                }
                MouseArea { anchors.fill: parent; onClicked: logController.cancel() }
            }

            // Erase all (danger)
            Rectangle {
                visible: logController.model.count > 0 && !logController.requestingList && !logController.downloadingLogs
                width:   _eraseLabel.implicitWidth + _fw * 3
                height:  _fs * 2.8
                radius:  height * 0.5
                color:   "transparent"
                border.color: _colorAlert
                border.width: 1
                Text {
                    id: _eraseLabel
                    anchors.centerIn: parent
                    text:  qsTr("Erase All")
                    color: _colorAlert
                    font.pixelSize: _fs * 0.85
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: mainWindow.showMessageDialog(
                        qsTr("Erase All Flight Records"),
                        qsTr("All flight records will be permanently deleted from the aircraft. This cannot be undone."),
                        StandardButton.Yes | StandardButton.No,
                        function() { logController.eraseAll() }
                    )
                }
            }
        }

        // Divider
        Rectangle { Layout.fillWidth: true; height: 1; color: _colorBorder }

        // ── Advanced tools section (collapsed by default) ────────────────────
        Column {
            Layout.fillWidth: true
            spacing:          _fs * 0.8

            // Toggle header
            Row {
                spacing: _fw * 1
                MouseArea {
                    width:  _advHeader.implicitWidth + _fw * 2
                    height: _fs * 2
                    onClicked: _advancedOpen = !_advancedOpen
                    Row {
                        id: _advHeader
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: _fw * 0.8
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text:           _advancedOpen ? "▾" : "▸"
                            color:          _colorSubtext
                            font.pixelSize: _fs * 0.85
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text:           qsTr("Advanced Tools")
                            color:          _colorSubtext
                            font.pixelSize: _fs * 0.85
                            font.letterSpacing: 0.5
                        }
                    }
                }
            }

            // Advanced tool links (operator-renamed)
            Row {
                visible:  _advancedOpen
                spacing:  _fw * 1.5

                Repeater {
                    model: [
                        { label: "Photo Mapping",        subtitle: "Geotag images from flight",  page: "GeoTagPage.qml",            icon: "◉" },
                        { label: "Signal Diagnostics",   subtitle: "Inspect MAVLink telemetry",  page: "MAVLinkInspectorPage.qml",  icon: "▲▼" },
                        { label: "Console",              subtitle: "Direct aircraft commands",   page: "MavlinkConsolePage.qml",    icon: ">" },
                        { label: "Vibration",            subtitle: "Review airframe vibration",  page: "VibrationPage.qml",         icon: "~" }
                    ]

                    Rectangle {
                        width:   _fw * 22
                        height:  _fs * 4
                        radius:  _fs * 0.4
                        color:   _advToolMa.containsMouse
                                 ? Qt.rgba(1, 1, 1, 0.06)
                                 : Qt.rgba(1, 1, 1, 0.03)
                        border.color: _colorBorder
                        border.width: 1

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left:           parent.left
                            anchors.leftMargin:     _fw * 1.2
                            spacing:                _fs * 0.15

                            Row {
                                spacing: _fw * 0.5
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text:           modelData.icon
                                    color:          _colorSubtext
                                    font.pixelSize: _fs * 0.9
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text:           modelData.label
                                    color:          _colorText
                                    font.pixelSize: _fs * 0.88
                                    font.weight:    Font.Medium
                                }
                            }
                            Text {
                                text:           modelData.subtitle
                                color:          _colorSubtext
                                font.pixelSize: _fs * 0.72
                            }
                        }

                        MouseArea {
                            id:           _advToolMa
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked:    mainWindow.createrWindowedAnalyzePage(modelData.label, modelData.page)
                        }
                    }
                }
            }
        }
    }

    // Folder picker dialog
    QGCFileDialog {
        id: folderDialog
        title:          qsTr("Select download folder")
        selectExisting: true
        folder:         QGroundControl.settingsManager.appSettings.logSavePath
        selectFolder:   true

        onAcceptedForLoad: {
            logController.download(file)
            close()
        }
    }
}
