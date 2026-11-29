#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QtTest>

#include "pomodoro.h"
#include "store.h"
#include "theme.h"
#include "translator.h"

class PomoTests : public QObject {
    Q_OBJECT

private slots:
    void startsOnTheFirstWorkPreset()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        QCOMPARE(pomo.name(), QString("FOCUS"));
        QCOMPARE(pomo.kind(), QString("work"));
        QCOMPARE(pomo.remainingMs(), 25 * 60 * 1000);
        QVERIFY(!pomo.started());
    }

    void togglePausesAndKeepsTime()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        pomo.toggle();
        QVERIFY(pomo.running());
        QTest::qWait(250);
        pomo.toggle();
        QVERIFY(!pomo.running());
        QVERIFY(pomo.started());
        const int paused = pomo.remainingMs();
        QVERIFY(paused < 25 * 60 * 1000);
        QTest::qWait(150);
        QCOMPARE(pomo.remainingMs(), paused);

        pomo.reset();
        QVERIFY(!pomo.started());
        QCOMPARE(pomo.remainingMs(), 25 * 60 * 1000);
    }

    void workThenItsOwnBreakThenBackToWork()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        pomo.select(pomo.indexOf("deep"));
        pomo.complete();
        QCOMPARE(pomo.name(), QString("RESPIRE"));
        pomo.complete();
        QCOMPARE(pomo.name(), QString("DEEP WORK"));
    }

    void autoStartFollowsTheSettings()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        QSignalSpy finished(&pomo, &Pomodoro::sessionFinished);

        pomo.complete();
        QVERIFY(pomo.running());
        QCOMPARE(finished.last().at(3).toString(), QString("break"));
        QCOMPARE(finished.last().at(5).toBool(), true);

        pomo.complete();
        QVERIFY(!pomo.running());
        QCOMPARE(finished.last().at(5).toBool(), false);

        pomo.setAutoStartBreaks(false);
        pomo.complete();
        QVERIFY(!pomo.running());
    }

    void longBreakComesEveryNSessions()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        pomo.setLongBreakEvery(2);

        pomo.complete();
        QCOMPARE(pomo.name(), QString("PAUSE"));
        pomo.complete();
        pomo.complete();
        QCOMPARE(pomo.name(), QString("GRANDE PAUSE"));
        QCOMPARE(pomo.cycleDone(), 2);
        pomo.complete();
        QCOMPARE(pomo.cycleDone(), 0);
        QCOMPARE(pomo.name(), QString("FOCUS"));
    }

    void skippingRecordsNothing()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        pomo.skip();
        QCOMPARE(pomo.kind(), QString("break"));
        QCOMPARE(pomo.todaySessions(), 0);
        QCOMPARE(pomo.cycleDone(), 0);
    }

    void finishedWorkIsRecordedAndCounted()
    {
        QTemporaryDir dir;
        {
            Store store(dir.path() + "/config", dir.path() + "/data");
            Pomodoro pomo(&store);
            pomo.complete();
            pomo.complete();
            pomo.complete();
            QCOMPARE(pomo.todaySessions(), 2);
            QCOMPARE(pomo.todayFocusSeconds(), 50 * 60);
        }
        Store reopened(dir.path() + "/config", dir.path() + "/data");
        QCOMPARE(reopened.sessionsOn(QDate::currentDate()), 2);
    }

    void streakCountsDaysInARow()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        const QDate today = QDate::currentDate();
        const QTime noon(12, 0);
        store.recordSession("FOCUS", 1500, QDateTime(today.addDays(-1), noon));
        store.recordSession("FOCUS", 1500, QDateTime(today.addDays(-2), noon));
        store.recordSession("FOCUS", 1500, QDateTime(today.addDays(-4), noon));
        QCOMPARE(store.streak(today), 2);
        store.recordSession("FOCUS", 1500, QDateTime(today, noon));
        QCOMPARE(store.streak(today), 3);
    }

    void presetEditsAreSaved()
    {
        QTemporaryDir dir;
        {
            Store store(dir.path() + "/config", dir.path() + "/data");
            Pomodoro pomo(&store);
            pomo.updatePreset(0, "minutes", 40);
            pomo.updatePreset(0, "name", "CODE");
            pomo.setAutoStartWork(true);
            QCOMPARE(pomo.remainingMs(), 40 * 60 * 1000);
        }
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        QCOMPARE(pomo.name(), QString("CODE"));
        QCOMPARE(pomo.duration(), 40 * 60);
        QVERIFY(pomo.autoStartWork());
    }

    void editingTheRunningSessionKeepsItsTime()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        pomo.toggle();
        pomo.updatePreset(0, "minutes", 10);
        pomo.reset();
        QCOMPARE(pomo.remainingMs(), 10 * 60 * 1000);
    }

    void removingPresetsKeepsTheCurrentOne()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        pomo.select(pomo.indexOf("short"));
        pomo.removePreset(0);
        QCOMPARE(pomo.name(), QString("PAUSE"));
        while (pomo.presets().size() > 1)
            pomo.removePreset(0);
        pomo.removePreset(0);
        QCOMPARE(pomo.presets().size(), 1);
    }

    void brokenConfigFallsBackToDefaults()
    {
        QTemporaryDir dir;
        QDir(dir.path()).mkpath("config");
        write(dir.path() + "/config/config.json", R"({"presets": [], "volume": 0.3})");
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        QCOMPARE(pomo.presets().size(), 5);
        QCOMPARE(pomo.volume(), 0.3);
    }

    void themeFallsBack()
    {
        QTemporaryDir dir;
        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QString("#FFD60A"));
        QCOMPARE(theme.accentForeground(), QString("black"));
    }

    void themeReadsAccent()
    {
        QTemporaryDir dir;
        QDir(dir.path()).mkpath("theme");
        write(dir.path() + "/theme/colors.toml", "accent = \"#112233\"\n");
        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QString("#112233"));
        QCOMPARE(theme.accentForeground(), QString("white"));
    }

    void translatorFollowsTheLanguageFile()
    {
        QTemporaryDir dir;
        write(dir.path() + "/language", "fr\n");
        Translator translator(dir.path() + "/language", QFINDTESTDATA("../src/i18n"));
        QCOMPARE(translator.language(), QString("fr"));
        QCOMPARE(translator.translate("Main", "Paused"), QString("En pause"));
        QCOMPARE(translator.translate("Main", "%n sessions", nullptr, 2), QString("%n sessions"));
    }

    void translatorOverrideWins()
    {
        QTemporaryDir dir;
        write(dir.path() + "/language", "fr\n");
        Translator translator(dir.path() + "/language", QFINDTESTDATA("../src/i18n"));
        translator.setOverride("en");
        QCOMPARE(translator.language(), QString("en"));
        QVERIFY(translator.translate("Main", "Paused").isNull());
        translator.setOverride("");
        QCOMPARE(translator.language(), QString("fr"));
    }

    void frenchCatalogIsComplete()
    {
        // Every string the QML and C++ show must have a French translation.
        QFile catalog(QFINDTESTDATA("../src/i18n/fr.json"));
        QVERIFY(catalog.open(QIODevice::ReadOnly));
        const QJsonObject fr = QJsonDocument::fromJson(catalog.readAll()).object();
        // moc can't read raw strings, so this one is spelled out.
        const QRegularExpression call("\\btr\\(\"([^\"]*)\"");
        QDir src(QFINDTESTDATA("../src"));
        for (const QString &name : src.entryList({"*.qml", "*.cpp"})) {
            QFile file(src.filePath(name));
            QVERIFY(file.open(QIODevice::ReadOnly));
            auto matches = call.globalMatch(QString::fromUtf8(file.readAll()).replace("qsTr(", "tr("));
            while (matches.hasNext()) {
                const QString key = matches.next().captured(1);
                QVERIFY2(fr.contains(key), qPrintable(name + ": " + key));
            }
        }
    }

private:
    static void write(const QString &path, const QByteArray &contents)
    {
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(contents);
    }
};

QTEST_MAIN(PomoTests)
#include "pomo_tests.moc"
