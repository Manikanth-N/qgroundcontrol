import QtQuick                      2.11
import QtQuick.Controls             2.4
import QtQml.Models                 2.1

import QGroundControl               1.0
import QGroundControl.ScreenTools   1.0
import QGroundControl.Controls      1.0
import QGroundControl.FlightDisplay 1.0
import QGroundControl.Vehicle       1.0

// TARA GCS — ArduCopter Pre-Flight Checklist
// Loaded via TaraOptions::preFlightChecklistUrl()
Item {
    property var model: _listModel

    PreFlightCheckModel {
        id: _listModel

        // ── Group 1: Sensors & Hardware ──────────────────────────────────────
        PreFlightCheckGroup {
            name: qsTr("1 · Hardware & Sensors")

            // Automated: sensors passing MAVLink SYS_STATUS
            PreFlightSensorsHealthCheck {}

            // Automated: GPS lock
            PreFlightGPSCheck {
                failureSatCount:       9
                allowOverrideSatCount: true
            }

            // Automated: battery level OK
            PreFlightBatteryCheck {
                failurePercent:             25
                allowFailurePercentOverride: false
            }

            // Automated: RC link
            PreFlightRCCheck {}

            // Manual: SIYI camera
            PreFlightCheckButton {
                name:       qsTr("Camera (SIYI)")
                manualText: qsTr("Camera powered? Stream visible? Gimbal moves freely?")
            }

            // Manual: propellers
            PreFlightCheckButton {
                name:       qsTr("Propellers")
                manualText: qsTr("Props mounted, tight, and undamaged?")
            }
        }

        // ── Group 2: Arming & Motor Test ─────────────────────────────────────
        PreFlightCheckGroup {
            name: qsTr("2 · Arm & Motor Test")

            PreFlightCheckButton {
                name:       qsTr("Arm vehicle")
                manualText: qsTr("Arm in a safe mode (STABILIZE / ALT_HOLD). Listen for arming tone.")
            }

            PreFlightCheckButton {
                name:       qsTr("Motor spin")
                manualText: qsTr("Throttle up briefly — all motors spinning? No vibration warning?")
            }

            PreFlightSoundCheck {}
        }

        // ── Group 3: Mission & Airspace ───────────────────────────────────────
        PreFlightCheckGroup {
            name: qsTr("3 · Mission & Environment")

            PreFlightCheckButton {
                name:       qsTr("Mission loaded")
                manualText: qsTr("Mission uploaded to vehicle? Review in TARA Plan view.")
            }

            PreFlightCheckButton {
                name:       qsTr("Geofence")
                manualText: qsTr("Geofence configured and uploaded? Failsafe action set?")
            }

            PreFlightCheckButton {
                name:       qsTr("Wind & weather")
                manualText: qsTr("Wind within rated limits? No precipitation or low cloud?")
            }

            PreFlightCheckButton {
                name:       qsTr("Airspace")
                manualText: qsTr("Airspace clear? NOTAMs checked? Observer in position?")
            }

            PreFlightCheckButton {
                name:       qsTr("Return-to-Launch")
                manualText: qsTr("RTL altitude set above tallest obstacle in flight path?")
            }
        }
    }
}
