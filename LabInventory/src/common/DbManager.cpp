#include "common/DbManager.h"
#include <QDir>
#include <QFileInfo>
#include <QSqlError>
#include <QSqlQuery>

namespace common {

DbManager& DbManager::instance() {
    static DbManager inst;
    return inst;
}

bool DbManager::open(const QString& filePath, QString* errOut) {
    auto fail = [&](const QString& m) {
        if (errOut)
            *errOut = m;
        return false;
    };

    QDir().mkpath(QFileInfo(filePath).absolutePath());

    QSqlDatabase db = QSqlDatabase::contains(m_connName)
        ? QSqlDatabase::database(m_connName)
        : QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"), m_connName);

    db.setDatabaseName(filePath);
    if (!db.open())
        return fail(QStringLiteral("打开数据库失败：") + db.lastError().text());

    m_path = filePath;

    // 关键 PRAGMA：SQLite 默认关闭外键，必须每连接开启
    QSqlQuery q(db);
    const char* pragmas[] = {
        "PRAGMA foreign_keys = ON",
        "PRAGMA journal_mode = WAL",
        "PRAGMA synchronous = NORMAL",
        "PRAGMA busy_timeout = 3000"
    };
    for (const char* p : pragmas) {
        if (!q.exec(QString::fromLatin1(p)))
            return fail(QStringLiteral("PRAGMA 失败：") + q.lastError().text());
    }
    return true;
}

QSqlDatabase DbManager::db() const {
    return QSqlDatabase::database(m_connName);
}

void DbManager::close() {
    if (QSqlDatabase::contains(m_connName)) {
        QSqlDatabase::database(m_connName).close();
        QSqlDatabase::removeDatabase(m_connName);
    }
}

} // namespace common
