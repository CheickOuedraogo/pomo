#include "pomodoro.h"

#include <QDate>
#include <QJsonArray>
#include <QStandardPaths>
#include <QUuid>

Pomodoro::Pomodoro(Store *store, QObject *parent) : QObject(parent), m_store(store) {
    m_config = m_store->loadConfig();
    m_routines = m_config.value("routines").toArray().toVariantList();
    m_index = qMax(0, indexOf(m_config.value("routine").toString()));

    // The countdown reads a monotonic clock on every tick instead of counting
    // ticks, so a busy or throttled event loop never makes it drift.
    m_ticker.setInterval(100);
    connect(&m_ticker, &QTimer::timeout, this, &Pomodoro::tick);

    enter("work", 1);
}

QVariant Pomodoro::field(const QString &key) const {
    return m_index < m_routines.size() ? m_routines.at(m_index).toMap().value(key) : QVariant();
}

int Pomodoro::minutesFor(const QString &phase) const {
    const char *key = phase == "work" ? "work" : phase == "short" ? "shortBreak" : "longBreak";
    return qMax(1, field(key).toInt());
}

int Pomodoro::indexOf(const QString &id) const {
    for (int i = 0; i < m_routines.size(); ++i)
        if (m_routines.at(i).toMap().value("id").toString() == id)
            return i;
    return -1;
}

int Pomodoro::remainingMs() const {
    const qint64 spent = m_spentMs + (running() ? m_clock.elapsed() : 0);
    return int(qMax<qint64>(0, qint64(m_duration) * 1000 - spent));
}

int Pomodoro::todaySessions() const { return m_store->sessionsOn(QDate::currentDate()); }
int Pomodoro::todayFocusSeconds() const { return m_store->focusSecondsOn(QDate::currentDate()); }
int Pomodoro::streak() const { return m_store->streak(); }

void Pomodoro::enter(const QString &phase, int session) {
    const bool wasRunning = running();
    m_ticker.stop();
    m_phase = phase;
    m_session = qBound(1, session, sessions());
    // The length is fixed when the phase begins, so editing the routine never
    // yanks time out from under a running session.
    m_duration = minutesFor(phase) * 60;
    m_spentMs = 0;
    emit phaseChanged();
    emit remainingChanged();
    if (wasRunning)
        emit runningChanged();
}

// The last work block of the cycle earns the long break; after the long
// break the cycle starts over at block 1.
void Pomodoro::advance() {
    if (m_phase == "work")
        enter(m_session >= sessions() ? "long" : "short", m_session);
    else if (m_phase == "short")
        enter("work", m_session + 1);
    else
        startCycle();
}

void Pomodoro::startCycle() {
    m_cycleSessions = 0;
    m_cycleSeconds = 0;
    enter("work", 1);
}

void Pomodoro::start() {
    if (running() || remainingMs() <= 0)
        return;
    m_clock.start();
    m_ticker.start();
    emit runningChanged();
}

void Pomodoro::pause() {
    if (!running())
        return;
    m_spentMs += m_clock.elapsed();
    m_ticker.stop();
    emit runningChanged();
    emit remainingChanged();
}

void Pomodoro::toggle() { running() ? pause() : start(); }

void Pomodoro::reset() {
    const bool wasStarted = started();
    enter(m_phase, m_session);
    if (wasStarted)
        emit runningChanged();
}

// Skipping while the clock runs keeps it running, so jumping to the break
// starts the break instead of leaving it waiting. Skipping the long break ends
// the cycle, which always stops the clock.
void Pomodoro::skip() {
    const bool wasRunning = running();
    const bool cycleEnds = m_phase == "long";
    keepWork();
    advance();
    if (wasRunning && !cycleEnds)
        start();
}

void Pomodoro::keepWork() {
    if (m_phase != "work")
        return;
    const int seconds = m_duration - (remainingMs() + 999) / 1000;
    if (seconds < minKeptSeconds)
        return;
    m_store->recordSession(routineName(), color(), seconds, QDateTime::currentDateTime(), true);
    m_cycleSeconds += seconds;
    // Counted from zero again, so the same minutes are never saved twice.
    m_spentMs = 0;
    if (running())
        m_clock.restart();
    emit historyChanged();
    emit workKept(seconds);
}

void Pomodoro::selectRoutine(int index) {
    if (index < 0 || index >= m_routines.size())
        return;
    keepWork();
    m_index = index;
    setSetting("routine", field("id").toJsonValue());
    startCycle();
}

void Pomodoro::tick() {
    emit remainingChanged();
    if (remainingMs() <= 0)
        complete();
}

void Pomodoro::complete() {
    const QString finished = m_phase;
    if (finished == "work") {
        m_store->recordSession(routineName(), color(), m_duration);
        ++m_cycleSessions;
        m_cycleSeconds += m_duration;
        emit historyChanged();
    }

    const bool cycleEnds = finished == "long";
    const int cycleSessions = m_cycleSessions, cycleSeconds = m_cycleSeconds;
    advance();
    const bool autoStart = !cycleEnds && (m_phase == "work" ? autoStartWork() : autoStartBreaks());
    if (autoStart)
        start();
    emit sessionFinished(finished, routineName(), m_phase, color(), autoStart);
    if (cycleEnds)
        emit cycleFinished(cycleSessions, cycleSeconds);
}

void Pomodoro::updateRoutine(int index, const QString &key, const QVariant &value) {
    if (index < 0 || index >= m_routines.size())
        return;
    QVariantMap routine = m_routines.at(index).toMap();
    QVariant clean = value;
    if (key == "sessions")
        clean = qBound(1, value.toInt(), 12);
    else if (key == "work" || key == "shortBreak" || key == "longBreak")
        clean = qBound(1, value.toInt(), 600);
    if (routine.value(key) == clean)
        return;
    routine[key] = clean;
    m_routines[index] = routine;
    save();
    emit routinesChanged();
    if (index != m_index)
        return;
    // A phase that hasn't begun takes the new length right away.
    if (!started())
        enter(m_phase, m_session);
    else
        emit phaseChanged();
}

void Pomodoro::addRoutine() {
    m_routines.append(QVariantMap{{"id", QUuid::createUuid().toString(QUuid::Id128).left(8)},
                                  {"name", tr("ROUTINE")}, {"color", "#7dcfff"}, {"work", 25},
                                  {"shortBreak", 5}, {"longBreak", 15}, {"sessions", 4}});
    save();
    emit routinesChanged();
}

void Pomodoro::removeRoutine(int index) {
    if (index < 0 || index >= m_routines.size() || m_routines.size() <= 1)
        return;
    // While the routine still has its name and colour.
    if (index == m_index) {
        keepWork();
        enter(m_phase, m_session);
    }
    m_routines.removeAt(index);
    save();
    emit routinesChanged();
    if (index == m_index)
        selectRoutine(qMin(index, int(m_routines.size()) - 1));
    else if (index < m_index) {
        --m_index;
        emit phaseChanged();
    }
}

void Pomodoro::setImageOption(const QString &key, const QVariant &value) {
    QJsonObject images = m_config.value("images").toObject();
    images[key] = QJsonValue::fromVariant(value);
    setSetting("images", images);
}

void Pomodoro::removeSession(int id) {
    if (m_store->removeSession(id))
        emit historyChanged();
}

QString Pomodoro::exportHistory() const {
    const QString path = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation)
        + "/pomo-history.csv";
    return m_store->exportCsv(path) ? path : QString();
}

void Pomodoro::setSetting(const QString &key, const QJsonValue &value) {
    if (m_config.value(key) == value)
        return;
    m_config[key] = value;
    save();
    emit settingsChanged();
}

void Pomodoro::save() {
    m_config["routines"] = QJsonArray::fromVariantList(m_routines);
    const QString error = m_store->saveConfig(m_config)
        ? QString() : tr("Can't save settings to %1").arg(m_store->configPath());
    if (error != m_saveError) {
        m_saveError = error;
        emit saveErrorChanged();
    }
}
