#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QUrl>

// The pictures of image mode: everything under one folder, shown one at a
// time. A `pauses` subfolder, when it has pictures, takes over during breaks.
// Exposed to QML as `gallery`.
class Gallery : public QObject {
    Q_OBJECT
    Q_PROPERTY(QUrl current READ current NOTIFY currentChanged)
    Q_PROPERTY(int count READ count NOTIFY currentChanged)
    Q_PROPERTY(int position READ position NOTIFY currentChanged)
    Q_PROPERTY(bool pinned READ pinned NOTIFY pinnedChanged)
    Q_PROPERTY(QString folder READ folder NOTIFY folderChanged)
    Q_PROPERTY(QUrl folderUrl READ folderUrl NOTIFY folderChanged)

public:
    explicit Gallery(QObject *parent = nullptr);

    static QString defaultFolder();

    QUrl current() const;
    int count() const { return list().size(); }
    // From 1; 0 when there is no picture.
    int position() const { return list().isEmpty() ? 0 : m_at[side()] + 1; }
    bool pinned() const { return m_pinned; }
    QString folder() const { return m_folder; }
    QUrl folderUrl() const { return QUrl::fromLocalFile(m_folder); }

    // An empty folder means the default one. `seconds` of 0 changes the
    // picture only on newSession().
    void configure(bool active, const QString &folder, bool shuffle, int seconds);
    void setOnBreak(bool onBreak);
    void newSession();

    Q_INVOKABLE void next() { step(1); }
    Q_INVOKABLE void previous() { step(-1); }
    // A pinned picture stays until unpinned or changed by hand.
    Q_INVOKABLE void togglePin();
    Q_INVOKABLE void rescan();

signals:
    void currentChanged();
    void pinnedChanged();
    void folderChanged();

private:
    // 0 for the work pictures, 1 for the break pictures.
    int side() const { return m_onBreak && !m_lists[1].isEmpty() ? 1 : 0; }
    const QStringList &list() const { return m_lists[side()]; }
    void step(int by);
    void restartTimer();

    QString m_folder;
    QStringList m_lists[2];
    int m_at[2] = {0, 0};
    bool m_active = false;
    bool m_shuffle = true;
    bool m_onBreak = false;
    bool m_pinned = false;
    int m_seconds = 60;
    QTimer m_timer;
    QTimer m_debounce;
    QFileSystemWatcher m_watcher;
};
