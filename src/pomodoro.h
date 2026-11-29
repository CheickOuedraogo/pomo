#pragma once

#include <QElapsedTimer>
#include <QJsonObject>
#include <QObject>
#include <QTimer>
#include <QVariantList>

#include "store.h"

// The timer and its cycle: work, a short break, and every few work sessions a
// long one. Each work preset names the break that follows it. Exposed to QML
// as `pomo`; sound and notifications hang off sessionFinished in main.cpp, so
// this class stays testable offscreen.
class Pomodoro : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList presets READ presets NOTIFY presetsChanged)
    Q_PROPERTY(int currentIndex READ currentIndex NOTIFY currentChanged)
    Q_PROPERTY(QString name READ name NOTIFY currentChanged)
    Q_PROPERTY(QString kind READ kind NOTIFY currentChanged)
    Q_PROPERTY(QString color READ color NOTIFY currentChanged)
    Q_PROPERTY(int duration READ duration NOTIFY currentChanged)
    Q_PROPERTY(int remainingMs READ remainingMs NOTIFY remainingChanged)
    Q_PROPERTY(bool running READ running NOTIFY runningChanged)
    Q_PROPERTY(bool started READ started NOTIFY runningChanged)
    Q_PROPERTY(int cycleDone READ cycleDone NOTIFY statsChanged)
    Q_PROPERTY(int todaySessions READ todaySessions NOTIFY statsChanged)
    Q_PROPERTY(int todayFocusSeconds READ todayFocusSeconds NOTIFY statsChanged)
    Q_PROPERTY(int streak READ streak NOTIFY statsChanged)
    Q_PROPERTY(bool autoStartBreaks READ autoStartBreaks WRITE setAutoStartBreaks NOTIFY settingsChanged)
    Q_PROPERTY(bool autoStartWork READ autoStartWork WRITE setAutoStartWork NOTIFY settingsChanged)
    Q_PROPERTY(int longBreakEvery READ longBreakEvery WRITE setLongBreakEvery NOTIFY settingsChanged)
    Q_PROPERTY(QString longBreak READ longBreak WRITE setLongBreak NOTIFY settingsChanged)
    Q_PROPERTY(double volume READ volume WRITE setVolume NOTIFY settingsChanged)
    Q_PROPERTY(QString language READ language WRITE setLanguage NOTIFY settingsChanged)
    Q_PROPERTY(QString saveError READ saveError NOTIFY saveErrorChanged)

public:
    explicit Pomodoro(Store *store, QObject *parent = nullptr);

    QVariantList presets() const { return m_presets; }
    int currentIndex() const { return m_index; }
    QString name() const { return field("name").toString(); }
    QString kind() const { return field("kind").toString(); }
    QString color() const { return field("color").toString(); }
    int duration() const { return qMax(1, field("minutes").toInt()) * 60; }
    int remainingMs() const;
    bool running() const { return m_ticker.isActive(); }
    bool started() const { return running() || m_spentMs > 0; }
    int cycleDone() const { return m_cycleDone; }
    int todaySessions() const;
    int todayFocusSeconds() const;
    int streak() const;

    bool autoStartBreaks() const { return m_config.value("autoStartBreaks").toBool(); }
    bool autoStartWork() const { return m_config.value("autoStartWork").toBool(); }
    int longBreakEvery() const { return m_config.value("longBreakEvery").toInt(); }
    QString longBreak() const { return m_config.value("longBreak").toString(); }
    double volume() const { return m_config.value("volume").toDouble(); }
    QString language() const { return m_config.value("language").toString(); }
    QString saveError() const { return m_saveError; }
    void setAutoStartBreaks(bool on) { setSetting("autoStartBreaks", on); }
    void setAutoStartWork(bool on) { setSetting("autoStartWork", on); }
    void setLongBreakEvery(int count) { setSetting("longBreakEvery", qBound(0, count, 12)); }
    void setLongBreak(const QString &id) { setSetting("longBreak", id); }
    void setVolume(double volume) { setSetting("volume", qBound(0.0, volume, 1.0)); }
    void setLanguage(const QString &code) { setSetting("language", code); }

    Q_INVOKABLE void toggle();
    Q_INVOKABLE void reset();
    Q_INVOKABLE void skip();
    Q_INVOKABLE void select(int index);
    // Ends the current session as if its time ran out. The ticker calls it;
    // tests call it directly instead of waiting 25 minutes.
    Q_INVOKABLE void complete();

    Q_INVOKABLE void updatePreset(int index, const QString &key, const QVariant &value);
    Q_INVOKABLE void addPreset(const QString &kind);
    Q_INVOKABLE void removePreset(int index);
    Q_INVOKABLE int indexOf(const QString &id) const;

signals:
    void presetsChanged();
    void currentChanged();
    void remainingChanged();
    void runningChanged();
    void statsChanged();
    void settingsChanged();
    void saveErrorChanged();
    void sessionFinished(const QString &name, const QString &kind, const QString &nextName,
                         const QString &nextKind, const QString &nextColor, bool nextStarted);

private:
    QVariant field(const QString &key, int index = -1) const;
    int nextIndex(bool completedWork) const;
    void load(int index);
    void start();
    void pause();
    void tick();
    void setSetting(const QString &key, const QJsonValue &value);
    void save();

    Store *m_store;
    QJsonObject m_config;
    QVariantList m_presets;
    int m_index = 0;
    QString m_lastWork;
    int m_cycleDone = 0;
    qint64 m_spentMs = 0;
    QElapsedTimer m_clock;
    QTimer m_ticker;
    QString m_saveError;
};
