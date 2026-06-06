/**
 * TARA GCS — SiYi Camera Control Panel
 *
 * Provides gimbal control, zoom/focus, photo/video, AI tracking,
 * and laser rangefinder via the SiYi TCP backend.
 *
 * Placed bottom-left of the FlyView, replaces the stub gimbalPanel in
 * TaraFlyViewCustomLayer.qml when a SiYi camera is connected.
 *
 * Usage:
 *   TaraSiYiCameraPanel {
 *       anchors.left:   parent.left
 *       anchors.bottom: parent.bottom
 *       anchors.margins: 8
 *   }
 */

import QtQuick                  2.12
import QtQuick.Controls         2.4
import QtQuick.Layouts          1.12

import QGroundControl               1.0
import QGroundControl.Controls      1.0
import QGroundControl.ScreenTools   1.0
import QGroundControl.Palette       1.0

import SiYi.Object 1.0

Item {
    id: _root

    // ── Public API ────────────────────────────────────────────────────────────
    // Set this to true to show the panel (bound to sidebar FLEET button or
    // connected state). When false the item shrinks to zero so it takes no space.
    property bool panelVisible: camera.isConnected

    implicitWidth:  panelVisible ? _panel.implicitWidth  : 0
    implicitHeight: panelVisible ? _panel.implicitHeight : 0

    // ── TARA brand colours ────────────────────────────────────────────────────
    readonly property color _colorMidnight:  "#0A0E1A"
    readonly property color _colorStation:   "#1E2A3A"
    readonly property color _colorHorizon:   "#1A6FBB"
    readonly property color _colorSignal:    "#00D4AA"
    readonly property color _colorWarning:   "#F59E0B"
    readonly property color _colorAlert:     "#EF4444"
    readonly property color _colorText:      "#F0F4FF"
    readonly property color _colorSubtext:   "#8B98B0"

    // ── SiYi handles ─────────────────────────────────────────────────────────
    property SiYiCamera      camera:      SiYi.camera
    property SiYiTransmitter transmitter: SiYi.transmitter
    property bool _camConnected: camera.isConnected

    // ── Drag-to-pan mouse area (covers entire parent to pass pan gestures) ───
    // Not activated here — parent can optionally forward mouse events.

    // ── Main panel ────────────────────────────────────────────────────────────
    Rectangle {
        id:            _panel
        visible:       panelVisible
        width:         _col.implicitWidth  + ScreenTools.defaultFontPixelWidth  * 2.5
        height:        _col.implicitHeight + ScreenTools.defaultFontPixelHeight * 1.5
        radius:        ScreenTools.defaultFontPixelWidth * 0.75
        color:         Qt.rgba(0.07, 0.11, 0.15, 0.88)
        border.color:  Qt.rgba(1, 1, 1, 0.07)
        border.width:  1

        Column {
            id:              _col
            anchors.centerIn: parent
            spacing:          ScreenTools.defaultFontPixelHeight * 0.5

            // ── Header row: CAMERA label + connection dot + transmitter RSSI ──
            Row {
                spacing: ScreenTools.defaultFontPixelWidth * 0.75

                Text {
                    text:           "◫ CAM"
                    color:          _colorHorizon
                    font.pixelSize: ScreenTools.smallFontPixelSize
                    font.letterSpacing: 1.2
                    anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    width:  ScreenTools.defaultFontPixelHeight * 0.5
                    height: width; radius: width * 0.5
                    color:  _camConnected ? _colorSignal : _colorSubtext
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    visible:        transmitter.isConnected
                    text:           transmitter.rssi >= 0 ? transmitter.rssi + "dB" : "—"
                    color:          _rssiColor()
                    font.pixelSize: ScreenTools.smallFontPixelSize * 0.85
                    anchors.verticalCenter: parent.verticalCenter

                    function _rssiColor() {
                        var r = transmitter.rssi
                        if (r < 0)  return _colorSubtext
                        if (r < 20) return _colorAlert
                        if (r < 50) return _colorWarning
                        return _colorSignal
                    }
                }
            }

            // ── Gimbal angle readouts ─────────────────────────────────────────
            Row {
                spacing: ScreenTools.defaultFontPixelWidth * 1.5
                visible: _camConnected

                Column {
                    spacing: 1
                    Text { text: "TILT"; color: _colorSubtext; font.pixelSize: ScreenTools.smallFontPixelSize * 0.8; font.letterSpacing: 0.8 }
                    Text {
                        color: _colorText
                        font.pixelSize: ScreenTools.smallFontPixelSize
                        font.weight: Font.Medium
                        text: {
                            var g = QGroundControl.multiVehicleManager.activeVehicle
                                    ? QGroundControl.multiVehicleManager.activeVehicle.gimbalController.activeGimbal
                                    : null
                            return g ? g.absolutePitch.rawValue.toFixed(1) + "°" : "—"
                        }
                    }
                }
                Column {
                    spacing: 1
                    Text { text: "PAN"; color: _colorSubtext; font.pixelSize: ScreenTools.smallFontPixelSize * 0.8; font.letterSpacing: 0.8 }
                    Text {
                        color: _colorText
                        font.pixelSize: ScreenTools.smallFontPixelSize
                        font.weight: Font.Medium
                        text: {
                            var g = QGroundControl.multiVehicleManager.activeVehicle
                                    ? QGroundControl.multiVehicleManager.activeVehicle.gimbalController.activeGimbal
                                    : null
                            return g ? g.bodyYaw.rawValue.toFixed(1) + "°" : "—"
                        }
                    }
                }
                Column {
                    spacing: 1
                    visible: camera.zoomMultiple > 0
                    Text { text: "ZOOM"; color: _colorSubtext; font.pixelSize: ScreenTools.smallFontPixelSize * 0.8; font.letterSpacing: 0.8 }
                    Text {
                        color: _colorText
                        font.pixelSize: ScreenTools.smallFontPixelSize
                        font.weight: Font.Medium
                        text: camera.zoomMultiple + "×"
                    }
                }
            }

            // ── Laser distance (when active) ───────────────────────────────────
            Row {
                visible: _camConnected && camera.laserStateOn
                spacing: ScreenTools.defaultFontPixelWidth * 0.5

                Text { text: "⊕"; color: _colorWarning; font.pixelSize: ScreenTools.smallFontPixelSize; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    text:           camera.cookedLaserDistance + " m"
                    color:          _colorWarning
                    font.pixelSize: ScreenTools.smallFontPixelSize
                    font.weight:    Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // ── Action button row ─────────────────────────────────────────────
            Row {
                visible: _camConnected
                spacing: ScreenTools.defaultFontPixelWidth * 0.6

                // Zoom in
                CamBtn {
                    iconSrc:     "qrc:/resources/SiYi/ZoomIn.svg"
                    activeIcon:  "qrc:/resources/SiYi/ZoomInGreen.svg"
                    visible:     camera.enableZoom
                    onPressed:   { if (!camera.is4k) { camera.zoom(1); _zoomTimer.zoomDir = 1; _zoomTimer.start() } }
                    onReleased:  { _zoomTimer.stop(); camera.zoom(0) }
                }
                // Zoom out
                CamBtn {
                    iconSrc:     "qrc:/resources/SiYi/ZoomOut.svg"
                    activeIcon:  "qrc:/resources/SiYi/ZoomOutGreen.svg"
                    visible:     camera.enableZoom
                    onPressed:   { if (!camera.is4k) { camera.zoom(-1); _zoomTimer.zoomDir = -1; _zoomTimer.start() } }
                    onReleased:  { _zoomTimer.stop(); camera.zoom(0) }
                }
                // Gimbal center
                CamBtn {
                    iconSrc:     "qrc:/resources/SiYi/Reset.svg"
                    activeIcon:  "qrc:/resources/SiYi/ResetGreen.svg"
                    visible:     camera.enableControl
                    onPressed:   camera.resetPostion()
                }
                // Photo
                CamBtn {
                    iconSrc:     "qrc:/resources/SiYi/Photo.svg"
                    activeIcon:  "qrc:/resources/SiYi/PhotoGreen.svg"
                    visible:     camera.enablePhoto
                    onPressed:   camera.sendCommand(SiYiCamera.CameraCommandTakePhoto)
                }
                // Video record/stop
                CamBtn {
                    iconSrc:     camera.isRecording ? "qrc:/resources/SiYi/Stop.svg" : "qrc:/resources/SiYi/Video.svg"
                    activeIcon:  camera.isRecording ? "qrc:/resources/SiYi/Stop.svg" : "qrc:/resources/SiYi/VideoGreen.svg"
                    visible:     camera.enableVideo
                    onPressed:   camera.sendRecodingCommand(camera.isRecording ? SiYiCamera.CloseRecording : SiYiCamera.OpenRecording)
                }
                // Laser toggle
                CamBtn {
                    iconSrc:     camera.laserStateOn ? "qrc:/resources/SiYi/LaserDistanceGreen.svg" : "qrc:/resources/SiYi/LaserDistance.svg"
                    activeIcon:  "qrc:/resources/SiYi/LaserDistanceGreen.svg"
                    visible:     camera.enableLaser
                    onPressed:   camera.setLaserState(camera.laserStateOn ? SiYiCamera.LaserStateOff : SiYiCamera.LaserStateOn)
                }
                // AI track toggle
                CamBtn {
                    iconSrc:     camera.aiModeOn ? (camera.isTracking ? "qrc:/resources/SiYi/AiRed.svg" : "qrc:/resources/SiYi/AiGreen.svg") : "qrc:/resources/SiYi/Ai.svg"
                    activeIcon:  "qrc:/resources/SiYi/AiGreen.svg"
                    visible:     camera.enableAi
                    onPressed: {
                        if (camera.aiModeOn) {
                            if (camera.isTracking) camera.setTrackingTarget(false, 0, 0)
                            else camera.setAiModel(SiYiCamera.AiModeOff)
                        } else {
                            camera.setAiModel(SiYiCamera.AiModeOn)
                        }
                    }
                }
            }
        }
    }

    // ── Zoom repeat timer ─────────────────────────────────────────────────────
    Timer {
        id: _zoomTimer
        property int zoomDir: 0
        interval: 100; repeat: true; running: false
        onTriggered: camera.zoom(zoomDir)
    }

    // ── Reusable icon button component ────────────────────────────────────────
    component CamBtn: Item {
        property string iconSrc:    ""
        property string activeIcon: ""
        signal pressed()
        signal released()

        property bool _isDown: false
        implicitWidth:  ScreenTools.defaultFontPixelHeight * 2.2
        implicitHeight: ScreenTools.defaultFontPixelHeight * 2.2

        Rectangle {
            anchors.fill: parent
            radius:       width * 0.5
            color:        parent._isDown ? Qt.rgba(0.1, 0.44, 0.73, 0.25) : "transparent"
            border.color: parent._isDown ? _colorHorizon : "transparent"
            border.width: 1
        }

        Image {
            anchors.centerIn: parent
            width:  parent.width  * 0.72
            height: parent.height * 0.72
            source:   parent._isDown && parent.activeIcon !== "" ? parent.activeIcon : parent.iconSrc
            fillMode: Image.PreserveAspectFit
            mipmap:   true
        }

        MouseArea {
            anchors.fill: parent
            onPressed:  { parent._isDown = true;  parent.pressed()  }
            onReleased: { parent._isDown = false; parent.released() }
        }
    }
}
