// pomo — a pomodoro timer that stays out of the way until it's time to stop.

#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QUrl>

#include "chime.h"
#include "pomodoro.h"
#include "store.h"
#include "theme.h"
#include "translator.h"

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    app.setApplicationName("pomo");
    app.setApplicationVersion("0.1.0");

    // Matches the window to pomo.desktop, so the compositor (Wayland app_id)
    // and the launcher pick up the installed icon.
    app.setDesktopFileName("pomo");
    app.setWindowIcon(QIcon::fromTheme("pomo"));

    QQuickStyle::setStyle("Material");
    // The dense variant keeps the settings rows compact enough to scan.
    qputenv("QT_QUICK_CONTROLS_MATERIAL_VARIANT", "Dense");

    Store store;
    Pomodoro pomo(&store);

    // Installed before anything is translated, and every qsTr() binding is
    // re-evaluated when the language changes, in Omarchy or in the settings.
    Translator translator;
    translator.setOverride(pomo.language());
    app.installTranslator(&translator);

    Theme theme;
    Chime chime(store.soundsDirectory());
    QObject::connect(&pomo, &Pomodoro::sessionFinished, &chime,
                     [&](const QString &phase, const QString &routineName, const QString &nextPhase) {
                         chime.sessionFinished(phase, routineName, nextPhase, pomo.volume());
                     });

    QQmlApplicationEngine engine;
    QObject::connect(&translator, &Translator::changed, &engine, &QQmlEngine::retranslate);
    QObject::connect(&pomo, &Pomodoro::settingsChanged, &translator,
                     [&] { translator.setOverride(pomo.language()); });
    engine.rootContext()->setContextProperty("translator", &translator);
    engine.rootContext()->setContextProperty("theme", &theme);
    engine.rootContext()->setContextProperty("pomo", &pomo);
    engine.rootContext()->setContextProperty("chime", &chime);
    engine.load(QUrl("qrc:/Main.qml"));
    if (engine.rootObjects().isEmpty())
        return 1;

    return app.exec();
}
