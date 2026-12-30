#include "common/Transaction.h"
#include <QSqlError>
#include <QSqlQuery>

namespace common {

Transaction::Transaction(QSqlDatabase db) : m_db(db) {}

Transaction::~Transaction() {
    if (m_active)
        rollback();
}

bool Transaction::begin(QString* errOut) {
    if (m_active) {
        if (errOut)
            *errOut = QStringLiteral("事务已开启");
        return false;
    }
    QSqlQuery q(m_db);
    // IMMEDIATE：立即取写锁，避免升级锁失败导致的 SQLITE_BUSY
    if (!q.exec(QStringLiteral("BEGIN IMMEDIATE"))) {
        if (errOut)
            *errOut = q.lastError().text();
        return false;
    }
    m_active = true;
    return true;
}

bool Transaction::commit(QString* errOut) {
    if (!m_active)
        return true;
    QSqlQuery q(m_db);
    if (!q.exec(QStringLiteral("COMMIT"))) {
        if (errOut)
            *errOut = q.lastError().text();
        rollback();
        return false;
    }
    m_active = false;
    return true;
}

void Transaction::rollback() {
    if (!m_active)
        return;
    QSqlQuery q(m_db);
    q.exec(QStringLiteral("ROLLBACK"));
    m_active = false;
}

} // namespace common
