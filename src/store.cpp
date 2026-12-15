#include "store.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QMap>
#include <QSaveFile>
#include <QSet>
#include <QStandardPaths>

#include <algorithm>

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
        {"images", QJsonObject{{"enabled", false}, {"folder", ""}, {"interval", 60}, {"shuffle", true},
                               {"crop", true}, {"clockOver", false}, {"reveal", false}}},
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
    QJsonObject images = defaultConfig().value("images").toObject();
    const QJsonObject savedImages = saved.value("images").toObject();
    for (auto it = savedImages.begin(); it != savedImages.end(); ++it)
        images.insert(it.key(), it.value());
    config["images"] = images;
    if (config.value("routines").toArray().isEmpty())
        config["routines"] = defaultConfig().value("routines");
    return config;
}

bool Store::saveConfig(const QJsonObject &config) const {
    return writeAtomically(configPath(), QJsonDocument(config).toJson(QJsonDocument::Indented));
}

void Store::recordSession(const QString &name, const QString &color, int seconds, const QDateTime &end,
                          bool partial) {
    QJsonObject entry{{"end", end.toString(Qt::ISODate)}, {"name", name}, {"color", color},
                      {"seconds", seconds}};
    if (partial)
        entry["partial"] = true;
    m_history.append(entry);
    writeAtomically(historyPath(), QJsonDocument(m_history).toJson(QJsonDocument::Compact));
}

int Store::sessionsOn(const QDate &day) const {
    int count = 0;
    for (const auto &entry : m_history) {
        const QJsonObject o = entry.toObject();
        if (!o.value("partial").toBool()
            && QDateTime::fromString(o.value("end").toString(), Qt::ISODate).date() == day)
            ++count;
    }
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

QVariantMap Store::stats(int period, const QDate &today) const {
    struct Day {
        int seconds = 0;
        int finished = 0;
        QVariantList sessions;
    };
    struct Routine {
        int seconds = 0;
        int sessions = 0;
        QString color;
    };
    QMap<QDate, Day> all;
    QMap<QString, Routine> routines;
    const QDate from = period > 0 ? today.addDays(1 - period) : QDate();
    int sessions = 0, seconds = 0;

    for (qsizetype i = 0; i < m_history.size(); ++i) {
        const QJsonObject o = m_history.at(i).toObject();
        const QDateTime end = QDateTime::fromString(o.value("end").toString(), Qt::ISODate);
        if (!end.isValid())
            continue;
        const int length = o.value("seconds").toInt();
        const QString name = o.value("name").toString(), color = o.value("color").toString();
        const bool partial = o.value("partial").toBool();
        Day &day = all[end.date()];
        day.finished += !partial;
        day.seconds += length;
        day.sessions.prepend(QVariantMap{{"id", int(i)}, {"start", end.addSecs(-length).toString("HH:mm")},
                                         {"end", end.toString("HH:mm")}, {"name", name},
                                         {"color", color}, {"seconds", length},
                                         {"partial", partial}});
        if (from.isValid() && end.date() < from)
            continue;
        sessions += !partial;
        seconds += length;
        Routine &routine = routines[name];
        routine.seconds += length;
        routine.sessions += !partial;
        routine.color = color;
    }

    QVariantList days;
    QString bestDate;
    int bestSeconds = 0, longest = 0, run = 0;
    QDate previous;
    for (auto it = all.cbegin(); it != all.cend(); ++it) {
        run = previous.isValid() && previous.addDays(1) == it.key() ? run + 1 : 1;
        longest = qMax(longest, run);
        previous = it.key();
        if (from.isValid() && it.key() < from)
            continue;
        if (it->seconds > bestSeconds) {
            bestSeconds = it->seconds;
            bestDate = it.key().toString(Qt::ISODate);
        }
        days.prepend(QVariantMap{{"date", it.key().toString(Qt::ISODate)}, {"seconds", it->seconds},
                                 {"finished", it->finished}, {"sessions", it->sessions}});
    }

    QList<QVariantMap> split;
    for (auto it = routines.cbegin(); it != routines.cend(); ++it)
        split << QVariantMap{{"name", it.key()}, {"color", it->color}, {"seconds", it->seconds},
                             {"sessions", it->sessions}};
    std::sort(split.begin(), split.end(), [](const QVariantMap &a, const QVariantMap &b) {
        return a.value("seconds").toInt() > b.value("seconds").toInt();
    });
    QVariantList byRoutine;
    for (const QVariantMap &routine : std::as_const(split))
        byRoutine << routine;

    // Whole weeks from Monday, ending with the current one.
    QVariantList heat;
    int heatMax = 0;
    for (QDate day = today.addDays(1 - today.dayOfWeek() - 7 * (heatWeeks - 1)); day <= today;
         day = day.addDays(1)) {
        const int total = all.value(day).seconds;
        heatMax = qMax(heatMax, total);
        heat << QVariantMap{{"date", day.toString(Qt::ISODate)}, {"seconds", total}};
    }

    return QVariantMap{{"sessions", sessions}, {"seconds", seconds}, {"activeDays", int(days.size())},
                       {"average", days.isEmpty() ? 0 : seconds / int(days.size())},
                       {"bestDate", bestDate}, {"bestSeconds", bestSeconds},
                       {"streak", streak(today)}, {"longestStreak", longest},
                       {"routines", byRoutine}, {"days", days}, {"heat", heat}, {"heatMax", heatMax}};
}

bool Store::removeSession(int id) {
    if (id < 0 || id >= m_history.size())
        return false;
    QJsonArray history = m_history;
    history.removeAt(id);
    if (!writeAtomically(historyPath(), QJsonDocument(history).toJson(QJsonDocument::Compact)))
        return false;
    m_history = history;
    return true;
}

bool Store::exportCsv(const QString &path) const {
    auto quoted = [](QString text) { return '"' + text.replace('"', "\"\"") + '"'; };
    QString csv = "date,start,end,minutes,routine\n";
    for (const auto &entry : m_history) {
        const QJsonObject o = entry.toObject();
        const QDateTime end = QDateTime::fromString(o.value("end").toString(), Qt::ISODate);
        const int length = o.value("seconds").toInt();
        csv += QStringList{end.date().toString(Qt::ISODate), end.addSecs(-length).toString("HH:mm"),
                           end.toString("HH:mm"), QString::number(qRound(length / 60.0)),
                           quoted(o.value("name").toString())}.join(',') + '\n';
    }
    return writeAtomically(path, csv.toUtf8());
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
