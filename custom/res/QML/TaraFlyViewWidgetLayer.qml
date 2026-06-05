/**
 * TARA GCS — FlyViewWidgetLayer override
 *
 * Replaces the QGC-branded FlyViewWidgetLayer to remove:
 *   • FlyViewToolStrip ("Fly" title + action buttons) — replaced by TaraSidebar
 *   • FlyViewInstrumentPanel (right-side gauge deck) — replaced by TaraFlyViewCustomLayer
 *   • TelemetryValuesBar (bottom telemetry bar) — replaced by TaraFlyViewCustomLayer
 *
 * All safety-critical and functional QGC elements are preserved:
 *   GuidedActionConfirm, VehicleWarnings, VirtualJoystick,
 *   MultiVehicleList, FlyViewMissionCompleteDialog, GripperMenu, MapScale
 */

import QtQuick                  2.12
import QtQuick.Controls         2.4
import QtQuick.Dialogs          1.3
import QtQuick.Layouts          1.12

import QtLocation               5.3
import QtPositioning            5.3
import QtQuick.Window           2.2
import QtQml.Models             2.1

import QGroundControl               1.0
import QGroundControl.Controls      1.0
import QGroundControl.Controllers   1.0
import QGroundControl.FactSystem    1.0
import QGroundControl.FlightDisplay 1.0
import QGroundControl.FlightMap     1.0
import QGroundControl.Palette       1.0
import QGroundControl.ScreenTools   1.0
import QGroundControl.Vehicle       1.0

Item {
    id: _root

    property var    parentToolInsets
    property var    totalToolInsets:    _totalToolInsets
    property var    mapControl

    property var    _activeVehicle:         QGroundControl.multiVehicleManager.activeVehicle
    property var    _planMasterController:  globals.planMasterControllerFlyView
    property var    _missionController:     _planMasterController.missionController
    property var    _geoFenceController:    _planMasterController.geoFenceController
    property var    _rallyPointController:  _planMasterController.rallyPointController
    property var    _guidedController:      globals.guidedControllerFlyView
    property real   _margins:              ScreenTools.defaultFontPixelWidth / 2
    property real   _toolsMargin:          ScreenTools.defaultFontPixelWidth * 0.75
    property rect   _centerViewport:       Qt.rect(0, 0, width, height)
    property real   _rightPanelWidth:      ScreenTools.defaultFontPixelWidth * 30
    property alias  _gripperMenu:          gripperOptions

    // ── Tool insets ──────────────────────────────────────────────────────────
    // FlyViewToolStrip and FlyViewInstrumentPanel removed — pass parent insets
    // through for left/right edges. MapScale still occupies top-center.
    QGCToolInsets {
        id: _totalToolInsets
        leftEdgeTopInset:       parentToolInsets.leftEdgeTopInset
        leftEdgeCenterInset:    parentToolInsets.leftEdgeCenterInset
        leftEdgeBottomInset:    virtualJoystickMultiTouch.visible ? virtualJoystickMultiTouch.leftEdgeBottomInset  : parentToolInsets.leftEdgeBottomInset
        rightEdgeTopInset:      parentToolInsets.rightEdgeTopInset
        rightEdgeCenterInset:   parentToolInsets.rightEdgeCenterInset
        rightEdgeBottomInset:   virtualJoystickMultiTouch.visible ? virtualJoystickMultiTouch.rightEdgeBottomInset : parentToolInsets.rightEdgeBottomInset
        topEdgeLeftInset:       parentToolInsets.topEdgeLeftInset
        topEdgeCenterInset:     mapScale.topEdgeCenterInset
        topEdgeRightInset:      parentToolInsets.topEdgeRightInset
        bottomEdgeLeftInset:    virtualJoystickMultiTouch.visible ? virtualJoystickMultiTouch.bottomEdgeLeftInset  : parentToolInsets.bottomEdgeLeftInset
        bottomEdgeCenterInset:  parentToolInsets.bottomEdgeCenterInset
        bottomEdgeRightInset:   virtualJoystickMultiTouch.visible ? virtualJoystickMultiTouch.bottomEdgeRightInset : parentToolInsets.bottomEdgeRightInset
    }

    // ── Mission complete dialog ───────────────────────────────────────────────
    FlyViewMissionCompleteDialog {
        missionController:    _missionController
        geoFenceController:   _geoFenceController
        rallyPointController: _rallyPointController
    }

    // ── Multi-vehicle selector (top-right, only when >1 vehicle) ─────────────
    Row {
        id:              multiVehiclePanelSelector
        anchors.margins: _toolsMargin
        anchors.top:     parent.top
        anchors.right:   parent.right
        width:           _rightPanelWidth
        spacing:         ScreenTools.defaultFontPixelWidth
        visible:         QGroundControl.multiVehicleManager.vehicles.count > 1 &&
                         QGroundControl.corePlugin.options.flyView.showMultiVehicleList

        property bool showSingleVehiclePanel: !visible || singleVehicleRadio.checked

        QGCMapPalette { id: mapPal; lightColors: true }

        QGCRadioButton {
            id:        singleVehicleRadio
            text:      qsTr("Single")
            checked:   true
            textColor: mapPal.text
        }
        QGCRadioButton {
            text:      qsTr("Multi-Vehicle")
            textColor: mapPal.text
        }
    }

    MultiVehicleList {
        anchors.margins: _toolsMargin
        anchors.top:     multiVehiclePanelSelector.bottom
        anchors.right:   parent.right
        width:           _rightPanelWidth
        height:          parent.height - y - _toolsMargin
        visible:         !multiVehiclePanelSelector.showSingleVehiclePanel
    }

    // ── Guided action confirm (arm / guided mode confirmations) ───────────────
    GuidedActionConfirm {
        anchors.margins:          _toolsMargin
        anchors.top:              parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        z:                        QGroundControl.zOrderTopMost
        guidedController:         _guidedController
        guidedValueSlider:        _guidedValueSlider
    }

    // PhotoVideoControl hidden — TARA gimbal panel handles camera from TaraFlyViewCustomLayer

    // ── Virtual joystick ──────────────────────────────────────────────────────
    Loader {
        id:                       virtualJoystickMultiTouch
        z:                        QGroundControl.zOrderTopMost + 1
        width:                    parent.width - (_pipOverlay.width / 2)
        height:                   Math.min(parent.height * 0.25, ScreenTools.defaultFontPixelWidth * 16)
        visible:                  _virtualJoystickEnabled && !QGroundControl.videoManager.fullScreen &&
                                  !(_activeVehicle ? _activeVehicle.usingHighLatencyLink : false)
        anchors.bottom:           parent.bottom
        anchors.bottomMargin:     parentToolInsets.leftEdgeBottomInset + ScreenTools.defaultFontPixelHeight * 2
        anchors.horizontalCenter: parent.horizontalCenter
        source:                   "qrc:/qml/VirtualJoystick.qml"
        active:                   _virtualJoystickEnabled && !(_activeVehicle ? _activeVehicle.usingHighLatencyLink : false)

        property bool autoCenterThrottle: QGroundControl.settingsManager.appSettings.virtualJoystickAutoCenterThrottle.rawValue
        property bool _virtualJoystickEnabled: QGroundControl.settingsManager.appSettings.virtualJoystick.rawValue

        property real bottomEdgeLeftInset:  parent.height - y
        property real bottomEdgeRightInset: parent.height - y
        property real leftEdgeBottomInset:  visible ? bottomEdgeLeftInset  + width/18 - ScreenTools.defaultFontPixelHeight * 2 : 0
        property real rightEdgeBottomInset: visible ? bottomEdgeRightInset + width/18 - ScreenTools.defaultFontPixelHeight * 2 : 0
    }

    // ── Gripper menu (payload) ────────────────────────────────────────────────
    GripperMenu {
        id: gripperOptions
    }

    // ── Vehicle warnings overlay ──────────────────────────────────────────────
    VehicleWarnings {
        anchors.centerIn: parent
        z:                QGroundControl.zOrderTopMost
    }

    // ── Map scale — anchored to left since tool strip is removed ─────────────
    MapScale {
        id:              mapScale
        anchors.margins: _toolsMargin
        anchors.left:    parent.left
        anchors.top:     parent.top
        mapControl:      _mapControl
        buttonsOnLeft:   false
        visible:         !ScreenTools.isTinyScreen &&
                         QGroundControl.corePlugin.options.flyView.showMapScale &&
                         mapControl.pipState.state === mapControl.pipState.fullState

        property real topEdgeCenterInset: visible ? y + height : 0
    }

    // ── Pre-flight checklist popup ────────────────────────────────────────────
    Component {
        id: preFlightChecklistPopup
        FlyViewPreFlightChecklistPopup { }
    }
}
