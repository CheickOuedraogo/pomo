QT += core gui qml quick quickcontrols2 multimedia

CONFIG += c++17 release
TARGET = pomo
TEMPLATE = app

HEADERS += \
    src/chime.h \
    src/gallery.h \
    src/pomodoro.h \
    src/store.h \
    src/theme.h \
    src/translator.h

SOURCES += \
    src/main.cpp \
    src/chime.cpp \
    src/gallery.cpp \
    src/pomodoro.cpp \
    src/store.cpp \
    src/theme.cpp \
    src/translator.cpp

RESOURCES += src/resources.qrc
