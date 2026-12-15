// pomo — a pomodoro timer that stays out of the way until it's time to stop.

#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QUrl>

#include "chime.h"
#include "gallery.h"
#include "pomodoro.h"
#include "store.h"
#include "theme.h"
#include "translator.h"

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    app.setApplicationName("pomo");
    app.setApplicationVersion("0.2.0");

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

    // However the app is closed, the time already worked is kept.
    QObject::connect(&app, &QCoreApplication::aboutToQuit, &pomo, &Pomodoro::keepWork);

    Gallery gallery;
    auto configureGallery = [&] {
        const QVariantMap images = pomo.images();
        gallery.configure(images.value("enabled").toBool(), images.value("folder").toString(),
                          images.value("shuffle").toBool(), images.value("interval").toInt());
    };
    configureGallery();
    QObject::connect(&pomo, &Pomodoro::settingsChanged, &gallery, configureGallery);
    QObject::connect(&pomo, &Pomodoro::phaseChanged, &gallery,
                     [&] { gallery.setOnBreak(pomo.phase() != "work"); });
    QObject::connect(&pomo, &Pomodoro::sessionFinished, &gallery, &Gallery::newSession);

    QQmlApplicationEngine engine;
    QObject::connect(&translator, &Translator::changed, &engine, &QQmlEngine::retranslate);
    QObject::connect(&pomo, &Pomodoro::settingsChanged, &translator,
                     [&] { translator.setOverride(pomo.language()); });
    engine.rootContext()->setContextProperty("translator", &translator);
    engine.rootContext()->setContextProperty("theme", &theme);
    engine.rootContext()->setContextProperty("pomo", &pomo);
    engine.rootContext()->setContextProperty("chime", &chime);
    engine.rootContext()->setContextProperty("gallery", &gallery);
    engine.load(QUrl("qrc:/Main.qml"));
    if (engine.rootObjects().isEmpty())
        return 1;

    return app.exec();
}
