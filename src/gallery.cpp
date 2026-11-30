#include "gallery.h"

#include <QDir>
#include <QDirIterator>
#include <QImageReader>
#include <QRandomGenerator>
#include <QStandardPaths>

#include <algorithm>

namespace {
// Enough for a large collection, small enough that pointing the app at the
// whole home directory doesn't hang it.
constexpr int maxPictures = 5000;
constexpr int maxWatched = 200;
}

Gallery::Gallery(QObject *parent) : QObject(parent) {
    connect(&m_timer, &QTimer::timeout, this, [this] { if (!m_pinned) step(1); });
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(300);
    connect(&m_debounce, &QTimer::timeout, this, &Gallery::rescan);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { m_debounce.start(); });
}

QString Gallery::defaultFolder() {
    return QStandardPaths::writableLocation(QStandardPaths::PicturesLocation) + "/pomo";
}

QUrl Gallery::current() const {
    return list().isEmpty() ? QUrl() : QUrl::fromLocalFile(list().at(m_at[side()]));
}

void Gallery::configure(bool active, const QString &folder, bool shuffle, int seconds) {
    const QString wanted = folder.isEmpty() ? defaultFolder() : folder;
    const bool reload = active && (!m_active || wanted != m_folder || shuffle != m_shuffle);
    const bool retime = reload || active != m_active || seconds != m_seconds;
    const bool moved = wanted != m_folder;
    m_active = active;
    m_folder = wanted;
    m_shuffle = shuffle;
    m_seconds = seconds;
    if (moved)
        emit folderChanged();
    if (reload) {
        // Created on first use, so there is somewhere to drop pictures.
        if (m_folder == defaultFolder())
            QDir().mkpath(m_folder);
        m_lists[0].clear();
        m_lists[1].clear();
        rescan();
    }
    if (retime)
        restartTimer();
}

void Gallery::rescan() {
    if (!m_active)
        return;
    const QString shown = list().isEmpty() ? QString() : list().at(m_at[side()]);

    QStringList filters;
    for (const QByteArray &format : QImageReader::supportedImageFormats())
        filters << "*." + QString::fromLatin1(format);

    QStringList found[2];
    const QDir root(m_folder);
    QDirIterator files(m_folder, filters, QDir::Files, QDirIterator::Subdirectories);
    while (files.hasNext() && found[0].size() + found[1].size() < maxPictures) {
        const QString path = files.next();
        const bool forBreaks = root.relativeFilePath(path).startsWith("pauses/", Qt::CaseInsensitive);
        found[forBreaks ? 1 : 0] << path;
    }
    // With only break pictures, they serve for work too.
    if (found[0].isEmpty())
        found[0] = found[1];

    for (int i = 0; i < 2; ++i) {
        found[i].sort();
        if (m_shuffle)
            std::shuffle(found[i].begin(), found[i].end(), *QRandomGenerator::global());
        // A rescan keeps the order already on screen and appends newcomers.
        QStringList ordered;
        for (const QString &path : std::as_const(m_lists[i]))
            if (found[i].contains(path))
                ordered << path;
        for (const QString &path : std::as_const(found[i]))
            if (!ordered.contains(path))
                ordered << path;
        m_lists[i] = ordered;
        m_at[i] = qBound(0, m_at[i], qMax(0, int(ordered.size()) - 1));
    }
    const int keep = list().indexOf(shown);
    if (keep >= 0)
        m_at[side()] = keep;

    if (!m_watcher.directories().isEmpty())
        m_watcher.removePaths(m_watcher.directories());
    if (root.exists()) {
        QStringList directories{m_folder};
        QDirIterator subdirectories(m_folder, QDir::Dirs | QDir::NoDotAndDotDot, QDirIterator::Subdirectories);
        while (subdirectories.hasNext() && directories.size() < maxWatched)
            directories << subdirectories.next();
        m_watcher.addPaths(directories);
    }
    emit currentChanged();
}

void Gallery::setOnBreak(bool onBreak) {
    if (onBreak == m_onBreak)
        return;
    const int before = side();
    m_onBreak = onBreak;
    if (side() != before)
        emit currentChanged();
}

void Gallery::newSession() {
    if (m_active && !m_pinned && m_seconds == 0)
        step(1);
}

void Gallery::step(int by) {
    const int size = list().size();
    if (size < 2)
        return;
    int &at = m_at[side()];
    at = (at + by % size + size) % size;
    // A change by hand gets the full interval before the next one.
    restartTimer();
    emit currentChanged();
}

void Gallery::togglePin() {
    m_pinned = !m_pinned;
    restartTimer();
    emit pinnedChanged();
}

void Gallery::restartTimer() {
    m_timer.stop();
    if (m_active && !m_pinned && m_seconds > 0)
        m_timer.start(m_seconds * 1000);
}
