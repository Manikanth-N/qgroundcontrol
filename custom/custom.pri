message("TARA GCS Custom Build Loading...")

# ─── Version ─────────────────────────────────────────────────────────────────
TARA_VER_MAJOR      = 1
TARA_VER_MINOR      = 0
TARA_VER_PATCH      = 0

DEFINES -= APP_VERSION_STR=\"\\\"$$APP_VERSION_STR\\\"\"
DEFINES += APP_VERSION_STR=\"\\\"$$TARA_VER_MAJOR.$$TARA_VER_MINOR.$$TARA_VER_PATCH\\\"\"
DEFINES -= DAILY_BUILD

# ─── Application identity ────────────────────────────────────────────────────
DEFINES += CUSTOMHEADER=\"\\\"TaraPlugin.h\\\"\"
DEFINES += CUSTOMCLASS=TaraPlugin

TARGET   = TaraGCS

DEFINES += QGC_APPLICATION_NAME='"\\\"TARA GCS\\\""'
DEFINES += QGC_ORG_NAME=\"\\\"tarauav.com\\\"\"
DEFINES += QGC_ORG_DOMAIN=\"\\\"com.tarauav\\\"\"

QGC_APP_NAME        = "TARA GCS"
QGC_BINARY_NAME     = "TaraGCS"
QGC_ORG_NAME        = "TARA UAV"
QGC_ORG_DOMAIN      = "com.tarauav"
QGC_APP_DESCRIPTION = "TARA Ground Control Station"
QGC_APP_COPYRIGHT   = "Copyright (C) 2024 TARA UAV. All rights reserved."

# ─── Firmware support ────────────────────────────────────────────────────────
# Keep full ArduPilot support — disable only PX4 factory
# TARA GCS is ArduPilot-first; we disable PX4 plugin factory.
# The APM plugin and factory remain; all ArduPilot vehicle types are supported.
CONFIG += QGC_DISABLE_PX4_PLUGIN_FACTORY

# ─── Custom plugin class ─────────────────────────────────────────────────────
INCLUDEPATH += $$PWD/src
INCLUDEPATH += $$PWD/src/SiYi

SOURCES += \
    $$PWD/src/TaraPlugin.cc \
    $$PWD/src/TaraOptions.cc \
    $$PWD/src/SiYi/SiYi.cc \
    $$PWD/src/SiYi/SiYiCamera.cc \
    $$PWD/src/SiYi/SiYiCrcApi.cc \
    $$PWD/src/SiYi/SiYiTcpClient.cc \
    $$PWD/src/SiYi/SiYiTransmitter.cc

HEADERS += \
    $$PWD/src/TaraPlugin.h \
    $$PWD/src/TaraOptions.h \
    $$PWD/src/SiYi/SiYi.h \
    $$PWD/src/SiYi/SiYiCamera.h \
    $$PWD/src/SiYi/SiYiCrcApi.h \
    $$PWD/src/SiYi/SiYiTcpClient.h \
    $$PWD/src/SiYi/SiYiTransmitter.h

# ─── Custom resources ────────────────────────────────────────────────────────
RESOURCES += $$PWD/custom.qrc
