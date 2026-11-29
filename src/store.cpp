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
    // "accent" means the Omarchy theme's accent, resolved in QML.
    auto preset = [](const char *id, const char *name, int minutes, const char *kind, const char *color,
                     const char *pause = nullptr) {
        QJsonObject p{{"id", id}, {"name", name}, {"minutes", minutes}, {"kind", kind}, {"color", color}};
        if (pause)
            p["pause"] = pause;
        return p;
    };
    return QJsonObject{
        {"autoStartBreaks", true},
        {"autoStartWork", false},
        {"longBreakEvery", 4},
        {"longBreak", "long"},
        {"volume", 0.8},
        {"language", ""},
        {"presets", QJsonArray{
            preset("focus", "FOCUS", 25, "work", "accent", "short"),
            preset("deep", "DEEP WORK", 50, "work", "#f7768e", "breathe"),
            preset("short", "PAUSE", 5, "break", "#9ece6a"),
            preset("long", "GRANDE PAUSE", 15, "break", "#7dcfff"),
            preset("breathe", "RESPIRE", 10, "break", "#bb9af7"),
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
    if (config.value("presets").toArray().isEmpty())
        config["presets"] = defaultConfig().value("presets");
    return config;
}

bool Store::saveConfig(const QJsonObject &config) const {
    return writeAtomically(configPath(), QJsonDocument(config).toJson(QJsonDocument::Indented));
}

void Store::recordSession(const QString &name, int seconds, const QDateTime &end) {
    m_history.append(QJsonObject{{"end", end.toString(Qt::ISODate)}, {"name", name}, {"seconds", seconds}});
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
