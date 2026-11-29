#include "pomodoro.h"

#include <QDate>
#include <QJsonArray>
#include <QUuid>

Pomodoro::Pomodoro(Store *store, QObject *parent) : QObject(parent), m_store(store) {
    m_config = m_store->loadConfig();
    m_presets = m_config.value("presets").toArray().toVariantList();

    // The countdown reads a monotonic clock on every tick instead of counting
    // ticks, so a busy or throttled event loop never makes it drift.
    m_ticker.setInterval(100);
    connect(&m_ticker, &QTimer::timeout, this, &Pomodoro::tick);

    const int work = [this] {
        for (int i = 0; i < m_presets.size(); ++i)
            if (field("kind", i) == "work")
                return i;
        return 0;
    }();
    load(work);
}

QVariant Pomodoro::field(const QString &key, int index) const {
    if (index < 0)
        index = m_index;
    if (index >= m_presets.size())
        return {};
    return m_presets.at(index).toMap().value(key);
}

int Pomodoro::indexOf(const QString &id) const {
    for (int i = 0; i < m_presets.size(); ++i)
        if (field("id", i).toString() == id)
            return i;
    return -1;
}

int Pomodoro::remainingMs() const {
    const qint64 spent = m_spentMs + (running() ? m_clock.elapsed() : 0);
    return int(qMax<qint64>(0, qint64(duration()) * 1000 - spent));
}

int Pomodoro::todaySessions() const { return m_store->sessionsOn(QDate::currentDate()); }
int Pomodoro::todayFocusSeconds() const { return m_store->focusSecondsOn(QDate::currentDate()); }
int Pomodoro::streak() const { return m_store->streak(); }

int Pomodoro::nextIndex(bool completedWork) const {
    auto firstOfKind = [this](const QString &kind) {
        for (int i = 0; i < m_presets.size(); ++i)
            if (field("kind", i) == kind)
                return i;
        return -1;
    };

    int next = -1;
    if (kind() == "work") {
        const int every = longBreakEvery();
        if (completedWork && every > 0 && (m_cycleDone + 1) % every == 0)
            next = indexOf(longBreak());
        if (next < 0)
            next = indexOf(field("pause").toString());
        if (next < 0)
            next = firstOfKind("break");
    } else {
        next = indexOf(m_lastWork);
        if (next < 0)
            next = firstOfKind("work");
    }
    return next < 0 ? m_index : next;
}

void Pomodoro::load(int index) {
    const bool wasRunning = running();
    m_ticker.stop();
    m_index = qBound(0, index, int(m_presets.size()) - 1);
    m_spentMs = 0;
    if (kind() == "work")
        m_lastWork = field("id").toString();
    emit currentChanged();
    emit remainingChanged();
    if (wasRunning)
        emit runningChanged();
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
    const bool changed = started();
    m_ticker.stop();
    m_spentMs = 0;
    if (changed) {
        emit runningChanged();
        emit remainingChanged();
    }
}

void Pomodoro::select(int index) {
    if (index < 0 || index >= m_presets.size())
        return;
    load(index);
}

void Pomodoro::tick() {
    emit remainingChanged();
    if (remainingMs() <= 0)
        complete();
}

void Pomodoro::skip() {
    // A skipped long break still closes the cycle, or the dots stay full.
    if (field("id").toString() == longBreak())
        m_cycleDone = 0;
    load(nextIndex(false));
    emit statsChanged();
}

void Pomodoro::complete() {
    const QString finishedName = name(), finishedKind = kind();
    const int next = nextIndex(true);

    if (finishedKind == "work") {
        m_store->recordSession(finishedName, duration());
        ++m_cycleDone;
    } else if (field("id").toString() == longBreak()) {
        m_cycleDone = 0;
    }
    emit statsChanged();

    load(next);
    const bool autoStart = kind() == "work" ? autoStartWork() : autoStartBreaks();
    if (autoStart)
        start();
    emit sessionFinished(finishedName, finishedKind, name(), kind(), color(), autoStart);
}

void Pomodoro::updatePreset(int index, const QString &key, const QVariant &value) {
    if (index < 0 || index >= m_presets.size())
        return;
    QVariantMap preset = m_presets.at(index).toMap();
    if (preset.value(key) == value)
        return;
    preset[key] = key == "minutes" ? QVariant(qBound(1, value.toInt(), 600)) : value;
    m_presets[index] = preset;
    save();
    emit presetsChanged();
    if (index == m_index) {
        // A new length only applies to a session that hasn't begun, so editing
        // the running preset never yanks time out from under you.
        if (key == "minutes" && !started())
            emit remainingChanged();
        emit currentChanged();
    }
}

void Pomodoro::addPreset(const QString &kind) {
    const bool work = kind == "work";
    QVariantMap preset{{"id", QUuid::createUuid().toString(QUuid::Id128).left(8)},
                       {"name", work ? tr("WORK") : tr("BREAK")},
                       {"minutes", work ? 25 : 5},
                       {"kind", work ? "work" : "break"},
                       {"color", work ? "accent" : "#9ece6a"}};
    m_presets.append(preset);
    save();
    emit presetsChanged();
}

void Pomodoro::removePreset(int index) {
    if (index < 0 || index >= m_presets.size() || m_presets.size() <= 1)
        return;
    m_presets.removeAt(index);
    save();
    emit presetsChanged();
    if (index == m_index)
        load(qMin(index, int(m_presets.size()) - 1));
    else if (index < m_index) {
        --m_index;
        emit currentChanged();
    }
}

void Pomodoro::setSetting(const QString &key, const QJsonValue &value) {
    if (m_config.value(key) == value)
        return;
    m_config[key] = value;
    save();
    emit settingsChanged();
}

void Pomodoro::save() {
    m_config["presets"] = QJsonArray::fromVariantList(m_presets);
    const QString error = m_store->saveConfig(m_config)
        ? QString() : tr("Can't save settings to %1").arg(m_store->configPath());
    if (error != m_saveError) {
        m_saveError = error;
        emit saveErrorChanged();
    }
}
