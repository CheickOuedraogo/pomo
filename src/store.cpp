#include "store.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QSaveFile>
#include <QSet>
#include <QStandardPaths>

Store::Store(const QString &configDirectory, const QString &dataDirectory)
    : m_configDirectory(configDirectory.isEmpty() ? QDir::homePath() + "/.config/pomo" : configDirectory),
      m_dataDirectory(dataDirectory.isEmpty() ? QDir::homePath() + "/.local/share/pomo" : dataDirectory) {
    QFile file(historyPath());
    if (file.open(QIODevice::ReadOnly))
        m_history = QJsonDocument::fromJson(file.readAll()).array();
}

QJsonObject Store::defaultConfig() {
    // A routine is one whole cycle: `sessions` work blocks with a short break
    // between each, then a long break. "accent" means the Omarchy theme's
    // accent, resolved in QML.
    auto routine = [](const char *id, const char *name, const char *color, int work, int shortBreak,
                      int longBreak, int sessions) {
        return QJsonObject{{"id", id}, {"name", name}, {"color", color}, {"work", work},
                           {"shortBreak", shortBreak}, {"longBreak", longBreak}, {"sessions", sessions}};
    };
    return QJsonObject{
        {"autoStartBreaks", true},
        {"autoStartWork", false},
        {"volume", 0.8},
        {"language", ""},
        {"routine", "focus"},
        {"routines", QJsonArray{
            routine("focus", "FOCUS", "accent", 25, 5, 15, 4),
            routine("deep", "DEEP WORK", "#f7768e", 50, 10, 20, 3),
            routine("sprint", "SPRINT", "#ff9e64", 15, 3, 10, 4),
        }},
    };
}

QJsonObject Store::loadConfig() const {
    QJsonObject config = defaultConfig();
    QFile file(configPath());
    if (!file.open(QIODevice::ReadOnly))
        return config;
    const QJsonObject saved = QJsonDocument::fromJson(file.readAll()).object();
    for (auto it = saved.begin(); it != saved.end(); ++it)
        config.insert(it.key(), it.value());
    // Keys from 0.1, when work and breaks were separate presets.
    for (const char *old : {"presets", "longBreak", "longBreakEvery"})
        config.remove(old);
    if (config.value("routines").toArray().isEmpty())
        config["routines"] = defaultConfig().value("routines");
    return config;
}

bool Store::saveConfig(const QJsonObject &config) const {
    return writeAtomically(configPath(), QJsonDocument(config).toJson(QJsonDocument::Indented));
}

void Store::recordSession(const QString &name, const QString &color, int seconds, const QDateTime &end) {
    m_history.append(QJsonObject{{"end", end.toString(Qt::ISODate)}, {"name", name}, {"color", color},
                                 {"seconds", seconds}});
    writeAtomically(historyPath(), QJsonDocument(m_history).toJson(QJsonDocument::Compact));
}

int Store::sessionsOn(const QDate &day) const {
    int count = 0;
    for (const auto &entry : m_history)
        if (QDateTime::fromString(entry.toObject().value("end").toString(), Qt::ISODate).date() == day)
            ++count;
    return count;
}

int Store::focusSecondsOn(const QDate &day) const {
    int seconds = 0;
    for (const auto &entry : m_history) {
        const QJsonObject o = entry.toObject();
        if (QDateTime::fromString(o.value("end").toString(), Qt::ISODate).date() == day)
            seconds += o.value("seconds").toInt();
    }
    return seconds;
}

QVariantList Store::days(int count, const QDate &today) const {
    QVariantList days;
    for (int i = 0; i < count; ++i) {
        const QDate day = today.addDays(-i);
        QVariantList sessions;
        int seconds = 0;
        // History is appended in order, so walking it backwards lists each
        // day's latest session first.
        for (qsizetype j = m_history.size() - 1; j >= 0; --j) {
            const QJsonObject o = m_history.at(j).toObject();
            const QDateTime end = QDateTime::fromString(o.value("end").toString(), Qt::ISODate);
            if (end.date() != day)
                continue;
            const int length = o.value("seconds").toInt();
            seconds += length;
            sessions.append(QVariantMap{{"start", end.addSecs(-length).toString("HH:mm")},
                                        {"end", end.toString("HH:mm")},
                                        {"name", o.value("name").toString()},
                                        {"color", o.value("color").toString()}, {"seconds", length}});
        }
        // Dates go to QML as text: a QDate becomes a JS Date at UTC midnight,
        // which shows as the day before west of Greenwich.
        days.append(QVariantMap{{"date", day.toString(Qt::ISODate)}, {"seconds", seconds},
                                {"sessions", sessions}});
    }
    return days;
}

int Store::streak(const QDate &today) const {
    QSet<QDate> days;
    for (const auto &entry : m_history)
        days.insert(QDateTime::fromString(entry.toObject().value("end").toString(), Qt::ISODate).date());
    QDate day = days.contains(today) ? today : today.addDays(-1);
    int count = 0;
    while (days.contains(day)) {
        ++count;
        day = day.addDays(-1);
    }
    return count;
}

// Written beside the target, then renamed over it, so a crash mid-write never
// leaves a half-written file.
bool Store::writeAtomically(const QString &path, const QByteArray &data) {
    QDir().mkpath(QFileInfo(path).absolutePath());
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly))
        return false;
    file.write(data);
    return file.commit();
}
