#pragma once

#include <QObject>
#include <QSoundEffect>

// What happens outside the window when a session ends: a chime, and a desktop
// notification for when the window is hidden behind other work. A WAV file
// named work-end.wav or break-end.wav in ~/.local/share/pomo/sounds replaces
// the built-in one.
class Chime : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString problem READ problem NOTIFY problemChanged)

public:
    explicit Chime(const QString &soundsDirectory, QObject *parent = nullptr);

    QString problem() const { return m_problem; }

    void sessionFinished(const QString &phase, const QString &routineName, const QString &nextPhase, double volume);
    Q_INVOKABLE void preview(const QString &kind, double volume);

signals:
    void problemChanged();

private:
    void prepare(QSoundEffect &effect, const QString &file);
    void play(QSoundEffect &effect, double volume);

    QString m_soundsDirectory;
    QSoundEffect m_workEnd;
    QSoundEffect m_breakEnd;
    QString m_problem;
};
