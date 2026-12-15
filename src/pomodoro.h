#pragma once

#include <QElapsedTimer>
#include <QJsonObject>
#include <QObject>
#include <QTimer>
#include <QVariantList>

#include "store.h"

// The timer walks one routine's cycle: work, a short break, work, and so on
// for `sessions` work blocks, then a long break. The clock then stops on block 1
// of a fresh cycle: auto-start chains phases within a cycle, never cycles.
// Exposed to QML as `pomo`; sound and notifications hang off sessionFinished
// in main.cpp, so this class stays testable offscreen.
class Pomodoro : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList routines READ routines NOTIFY routinesChanged)
    Q_PROPERTY(int routineIndex READ routineIndex NOTIFY phaseChanged)
    Q_PROPERTY(QString routineName READ routineName NOTIFY phaseChanged)
    Q_PROPERTY(QString color READ color NOTIFY phaseChanged)
    Q_PROPERTY(QString phase READ phase NOTIFY phaseChanged)
    Q_PROPERTY(int session READ session NOTIFY phaseChanged)
    Q_PROPERTY(int sessions READ sessions NOTIFY phaseChanged)
    Q_PROPERTY(int duration READ duration NOTIFY phaseChanged)
    Q_PROPERTY(int remainingMs READ remainingMs NOTIFY remainingChanged)
    Q_PROPERTY(bool running READ running NOTIFY runningChanged)
    Q_PROPERTY(bool started READ started NOTIFY runningChanged)
    Q_PROPERTY(int todaySessions READ todaySessions NOTIFY historyChanged)
    Q_PROPERTY(int todayFocusSeconds READ todayFocusSeconds NOTIFY historyChanged)
    Q_PROPERTY(int streak READ streak NOTIFY historyChanged)
    Q_PROPERTY(bool autoStartBreaks READ autoStartBreaks WRITE setAutoStartBreaks NOTIFY settingsChanged)
    Q_PROPERTY(bool autoStartWork READ autoStartWork WRITE setAutoStartWork NOTIFY settingsChanged)
    Q_PROPERTY(double volume READ volume WRITE setVolume NOTIFY settingsChanged)
    Q_PROPERTY(QString language READ language WRITE setLanguage NOTIFY settingsChanged)
    Q_PROPERTY(QVariantMap images READ images NOTIFY settingsChanged)
    Q_PROPERTY(QString saveError READ saveError NOTIFY saveErrorChanged)

public:
    explicit Pomodoro(Store *store, QObject *parent = nullptr);

    QVariantList routines() const { return m_routines; }
    int routineIndex() const { return m_index; }
    QString routineName() const { return field("name").toString(); }
    QString color() const { return field("color").toString(); }
    // "work", "short", or "long".
    QString phase() const { return m_phase; }
    // Which work block of the cycle this is, from 1; a break belongs to the
    // block before it.
    int session() const { return m_session; }
    int sessions() const { return qMax(1, field("sessions").toInt()); }
    int duration() const { return m_duration; }
    int remainingMs() const;
    bool running() const { return m_ticker.isActive(); }
    bool started() const { return running() || m_spentMs > 0; }
    int todaySessions() const;
    int todayFocusSeconds() const;
    int streak() const;

    bool autoStartBreaks() const { return m_config.value("autoStartBreaks").toBool(); }
    bool autoStartWork() const { return m_config.value("autoStartWork").toBool(); }
    double volume() const { return m_config.value("volume").toDouble(); }
    QString language() const { return m_config.value("language").toString(); }
    QVariantMap images() const { return m_config.value("images").toObject().toVariantMap(); }
    QString saveError() const { return m_saveError; }
    void setAutoStartBreaks(bool on) { setSetting("autoStartBreaks", on); }
    void setAutoStartWork(bool on) { setSetting("autoStartWork", on); }
    void setVolume(double volume) { setSetting("volume", qBound(0.0, volume, 1.0)); }
    void setLanguage(const QString &code) { setSetting("language", code); }

    Q_INVOKABLE void setImageOption(const QString &key, const QVariant &value);
    Q_INVOKABLE void toggle();
    Q_INVOKABLE void reset();
    Q_INVOKABLE void skip();
    // Saves the time worked so far in a phase that is about to be abandoned.
    // Called before a skip, a routine switch and quitting; reset() is the one
    // way to throw a session away.
    void keepWork();
    // Switches routine and starts its cycle from the first work block.
    Q_INVOKABLE void selectRoutine(int index);
    // Ends the current phase as if its time ran out. The ticker calls it;
    // tests call it directly instead of waiting 25 minutes.
    Q_INVOKABLE void complete();

    Q_INVOKABLE void updateRoutine(int index, const QString &key, const QVariant &value);
    Q_INVOKABLE void addRoutine();
    Q_INVOKABLE void removeRoutine(int index);
    Q_INVOKABLE int indexOf(const QString &id) const;
    Q_INVOKABLE QVariantList history(int days) const { return m_store->days(days); }
    Q_INVOKABLE QVariantMap stats(int period) const { return m_store->stats(period); }
    Q_INVOKABLE void removeSession(int id);
    // Writes the whole history to the documents folder and returns the file's
    // path, or an empty string when it can't be written.
    Q_INVOKABLE QString exportHistory() const;

signals:
    void routinesChanged();
    void phaseChanged();
    void remainingChanged();
    void runningChanged();
    void historyChanged();
    void settingsChanged();
    void saveErrorChanged();
    // Part of a session was saved by keepWork().
    void workKept(int seconds);
    // The long break ran out, after sessionFinished. The totals cover the whole
    // cycle, sessions cut short included in the time only.
    void cycleFinished(int sessions, int seconds);
    void sessionFinished(const QString &phase, const QString &routineName, const QString &nextPhase,
                         const QString &nextColor, bool nextStarted);

private:
    friend class PomoTests;

    QVariant field(const QString &key) const;
    int minutesFor(const QString &phase) const;
    void enter(const QString &phase, int session);
    void advance();
    void startCycle();
    void start();
    void pause();
    void tick();
    void setSetting(const QString &key, const QJsonValue &value);
    void save();

    Store *m_store;
    QJsonObject m_config;
    QVariantList m_routines;
    int m_index = 0;
    QString m_phase = "work";
    int m_session = 1;
    int m_duration = 0;
    qint64 m_spentMs = 0;
    // Shorter stretches are misclicks, not work.
    static constexpr int minKeptSeconds = 60;
    int m_cycleSessions = 0;
    int m_cycleSeconds = 0;
    QElapsedTimer m_clock;
    QTimer m_ticker;
    QString m_saveError;
};
