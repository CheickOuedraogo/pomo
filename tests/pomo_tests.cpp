#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QtTest>

#include "gallery.h"
#include "pomodoro.h"
#include "store.h"
#include "theme.h"
#include "translator.h"

class PomoTests : public QObject {
    Q_OBJECT

private slots:
    void startsOnTheFirstWorkSession()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        QCOMPARE(pomo.routineName(), QString("FOCUS"));
        QCOMPARE(pomo.phase(), QString("work"));
        QCOMPARE(pomo.session(), 1);
        QCOMPARE(pomo.sessions(), 4);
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

    void cycleRunsWorkBreaksThenLongBreak()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        pomo.updateRoutine(0, "sessions", 3);

        QStringList seen;
        for (int i = 0; i < 6; ++i) {
            seen << pomo.phase() + QString::number(pomo.session());
            pomo.complete();
        }
        seen << pomo.phase() + QString::number(pomo.session());
        QCOMPARE(seen, QStringList({"work1", "short1", "work2", "short2", "work3", "long3", "work1"}));
        QCOMPARE(pomo.todaySessions(), 3);
    }

    void phasesUseTheRoutineLengths()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        pomo.selectRoutine(pomo.indexOf("deep"));
        QCOMPARE(pomo.duration(), 50 * 60);
        pomo.complete();
        QCOMPARE(pomo.duration(), 10 * 60);
        pomo.skip();
        pomo.skip();
        pomo.skip();
        pomo.skip();
        QCOMPARE(pomo.phase(), QString("long"));
        QCOMPARE(pomo.duration(), 20 * 60);
    }

    void autoStartFollowsTheSettings()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        QSignalSpy finished(&pomo, &Pomodoro::sessionFinished);

        pomo.complete();
        QVERIFY(pomo.running());
        QCOMPARE(finished.last().at(2).toString(), QString("short"));
        QCOMPARE(finished.last().at(4).toBool(), true);

        pomo.complete();
        QVERIFY(!pomo.running());
        QCOMPARE(finished.last().at(4).toBool(), false);

        pomo.setAutoStartBreaks(false);
        pomo.complete();
        QVERIFY(!pomo.running());
    }

    void autoStartStopsAtTheEndOfTheCycle()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        pomo.setAutoStartWork(true);
        pomo.updateRoutine(0, "sessions", 2);
        QSignalSpy cycles(&pomo, &Pomodoro::cycleFinished);
        for (int cycle = 0; cycle < 2; ++cycle) {
            // work, break, work: each starts the next one.
            for (int i = 0; i < 3; ++i) {
                pomo.complete();
                QVERIFY(pomo.running());
            }
            QCOMPARE(pomo.phase(), QString("long"));
            QCOMPARE(cycles.size(), cycle);
            pomo.complete();
            QCOMPARE(pomo.phase(), QString("work"));
            QCOMPARE(pomo.session(), 1);
            QVERIFY(!pomo.started());
            // The totals start over with each cycle.
            QCOMPARE(cycles.last().at(0).toInt(), 2);
            QCOMPARE(cycles.last().at(1).toInt(), 50 * 60);
        }
    }

    void skippingTheLongBreakStopsTheClock()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        pomo.updateRoutine(0, "sessions", 1);
        pomo.complete();
        QCOMPARE(pomo.phase(), QString("long"));
        QVERIFY(pomo.running());
        pomo.skip();
        QCOMPARE(pomo.phase(), QString("work"));
        QVERIFY(!pomo.started());
    }

    // The clock is real, so these set the time spent instead of waiting.
    void skippingKeepsTheTimeWorked()
    {
        QTemporaryDir dir;
        {
            Store store(dir.path() + "/config", dir.path() + "/data");
            Pomodoro pomo(&store);
            QSignalSpy kept(&pomo, &Pomodoro::workKept);
            pomo.toggle();
            pomo.m_spentMs = 12 * 60 * 1000;
            pomo.skip();
            QCOMPARE(pomo.phase(), QString("short"));
            QVERIFY(pomo.running());
            QCOMPARE(pomo.duration(), 5 * 60);
            QCOMPARE(kept.size(), 1);

            // A break that is skipped isn't work.
            pomo.m_spentMs = 3 * 60 * 1000;
            pomo.skip();
            QCOMPARE(pomo.todayFocusSeconds(), 12 * 60);
            QCOMPARE(pomo.todaySessions(), 0);
            QCOMPARE(pomo.streak(), 1);
        }
        Store reopened(dir.path() + "/config", dir.path() + "/data");
        QCOMPARE(reopened.focusSecondsOn(QDate::currentDate()), 12 * 60);
        const QVariantMap stats = reopened.stats(7);
        QCOMPARE(stats.value("seconds").toInt(), 12 * 60);
        QCOMPARE(stats.value("sessions").toInt(), 0);
        const QVariantMap day = stats.value("days").toList().at(0).toMap();
        QCOMPARE(day.value("finished").toInt(), 0);
        QVERIFY(day.value("sessions").toList().at(0).toMap().value("partial").toBool());
    }

    void skippingWhilePausedKeepsTheTimeWorked()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        pomo.m_spentMs = 10 * 60 * 1000;
        pomo.skip();
        QVERIFY(!pomo.running());
        QCOMPARE(pomo.todayFocusSeconds(), 10 * 60);
    }

    void misclicksAndStopRecordNothing()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        pomo.skip();
        pomo.skip();
        pomo.m_spentMs = 59 * 1000;
        pomo.skip();
        pomo.skip();
        pomo.m_spentMs = 10 * 60 * 1000;
        pomo.reset();
        QCOMPARE(pomo.todayFocusSeconds(), 0);
    }

    void leavingARoutineKeepsTheTimeUnderItsName()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        pomo.m_spentMs = 10 * 60 * 1000;
        pomo.selectRoutine(1);
        pomo.m_spentMs = 20 * 60 * 1000;
        pomo.removeRoutine(1);
        // Quitting calls keepWork() once more, on a fresh phase.
        pomo.keepWork();
        QCOMPARE(pomo.todayFocusSeconds(), 30 * 60);
        const QVariantList sessions = store.days(1).at(0).toMap().value("sessions").toList();
        QCOMPARE(sessions.size(), 2);
        QCOMPARE(sessions.at(0).toMap().value("name").toString(), QString("DEEP WORK"));
        QCOMPARE(sessions.at(1).toMap().value("name").toString(), QString("FOCUS"));
    }

    void skippingKeepsTheClockRunning()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        pomo.skip();
        QVERIFY(!pomo.running());
        pomo.toggle();
        pomo.skip();
        QCOMPARE(pomo.phase(), QString("work"));
        QVERIFY(pomo.running());
        QCOMPARE(pomo.todaySessions(), 0);
    }

    void switchingRoutineRestartsTheCycleAndIsRemembered()
    {
        QTemporaryDir dir;
        {
            Store store(dir.path() + "/config", dir.path() + "/data");
            Pomodoro pomo(&store);
            pomo.complete();
            pomo.selectRoutine(pomo.indexOf("sprint"));
            QCOMPARE(pomo.phase(), QString("work"));
            QCOMPARE(pomo.session(), 1);
            QVERIFY(!pomo.running());
        }
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        QCOMPARE(pomo.routineName(), QString("SPRINT"));
    }

    void historyListsDaysNewestFirst()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        const QDate today = QDate::currentDate();
        store.recordSession("FOCUS", "accent", 1500, QDateTime(today, QTime(10, 30)));
        store.recordSession("DEEP WORK", "#f7768e", 3000, QDateTime(today, QTime(14, 0)));
        store.recordSession("FOCUS", "accent", 1500, QDateTime(today.addDays(-2), QTime(9, 25)));

        const QVariantList days = store.days(3, today);
        QCOMPARE(days.size(), 3);
        const QVariantMap first = days.at(0).toMap();
        QCOMPARE(first.value("date").toString(), today.toString(Qt::ISODate));
        QCOMPARE(first.value("seconds").toInt(), 4500);
        const QVariantMap latest = first.value("sessions").toList().at(0).toMap();
        QCOMPARE(latest.value("name").toString(), QString("DEEP WORK"));
        QCOMPARE(latest.value("start").toString(), QString("13:10"));
        QCOMPARE(latest.value("end").toString(), QString("14:00"));
        QCOMPARE(days.at(1).toMap().value("sessions").toList().size(), 0);
        QCOMPARE(days.at(2).toMap().value("sessions").toList().size(), 1);
    }

    void finishedWorkIsSavedToDisk()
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
        store.recordSession("FOCUS", "accent", 1500, QDateTime(today.addDays(-1), noon));
        store.recordSession("FOCUS", "accent", 1500, QDateTime(today.addDays(-2), noon));
        store.recordSession("FOCUS", "accent", 1500, QDateTime(today.addDays(-4), noon));
        QCOMPARE(store.streak(today), 2);
        store.recordSession("FOCUS", "accent", 1500, QDateTime(today, noon));
        QCOMPARE(store.streak(today), 3);
    }

    void routineEditsAreSaved()
    {
        QTemporaryDir dir;
        {
            Store store(dir.path() + "/config", dir.path() + "/data");
            Pomodoro pomo(&store);
            pomo.updateRoutine(0, "work", 40);
            pomo.updateRoutine(0, "name", "CODE");
            pomo.setAutoStartWork(true);
            QCOMPARE(pomo.remainingMs(), 40 * 60 * 1000);
        }
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        QCOMPARE(pomo.routineName(), QString("CODE"));
        QCOMPARE(pomo.duration(), 40 * 60);
        QVERIFY(pomo.autoStartWork());
    }

    void editingTheRunningPhaseKeepsItsTime()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        pomo.toggle();
        pomo.updateRoutine(0, "work", 10);
        QCOMPARE(pomo.duration(), 25 * 60);
        pomo.reset();
        QCOMPARE(pomo.remainingMs(), 10 * 60 * 1000);
    }

    void shrinkingTheCycleKeepsTheSessionInRange()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        for (int i = 0; i < 4; ++i)
            pomo.complete();
        QCOMPARE(pomo.session(), 3);
        pomo.updateRoutine(0, "sessions", 2);
        QVERIFY(pomo.session() <= 2);
        pomo.skip();
        QCOMPARE(pomo.phase(), QString("long"));
    }

    void removingRoutinesKeepsOne()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        pomo.selectRoutine(2);
        pomo.removeRoutine(0);
        QCOMPARE(pomo.routineName(), QString("SPRINT"));
        while (pomo.routines().size() > 1)
            pomo.removeRoutine(0);
        pomo.removeRoutine(0);
        QCOMPARE(pomo.routines().size(), 1);
    }

    void oldConfigFallsBackToDefaultRoutines()
    {
        QTemporaryDir dir;
        QDir(dir.path()).mkpath("config");
        write(dir.path() + "/config/config.json", R"({"presets": [{"name": "X"}], "longBreakEvery": 2, "volume": 0.3})");
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        QCOMPARE(pomo.routines().size(), 3);
        QCOMPARE(pomo.volume(), 0.3);
        QVERIFY(!store.loadConfig().contains("presets"));
    }

    void statsCoverTotalsRecordsAndRoutines()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        const QDate today(2026, 3, 18);
        auto record = [&](int daysAgo, const char *name, int seconds) {
            store.recordSession(name, "accent", seconds, QDateTime(today.addDays(-daysAgo), QTime(12, 0)));
        };
        for (int daysAgo : {42, 41, 40})
            record(daysAgo, "DEEP", 3000);
        record(1, "FOCUS", 1500);
        record(0, "FOCUS", 1500);
        record(0, "DEEP", 3000);

        const QVariantMap month = store.stats(30, today);
        QCOMPARE(month.value("sessions").toInt(), 3);
        QCOMPARE(month.value("seconds").toInt(), 6000);
        QCOMPARE(month.value("activeDays").toInt(), 2);
        QCOMPARE(month.value("average").toInt(), 3000);
        QCOMPARE(month.value("bestSeconds").toInt(), 4500);
        QCOMPARE(month.value("streak").toInt(), 2);
        QCOMPARE(month.value("longestStreak").toInt(), 3);
        QCOMPARE(month.value("routines").toList().at(0).toMap().value("name").toString(), QString("DEEP"));
        // 19 whole weeks, then Monday to Wednesday.
        QCOMPARE(month.value("heat").toList().size(), 19 * 7 + 3);
        QCOMPARE(store.stats(0, today).value("sessions").toInt(), 6);
    }

    void removingAndExportingSessions()
    {
        QTemporaryDir dir;
        Store store(dir.path() + "/config", dir.path() + "/data");
        const QDate day(2026, 3, 18);
        store.recordSession("A", "accent", 1500, QDateTime(day, QTime(10, 0)));
        store.recordSession("B \"x\", y", "accent", 1500, QDateTime(day, QTime(11, 0)));
        QVERIFY(!store.removeSession(2));
        QVERIFY(store.removeSession(0));
        QCOMPARE(Store(dir.path() + "/config", dir.path() + "/data").sessionsOn(day), 1);

        QVERIFY(store.exportCsv(dir.path() + "/out.csv"));
        QFile file(dir.path() + "/out.csv");
        QVERIFY(file.open(QIODevice::ReadOnly));
        QCOMPARE(file.readAll(), QByteArray("date,start,end,minutes,routine\n"
                                            "2026-03-18,10:35,11:00,25,\"B \"\"x\"\", y\"\n"));
    }

    void imageOptionsKeepTheirDefaults()
    {
        QTemporaryDir dir;
        {
            Store store(dir.path() + "/config", dir.path() + "/data");
            Pomodoro pomo(&store);
            pomo.setImageOption("enabled", true);
        }
        write(dir.path() + "/config/config.json", R"({"images": {"enabled": true}})");
        Store store(dir.path() + "/config", dir.path() + "/data");
        Pomodoro pomo(&store);
        QVERIFY(pomo.images().value("enabled").toBool());
        QCOMPARE(pomo.images().value("interval").toInt(), 60);
    }

    void gallerySwitchesPicturesAndUsesBreakFolder()
    {
        QTemporaryDir dir;
        QDir(dir.path()).mkpath("pauses");
        QDir(dir.path()).mkpath("nature");
        write(dir.path() + "/a.png", "x");
        write(dir.path() + "/nature/b.jpg", "x");
        write(dir.path() + "/pauses/c.png", "x");
        write(dir.path() + "/notes.txt", "x");

        Gallery gallery;
        gallery.configure(true, dir.path(), false, 0);
        QCOMPARE(gallery.count(), 2);
        QCOMPARE(gallery.current().fileName(), QString("a.png"));
        gallery.next();
        QCOMPARE(gallery.current().fileName(), QString("b.jpg"));
        gallery.next();
        QCOMPARE(gallery.current().fileName(), QString("a.png"));
        gallery.previous();
        QCOMPARE(gallery.position(), 2);

        gallery.setOnBreak(true);
        QCOMPARE(gallery.current().fileName(), QString("c.png"));
        gallery.setOnBreak(false);
        QCOMPARE(gallery.current().fileName(), QString("b.jpg"));

        gallery.newSession();
        QCOMPARE(gallery.current().fileName(), QString("a.png"));
        gallery.togglePin();
        gallery.newSession();
        QCOMPARE(gallery.current().fileName(), QString("a.png"));

        write(dir.path() + "/0.png", "x");
        gallery.rescan();
        QCOMPARE(gallery.count(), 3);
        QCOMPARE(gallery.current().fileName(), QString("a.png"));
    }

    void emptyGalleryHasNoPicture()
    {
        QTemporaryDir dir;
        Gallery gallery;
        gallery.configure(true, dir.path(), true, 30);
        gallery.next();
        QCOMPARE(gallery.count(), 0);
        QCOMPARE(gallery.position(), 0);
        QVERIFY(gallery.current().isEmpty());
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
