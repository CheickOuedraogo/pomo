QT += core gui quick quickcontrols2 multimedia testlib
CONFIG += c++17 testcase
TARGET = pomo_tests
TEMPLATE = app

INCLUDEPATH += ../src

HEADERS += ../src/gallery.h ../src/pomodoro.h ../src/store.h ../src/theme.h ../src/translator.h
SOURCES += pomo_tests.cpp ../src/gallery.cpp ../src/pomodoro.cpp ../src/store.cpp ../src/theme.cpp ../src/translator.cpp
