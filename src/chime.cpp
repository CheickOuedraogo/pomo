#include "chime.h"

#include <QFileInfo>
#include <QProcess>
#include <QStandardPaths>
#include <QUrl>

Chime::Chime(const QString &soundsDirectory, QObject *parent)
    : QObject(parent), m_soundsDirectory(soundsDirectory) {
    prepare(m_workEnd, "work-end.wav");
    prepare(m_breakEnd, "break-end.wav");
}

void Chime::prepare(QSoundEffect &effect, const QString &file) {
    const QString custom = m_soundsDirectory + "/" + file;
    effect.setSource(QFileInfo::exists(custom) ? QUrl::fromLocalFile(custom) : QUrl("qrc:/sounds/" + file));
    connect(&effect, &QSoundEffect::statusChanged, this, [this, &effect] {
        if (effect.status() == QSoundEffect::Error) {
            m_problem = tr("Can't play %1").arg(effect.source().fileName());
            emit problemChanged();
        }
    });
}

void Chime::play(QSoundEffect &effect, double volume) {
    effect.setVolume(float(volume));
    if (volume > 0)
        effect.play();
}

void Chime::preview(const QString &kind, double volume) {
    play(kind == "work" ? m_workEnd : m_breakEnd, volume);
}

void Chime::sessionFinished(const QString &phase, const QString &routineName, const QString &nextPhase,
                            double volume) {
    preview(phase == "work" ? "work" : "break", volume);

    if (QStandardPaths::findExecutable("notify-send").isEmpty())
        return;
    const QString title = phase == "work" ? tr("%1 done").arg(routineName)
                        : phase == "short" ? tr("Break is over") : tr("Cycle complete");
    const QString next = nextPhase == "work" ? routineName
                       : nextPhase == "short" ? tr("BREAK") : tr("LONG BREAK");
    QProcess::startDetached("notify-send", {"--app-name=Pomo", "--icon=pomo", "--expire-time=6000",
                                            title, phase == "long" ? tr("Long break is over") : tr("Next: %1").arg(next)});
}
