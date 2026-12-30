#include "common/SchemaInitializer.h"
#include "common/DbManager.h"
#include "common/Transaction.h"
#include <QDateTime>
#include <QFile>
#include <QSqlError>
#include <QSqlQuery>
#include <QStringList>

namespace common {
namespace {

// 每次修改 schema.sql 时 +1；开发期改表后删除旧库文件即可重建
constexpr int SCHEMA_VERSION = 3;

// 按“;”切分，但 CREATE TRIGGER ... BEGIN ... END; 整体保留
QStringList splitSql(const QString& script) {
    QStringList stmts;
    QString cur;
    bool inTrigger = false;
    const QStringList lines = script.split(QLatin1Char('\n'));
    for (const QString& raw : lines) {
        QString line = raw;
        const int c = line.indexOf(QStringLiteral("--"));
        if (c >= 0)
            line = line.left(c);
        if (line.trimmed().isEmpty())
            continue;

        cur += line + QLatin1Char('\n');
        const QString up = line.toUpper();
        if (up.contains(QStringLiteral("CREATE TRIGGER")))
            inTrigger = true;
        if (inTrigger) {
            if (up.contains(QStringLiteral("END;"))) {
                stmts << cur.trimmed();
                cur.clear();
                inTrigger = false;
            }
        } else if (line.contains(QLatin1Char(';'))) {
            const QStringList parts = cur.split(QLatin1Char(';'), Qt::SkipEmptyParts);
            for (const QString& p : parts) {
                if (!p.trimmed().isEmpty())
                    stmts << p.trimmed();
            }
            cur.clear();
        }
    }
    if (!cur.trimmed().isEmpty())
        stmts << cur.trimmed();
    return stmts;
}

} // namespace

domain::Status SchemaInitializer::run(QString* errOut) {
    if (currentVersion() == SCHEMA_VERSION)
        return domain::okStatus();

    QFile f(QStringLiteral(":/sql/schema.sql"));
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text))
        return domain::failStatus(domain::ErrorCode::Internal,
                                  QStringLiteral("无法读取 schema.sql"));

    const QString script = QString::fromUtf8(f.readAll());
    const QStringList stmts = splitSql(script);

    auto db = DbManager::instance().db();
    Transaction tx(db);
    QString err;
    if (!tx.begin(&err))
        return domain::failStatus(domain::ErrorCode::Db, err);

    QSqlQuery q(db);
    for (const QString& s : stmts) {
        if (!q.exec(s)) {
            const QString msg = QStringLiteral("DDL 失败：%1\n语句: %2")
                                    .arg(q.lastError().text(), s.left(120));
            if (errOut)
                *errOut = msg;
            return domain::failStatus(domain::ErrorCode::Db, msg); // tx 析构自动回滚
        }
    }
    q.prepare(QStringLiteral(
        "INSERT OR IGNORE INTO t_schema_version(version, applied_at) VALUES(?, ?)"));
    q.addBindValue(SCHEMA_VERSION);
    q.addBindValue(QDateTime::currentDateTime().toString(Qt::ISODate));
    if (!q.exec())
        return domain::failStatus(domain::ErrorCode::Db, q.lastError().text());
    if (!tx.commit(&err))
        return domain::failStatus(domain::ErrorCode::Db, err);
    return domain::okStatus();
}

int SchemaInitializer::currentVersion() {
    QSqlQuery q(DbManager::instance().db());
    if (q.exec(QStringLiteral("SELECT MAX(version) FROM t_schema_version")) && q.next())
        return q.value(0).toInt();
    return 0;
}

} // namespace common
