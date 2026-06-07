import QtQuick          2.11
import QtQuick.Controls 2.4
import QtQuick.Dialogs  1.3
import QtQuick.Layouts  1.11
import QtQuick.Window   2.11

import QGroundControl               1.0
import QGroundControl.Palette       1.0
import QGroundControl.Controls      1.0
import QGroundControl.ScreenTools   1.0
import QGroundControl.FlightDisplay 1.0
import QGroundControl.FlightMap     1.0

ApplicationWindow {
    id:             mainWindow
    minimumWidth:   ScreenTools.isMobile ? Screen.width  : Math.min(ScreenTools.defaultFontPixelWidth * 100, Screen.width)
    minimumHeight:  ScreenTools.isMobile ? Screen.height : Math.min(ScreenTools.defaultFontPixelWidth * 50, Screen.height)
    visible:        true

    Component.onCompleted: {
        if (ScreenTools.isMobile || Screen.height / ScreenTools.realPixelDensity < 120) {
            mainWindow.showFullScreen()
        } else {
            width  = ScreenTools.isMobile ? Screen.width  : Math.min(250 * Screen.pixelDensity, Screen.width)
            height = ScreenTools.isMobile ? Screen.height : Math.min(150 * Screen.pixelDensity, Screen.height)
        }
        firstRunPromptManager.nextPrompt()
    }

    QtObject {
        id: firstRunPromptManager

        property var currentDialog:     null
        property var rgPromptIds:       QGroundControl.corePlugin.firstRunPromptsToShow()
        property int nextPromptIdIndex: 0

        function clearNextPromptSignal() {
            if (currentDialog) currentDialog.closed.disconnect(nextPrompt)
        }

        function nextPrompt() {
            if (nextPromptIdIndex < rgPromptIds.length) {
                var component = Qt.createComponent(QGroundControl.corePlugin.firstRunPromptResource(rgPromptIds[nextPromptIdIndex]))
                currentDialog = component.createObject(mainWindow)
                currentDialog.closed.connect(nextPrompt)
                currentDialog.open()
                nextPromptIdIndex++
            } else {
                currentDialog = null
                showPreFlightChecklistIfNeeded()
            }
        }
    }

    property var            _rgPreventViewSwitch:   [ false ]
    readonly property real  _topBottomMargins:      ScreenTools.defaultFontPixelHeight * 0.5

    // ── Global Scope Variables ────────────────────────────────────────────────
    QtObject {
        id: globals

        readonly property var  activeVehicle:                 QGroundControl.multiVehicleManager.activeVehicle
        readonly property real defaultTextHeight:             ScreenTools.defaultFontPixelHeight
        readonly property real defaultTextWidth:              ScreenTools.defaultFontPixelWidth
        readonly property var  planMasterControllerFlyView:   flightView.planController
        readonly property var  guidedControllerFlyView:       flightView.guidedController

        property var  planMasterControllerPlanView:  null
        property var  currentPlanMissionItem:        planMasterControllerPlanView ? planMasterControllerPlanView.missionController.currentPlanViewItem : null
        property bool commingFromRIDIndicator:       false
    }

    QGCPalette { id: qgcPal; colorGroupEnabled: true }

    // ── Global alert system — accessible as mainWindow.alertSystem ────────────
    TaraAlertSystem { id: _alertSystem }
    property alias alertSystem: _alertSystem

    // ── Signals ───────────────────────────────────────────────────────────────
    signal armVehicleRequest
    signal forceArmVehicleRequest
    signal disarmVehicleRequest
    signal vtolTransitionToFwdFlightRequest
    signal vtolTransitionToMRFlightRequest
    signal showPreFlightChecklistIfNeeded

    // ── Functions ─────────────────────────────────────────────────────────────
    function pushPreventViewSwitch()  { _rgPreventViewSwitch.push(true) }
    function popPreventViewSwitch() {
        if (_rgPreventViewSwitch.length === 1) {
            console.warn("mainWindow.popPreventViewSwitch called when nothing pushed")
            return
        }
        _rgPreventViewSwitch.pop()
    }
    function preventViewSwitch()  { return _rgPreventViewSwitch[_rgPreventViewSwitch.length - 1] }

    function viewSwitch(currentToolbar) {
        toolDrawer.visible    = false
        toolDrawer.toolSource = ""
        flightView.visible    = false
        planView.visible      = false
        toolbar.currentToolbar = currentToolbar
    }

    function showFlyView() {
        if (!flightView.visible) mainWindow.showPreFlightChecklistIfNeeded()
        viewSwitch(toolbar.flyViewToolbar)
        flightView.visible = true
    }

    function showPlanView() {
        viewSwitch(toolbar.planViewToolbar)
        planView.visible = true
    }

    function showTool(toolTitle, toolSource, toolIcon) {
        toolDrawer.backIcon   = flightView.visible ? "/qmlimages/PaperPlane.svg" : "/qmlimages/Plan.svg"
        toolDrawer.toolTitle  = toolTitle
        toolDrawer.toolSource = toolSource
        toolDrawer.toolIcon   = toolIcon
        toolDrawer.visible    = true
    }

    function showAnalyzeTool()  { toolDrawer.currentToolId = "records";  showTool(qsTr("Flight Records"), "TaraFlightRecordsView.qml", "/qmlimages/Analyze.svg") }
    function showSetupTool()    { toolDrawer.currentToolId = "aircraft"; showTool(qsTr("Aircraft Setup"), "SetupView.qml",   "/qmlimages/Gears.svg")  }
    function showSettingsTool() { toolDrawer.currentToolId = "settings"; showTool(qsTr("Preferences"),    "AppSettings.qml", "/res/QGCLogoWhite")     }

    function showMessageDialog(dialogTitle, dialogText, buttons, acceptFunction) {
        if (buttons === undefined)        buttons = StandardButton.Ok
        if (acceptFunction === undefined) acceptFunction = null
        simpleMessageDialogComponent.createObject(mainWindow, {
            title: dialogTitle, text: dialogText, buttons: buttons, acceptFunction: acceptFunction
        }).open()
    }
    function _showMessageDialog(dialogTitle, dialogText) { showMessageDialog(dialogTitle, dialogText) }

    Component {
        id: simpleMessageDialogComponent
        QGCSimpleMessageDialog {}
    }

    MainWindowSavedState { window: mainWindow }

    property bool _forceClose: false

    function finishCloseProcess() {
        _forceClose = true
        firstRunPromptManager.clearNextPromptSignal()
        QGroundControl.linkManager.shutdown()
        QGroundControl.videoManager.stopVideo()
        mainWindow.close()
    }

    property string closeDialogTitle: qsTr("Close %1").arg(QGroundControl.appName)

    function checkForUnsavedMission() {
        if (globals.planMasterControllerPlanView && globals.planMasterControllerPlanView.dirty) {
            showMessageDialog(closeDialogTitle,
                qsTr("You have a mission edit in progress which has not been saved/sent. If you close you will lose changes. Are you sure you want to close?"),
                StandardButton.Yes | StandardButton.No,
                function() { checkForPendingParameterWrites() })
        } else {
            checkForPendingParameterWrites()
        }
    }

    function checkForPendingParameterWrites() {
        for (var i = 0; i < QGroundControl.multiVehicleManager.vehicles.count; i++) {
            if (QGroundControl.multiVehicleManager.vehicles.get(i).parameterManager.pendingWrites) {
                mainWindow.showMessageDialog(closeDialogTitle,
                    qsTr("You have pending parameter updates to a vehicle. If you close you will lose changes. Are you sure you want to close?"),
                    StandardButton.Yes | StandardButton.No,
                    function() { checkForActiveConnections() })
                return
            }
        }
        checkForActiveConnections()
    }

    function checkForActiveConnections() {
        if (QGroundControl.multiVehicleManager.activeVehicle) {
            mainWindow.showMessageDialog(closeDialogTitle,
                qsTr("There are still active connections to vehicles. Are you sure you want to exit?"),
                StandardButton.Yes | StandardButton.No,
                function() { finishCloseProcess() })
        } else {
            finishCloseProcess()
        }
    }

    onClosing: { if (!_forceClose) { close.accepted = false; checkForUnsavedMission() } }

    background: Item { id: rootBackground; anchors.fill: parent }

    // ── Toolbar compatibility shim — replaces MainToolBar (hidden) ────────────
    // Height 0 / invisible so no visual top bar, but all property references are preserved.
    header: Item {
        id:      toolbar
        height:  0
        visible: false

        property int currentToolbar: flyViewToolbar

        readonly property int flyViewToolbar:   0
        readonly property int planViewToolbar:  1
        readonly property int simpleToolbar:    2

        function dropMessageIndicatorTool() {}
    }

    footer: LogReplayStatusBar {
        visible: QGroundControl.settingsManager.flyViewSettings.showLogReplayStatusBar.rawValue
    }

    // ── Left sidebar navigation ───────────────────────────────────────────────
    TaraSidebar {
        id:             taraSidebar
        anchors.left:   parent.left
        anchors.top:    parent.top
        anchors.bottom: parent.bottom
        width:          Math.max(ScreenTools.defaultFontPixelWidth * 8, 72)
        z:              QGroundControl.zOrderTopMost + 1
        currentView:    toolDrawer.visible ? 2 : toolbar.currentToolbar
        currentToolId:  toolDrawer.visible ? toolDrawer.currentToolId : ""
        visible:        !(QGroundControl.videoManager.fullScreen && flightView.visible)
    }

    // ── Views ─────────────────────────────────────────────────────────────────
    FlyView {
        id:             flightView
        anchors.top:    parent.top
        anchors.bottom: parent.bottom
        anchors.left:   taraSidebar.visible ? taraSidebar.right : parent.left
        anchors.right:  parent.right
    }

    PlanView {
        id:             planView
        anchors.top:    parent.top
        anchors.bottom: parent.bottom
        anchors.left:   taraSidebar.visible ? taraSidebar.right : parent.left
        anchors.right:  parent.right
        visible:        false
    }

    // TARA Plan Overlay — mission stats + template launcher
    TaraPlanOverlay {
        anchors.top:    parent.top
        anchors.bottom: parent.bottom
        anchors.left:   taraSidebar.visible ? taraSidebar.right : parent.left
        anchors.right:  parent.right
        z:              QGroundControl.zOrderWidgets
        visible:        planView.visible
    }

    // ── Tool drawer (Setup / Settings / Analyze) ──────────────────────────────
    // Positioned after sidebar so the sidebar stays visible when tools are open.
    Item {
        id:             toolDrawer
        x:              taraSidebar.visible ? taraSidebar.width : 0
        y:              0
        width:          mainWindow.width - (taraSidebar.visible ? taraSidebar.width : 0)
        height:         mainWindow.height
        z:              QGroundControl.zOrderTopMost
        visible:        false

        property alias  backIcon:    backIcon.source
        property alias  toolTitle:   toolbarDrawerText.text
        property alias  toolSource:  toolDrawerLoader.source
        property alias  toolIcon:    toolIcon.source
        property string currentToolId: ""

        onVisibleChanged: { if (!visible) { toolDrawerLoader.source = ""; currentToolId = "" } }

        // Opaque background so views beneath are fully covered
        Rectangle { anchors.fill: parent; color: "#0A0E1A" }

        // TARA-branded drawer header — replaces QGC paper-plane toolbar
        Rectangle {
            id:             toolDrawerToolbar
            anchors.left:   parent.left
            anchors.right:  parent.right
            anchors.top:    parent.top
            height:         ScreenTools.toolbarHeight
            color:          "#0A0E1A"

            // Left accent bar matching sidebar style
            Rectangle {
                anchors.left:   parent.left
                anchors.top:    parent.top
                anchors.bottom: parent.bottom
                width:          2
                color:          "#1A6FBB"
            }

            // Back button — left side
            Rectangle {
                id:             taraBackBtn
                anchors.left:   parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                width:          ScreenTools.defaultFontPixelHeight * 5
                height:         ScreenTools.defaultFontPixelHeight * 2
                color:          backBtnMa.containsMouse ? "#1E2A3A" : "transparent"
                radius:         4

                Row {
                    anchors.centerIn: parent
                    spacing: 4
                    Text {
                        text:           "←"
                        color:          "#8B98B0"
                        font.pixelSize: ScreenTools.defaultFontPixelHeight * 1.1
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        id:             backTextLabel
                        text:           qsTr("Back")
                        color:          "#8B98B0"
                        font.pixelSize: ScreenTools.defaultFontPixelHeight * 0.9
                        font.letterSpacing: 0.5
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id:           backBtnMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked:    toolDrawer.visible = false
                }
            }

            // Divider
            Rectangle {
                anchors.left:           taraBackBtn.right
                anchors.leftMargin:     ScreenTools.defaultFontPixelWidth
                anchors.verticalCenter: parent.verticalCenter
                width:  1
                height: parent.height * 0.4
                color:  "#1E2A3A"
            }

            // Tool icon + title — center
            Row {
                anchors.left:           taraBackBtn.right
                anchors.leftMargin:     ScreenTools.defaultFontPixelWidth * 3
                anchors.verticalCenter: parent.verticalCenter
                spacing:                ScreenTools.defaultFontPixelWidth * 0.75

                // Keep alias-compatible image placeholders (zero-size, invisible)
                QGCColoredImage {
                    id:      backIcon
                    width:   0; height: 0; visible: false
                    fillMode: Image.PreserveAspectFit
                    color:   "transparent"
                }
                QGCColoredImage {
                    id:      toolIcon
                    width:   ScreenTools.defaultFontPixelHeight * 1.5
                    height:  ScreenTools.defaultFontPixelHeight * 1.5
                    fillMode: Image.PreserveAspectFit
                    mipmap:  true
                    color:   "#1A6FBB"
                    visible: source != ""
                }
                Text {
                    id:                  toolbarDrawerText
                    text:                ""
                    color:               "#F0F4FF"
                    font.pixelSize:      ScreenTools.defaultFontPixelHeight * 1.05
                    font.letterSpacing:  0.8
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        Loader {
            id:             toolDrawerLoader
            anchors.left:   parent.left
            anchors.right:  parent.right
            anchors.top:    toolDrawerToolbar.bottom
            anchors.bottom: parent.bottom

            Connections {
                target:               toolDrawerLoader.item
                ignoreUnknownSignals: true
                onPopout:             toolDrawer.visible = false
            }
        }

        // Aircraft Setup empty-state — shown when drawer is open but no vehicle connected
        Item {
            anchors.left:   parent.left
            anchors.right:  parent.right
            anchors.top:    toolDrawerToolbar.bottom
            anchors.bottom: parent.bottom
            visible:        toolDrawer.currentToolId === "aircraft" &&
                            !QGroundControl.multiVehicleManager.activeVehicle
            z:              1

            Rectangle {
                anchors.fill: parent
                color: "#0D1420"

                Column {
                    anchors.centerIn: parent
                    spacing:          ScreenTools.defaultFontPixelHeight * 0.8

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text:           "⚙"
                        color:          "#243347"
                        font.pixelSize: ScreenTools.defaultFontPixelHeight * 4
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text:           "No Aircraft Connected"
                        color:          "#8B98B0"
                        font.pixelSize: ScreenTools.defaultFontPixelHeight * 1.2
                        font.weight:    Font.Medium
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text:           "Go to Settings → Connections\nto add your aircraft link"
                        color:          "#4A5568"
                        font.pixelSize: ScreenTools.defaultFontPixelHeight * 0.9
                        horizontalAlignment: Text.AlignHCenter
                        lineHeight:     1.4
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width:   connectBtn.implicitWidth + ScreenTools.defaultFontPixelWidth * 4
                        height:  connectBtn.implicitHeight + ScreenTools.defaultFontPixelHeight * 0.8
                        radius:  height * 0.5
                        color:   Qt.rgba(0.1, 0.44, 0.73, 0.85)

                        Text {
                            id:              connectBtn
                            anchors.centerIn: parent
                            text:           "Open Connections"
                            color:          "#F0F4FF"
                            font.pixelSize: ScreenTools.defaultFontPixelHeight * 0.88
                            font.weight:    Font.Medium
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                toolDrawer.visible = false
                                mainWindow.showSettingsTool()
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Global alert strip — shown on all views, all severity tiers ─────────
    TaraAlertStrip {
        id:            _alertStrip
        alertSystem:   _alertSystem
        anchors.left:  taraSidebar.visible ? taraSidebar.right : parent.left
        anchors.right: parent.right
        anchors.top:   parent.top
        z:             QGroundControl.zOrderTopMost + 10
    }

    // ── Fleet battery watcher — feeds alert system ─────────────────────────
    Timer {
        interval: 8000
        repeat:   true
        running:  true
        onTriggered: {
            var vehicles = QGroundControl.multiVehicleManager.vehicles
            var hasCrit  = false
            var hasWarn  = false
            for (var i = 0; i < vehicles.count; i++) {
                var v = vehicles.get(i)
                if (!v) continue
                var vb0 = (v.batteries && v.batteries.count > 0) ? v.batteries.get(0) : null
                var p = (vb0 && vb0.percentRemaining) ? vb0.percentRemaining.rawValue : -1
                if (p >= 0 && p < 10)  { hasCrit = true; break }
                if (p >= 0 && p < 20)   hasWarn = true
            }
            if (hasCrit) {
                _alertSystem.add(_alertSystem.critical,
                    "Fleet: Vehicle battery critical · Check Fleet view", "RTL", "fleet_batt")
            } else if (hasWarn) {
                _alertSystem.add(_alertSystem.warning,
                    "Fleet: Vehicle battery low · Review fleet status", "", "fleet_batt")
            } else {
                _alertSystem.clearTag("fleet_batt")
            }
        }
    }

    // ── Critical Vehicle Message Popup ────────────────────────────────────────
    function showCriticalVehicleMessage(message) {
        indicatorPopup.close()
        if (criticalVehicleMessagePopup.visible || QGroundControl.videoManager.fullScreen) {
            criticalVehicleMessagePopup.dropMessageIndicatorOnClose = true
        } else {
            criticalVehicleMessagePopup.criticalVehicleMessage      = message
            criticalVehicleMessagePopup.dropMessageIndicatorOnClose = false
            criticalVehicleMessagePopup.open()
        }
    }

    Popup {
        id:          criticalVehicleMessagePopup
        y:           ScreenTools.defaultFontPixelHeight
        x:           Math.round((mainWindow.width - width) * 0.5)
        width:       mainWindow.width * 0.55
        height:      criticalVehicleMessageText.contentHeight + ScreenTools.defaultFontPixelHeight * 2
        modal:       false
        focus:       true
        closePolicy: Popup.CloseOnEscape

        property alias criticalVehicleMessage:       criticalVehicleMessageText.text
        property bool  dropMessageIndicatorOnClose:  false

        background: Rectangle {
            anchors.fill: parent
            color:        qgcPal.alertBackground
            radius:       ScreenTools.defaultFontPixelHeight * 0.5
            border.color: qgcPal.alertBorder
            border.width: 2

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top:              parent.top
                anchors.topMargin:        -(height / 2)
                color:                    qgcPal.alertBackground
                radius:                   ScreenTools.defaultFontPixelHeight * 0.25
                border.color:             qgcPal.alertBorder
                border.width:             1
                width:                    vehicleWarningLabel.contentWidth + _m
                height:                   vehicleWarningLabel.contentHeight + _m
                property real _m: ScreenTools.defaultFontPixelHeight * 0.25
                QGCLabel {
                    id:              vehicleWarningLabel
                    anchors.centerIn: parent
                    text:            qsTr("Vehicle Error")
                    font.pointSize:  ScreenTools.smallFontPointSize
                    color:           qgcPal.alertText
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom:           parent.bottom
                anchors.bottomMargin:     -(height / 2)
                color:                    qgcPal.alertBackground
                radius:                   ScreenTools.defaultFontPixelHeight * 0.25
                border.color:             qgcPal.alertBorder
                border.width:             1
                width:                    additionalErrorsLabel.contentWidth + _m
                height:                   additionalErrorsLabel.contentHeight + _m
                visible:                  criticalVehicleMessagePopup.dropMessageIndicatorOnClose
                property real _m: ScreenTools.defaultFontPixelHeight * 0.25
                QGCLabel {
                    id:              additionalErrorsLabel
                    anchors.centerIn: parent
                    text:            qsTr("Additional errors received")
                    font.pointSize:  ScreenTools.smallFontPointSize
                    color:           qgcPal.alertText
                }
            }
        }

        QGCLabel {
            id:              criticalVehicleMessageText
            width:           criticalVehicleMessagePopup.width - ScreenTools.defaultFontPixelHeight
            anchors.centerIn: parent
            wrapMode:        Text.WordWrap
            color:           qgcPal.alertText
            textFormat:      TextEdit.RichText
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                criticalVehicleMessagePopup.close()
                if (criticalVehicleMessagePopup.dropMessageIndicatorOnClose) {
                    criticalVehicleMessagePopup.dropMessageIndicatorOnClose = false
                    QGroundControl.multiVehicleManager.activeVehicle.resetErrorLevelMessages()
                    toolbar.dropMessageIndicatorTool()
                }
            }
        }
    }

    // ── Indicator Popups ──────────────────────────────────────────────────────
    function showIndicatorPopup(item, dropItem, dim) {
        if (dim === undefined) dim = true
        indicatorPopup.currentIndicator = dropItem
        indicatorPopup.currentItem      = item
        indicatorPopup.dim              = dim
        indicatorPopup.open()
    }

    function hideIndicatorPopup() {
        indicatorPopup.close()
        indicatorPopup.currentItem      = null
        indicatorPopup.currentIndicator = null
    }

    Popup {
        id:          indicatorPopup
        padding:     ScreenTools.defaultFontPixelWidth * 0.75
        modal:       true
        focus:       true
        dim:         false
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        property var currentItem:       null
        property var currentIndicator:  null

        background: Rectangle { width: loader.width; height: loader.height; color: Qt.rgba(0,0,0,0) }

        Loader {
            id: loader
            onLoaded: {
                var centerX = mainWindow.contentItem.mapFromItem(indicatorPopup.currentItem, 0, 0).x - (loader.width * 0.5)
                if ((centerX + indicatorPopup.width) > (mainWindow.width - ScreenTools.defaultFontPixelWidth))
                    centerX = mainWindow.width - indicatorPopup.width - ScreenTools.defaultFontPixelWidth
                indicatorPopup.x = centerX
            }
        }

        onOpened: { loader.sourceComponent = indicatorPopup.currentIndicator }
        onClosed:  { loader.sourceComponent = null; indicatorPopup.currentIndicator = null }
    }

    // ── Tool select dialog ────────────────────────────────────────────────────
    function showToolSelectDialog() {
        if (!mainWindow.preventViewSwitch())
            toolSelectDialogComponent.createObject(mainWindow).open()
    }

    Component {
        id: toolSelectDialogComponent
        QGCPopupDialog {
            id:      toolSelectDialog
            title:   qsTr("Select Tool")
            buttons: StandardButton.Close

            property real _toolButtonHeight: ScreenTools.defaultFontPixelHeight * 3
            property real _margins:          ScreenTools.defaultFontPixelWidth

            ColumnLayout {
                width:  innerLayout.width + (toolSelectDialog._margins * 2)
                height: innerLayout.height + (toolSelectDialog._margins * 2)

                ColumnLayout {
                    id:             innerLayout
                    Layout.margins: toolSelectDialog._margins
                    spacing:        ScreenTools.defaultFontPixelWidth

                    SubMenuButton {
                        height:           toolSelectDialog._toolButtonHeight
                        Layout.fillWidth: true
                        text:             qsTr("Aircraft Setup")
                        imageColor:       qgcPal.text
                        imageResource:    "/qmlimages/Gears.svg"
                        onClicked: {
                            if (!mainWindow.preventViewSwitch()) { toolSelectDialog.close(); mainWindow.showSetupTool() }
                        }
                    }
                    SubMenuButton {
                        height:           toolSelectDialog._toolButtonHeight
                        Layout.fillWidth: true
                        text:             qsTr("Flight Records")
                        imageResource:    "/qmlimages/Analyze.svg"
                        imageColor:       qgcPal.text
                        visible:          QGroundControl.corePlugin.showAdvancedUI
                        onClicked: {
                            if (!mainWindow.preventViewSwitch()) { toolSelectDialog.close(); mainWindow.showAnalyzeTool() }
                        }
                    }
                    SubMenuButton {
                        height:           toolSelectDialog._toolButtonHeight
                        Layout.fillWidth: true
                        text:             qsTr("Preferences")
                        imageResource:    "/res/QGCLogoFull"
                        imageColor:       "transparent"
                        visible:          !QGroundControl.corePlugin.options.combineSettingsAndSetup
                        onClicked: {
                            if (!mainWindow.preventViewSwitch()) { toolSelectDialog.close(); mainWindow.showSettingsTool() }
                        }
                    }

                    ColumnLayout {
                        width:            innerLayout.width
                        spacing:          0
                        Layout.alignment: Qt.AlignHCenter

                        QGCLabel {
                            id:                  versionLabel
                            text:                qsTr("%1 Version").arg(QGroundControl.appName)
                            font.pointSize:      ScreenTools.smallFontPointSize
                            wrapMode:            QGCLabel.WordWrap
                            Layout.maximumWidth: parent.width
                            Layout.alignment:    Qt.AlignHCenter
                        }

                        QGCLabel {
                            text:                QGroundControl.qgcVersion
                            font.pointSize:      ScreenTools.smallFontPointSize
                            wrapMode:            QGCLabel.WrapAnywhere
                            Layout.maximumWidth: parent.width
                            Layout.alignment:    Qt.AlignHCenter

                            QGCMouseArea {
                                id:                easterEggMouseArea
                                anchors.topMargin: -versionLabel.height
                                anchors.fill:      parent

                                onClicked: {
                                    if (mouse.modifiers & Qt.ControlModifier) {
                                        QGroundControl.corePlugin.showTouchAreas = !QGroundControl.corePlugin.showTouchAreas
                                        showTouchAreasNotification.open()
                                    } else if (ScreenTools.isMobile || mouse.modifiers & Qt.ShiftModifier) {
                                        if (!QGroundControl.corePlugin.showAdvancedUI) advancedModeOnConfirmation.open()
                                        else advancedModeOffConfirmation.open()
                                    }
                                }
                                onPressAndHold: {
                                    QGroundControl.corePlugin.showTouchAreas = !QGroundControl.corePlugin.showTouchAreas
                                    showTouchAreasNotification.open()
                                }

                                MessageDialog {
                                    id:              showTouchAreasNotification
                                    title:           qsTr("Debug Touch Areas")
                                    text:            qsTr("Touch Area display toggled")
                                    standardButtons: StandardButton.Ok
                                }
                                MessageDialog {
                                    id:              advancedModeOnConfirmation
                                    title:           qsTr("Advanced Mode")
                                    text:            QGroundControl.corePlugin.showAdvancedUIMessage
                                    standardButtons: StandardButton.Yes | StandardButton.No
                                    onYes: { QGroundControl.corePlugin.showAdvancedUI = true; advancedModeOnConfirmation.close() }
                                }
                                MessageDialog {
                                    id:              advancedModeOffConfirmation
                                    title:           qsTr("Advanced Mode")
                                    text:            qsTr("Turn off Advanced Mode?")
                                    standardButtons: StandardButton.Yes | StandardButton.No
                                    onYes: { QGroundControl.corePlugin.showAdvancedUI = false; advancedModeOffConfirmation.close() }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Windowed analyze pages ────────────────────────────────────────────────
    function createrWindowedAnalyzePage(title, source) {
        var p = windowedAnalyzePage.createObject(mainWindow)
        p.title  = title
        p.source = source
    }

    Component {
        id: windowedAnalyzePage
        Window {
            width:   ScreenTools.defaultFontPixelWidth  * 100
            height:  ScreenTools.defaultFontPixelHeight * 40
            visible: true
            property alias source: loader.source
            Rectangle {
                color:        QGroundControl.globalPalette.window
                anchors.fill: parent
                Loader { id: loader; anchors.fill: parent; onLoaded: item.popped = true }
            }
            onClosing: { visible = false; source = "" }
        }
    }

}   // mainWindow
