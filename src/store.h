#pragma once

#include <QDate>
#include <QDateTime>
#include <QJsonArray>
#include <QJsonObject>
#include <QString>
#include <QVariantMap>
#include <QVariantList>

// Everything pomo keeps lives in two local files: the settings and routines in
// ~/.config/pomo/config.json, and one entry per work session in
// ~/.local/share/pomo/history.json. Tests pass temp directories instead.
class Store {
public:
    explicit Store(const QString &configDirectory = {}, const QString &dataDirectory = {});

    QString configPath() const { return m_configDirectory + "/config.json"; }
    QString historyPath() const { return m_dataDirectory + "/history.json"; }
    QString soundsDirectory() const { return m_dataDirectory + "/sounds"; }

    // The saved settings, with every missing key filled from the defaults, so
    // an old or hand-edited file never leaves the app without a routine.
    QJsonObject loadConfig() const;
    bool saveConfig(const QJsonObject &config) const;
    static QJsonObject defaultConfig();

    // A partial session was cut short: its time counts everywhere, but it isn't
    // counted as a finished session.
    void recordSession(const QString &name, const QString &color, int seconds,
                       const QDateTime &end = QDateTime::currentDateTime(), bool partial = false);
    // The last `count` days, newest first, each with its total and sessions,
    // including days with none so a chart can show the gaps.
    QVariantList days(int count, const QDate &today = QDate::currentDate()) const;
    // Finished sessions only; focusSecondsOn() includes the partial ones.
    int sessionsOn(const QDate &day) const;
    int focusSecondsOn(const QDate &day) const;
    // Days in a row with some work, ending today, or yesterday when
    // today has none yet, so the streak doesn't read 0 every morning.
    int streak(const QDate &today = QDate::currentDate()) const;
    // Totals, records, the split by routine and the sessions of the last
    // `period` days (0 for everything), plus `heatWeeks` weeks of daily totals.
    QVariantMap stats(int period, const QDate &today = QDate::currentDate()) const;
    static constexpr int heatWeeks = 20;
    // `id` is the one stats() gave the session.
    bool removeSession(int id);
    bool exportCsv(const QString &path) const;

private:
    static bool writeAtomically(const QString &path, const QByteArray &data);

    QString m_configDirectory;
    QString m_dataDirectory;
    QJsonArray m_history;
};
