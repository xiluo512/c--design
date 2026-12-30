// MainWindow.cpp
#include "ui/MainWindow.h"
#include "common/DbManager.h"
#include "common/SchemaInitializer.h"
#include "common/Transaction.h"
#include <QPlainTextEdit>
#include <QSqlError>
#include <QSqlQuery>
#include <QSqlRecord>
#include <QStringList>

namespace ui {

MainWindow::MainWindow(QWidget* parent) : QMainWindow(parent) {
    setWindowTitle(QStringLiteral("实验室耗材与试剂库存管理系统 v0.2 - 骨架自检"));
    resize(820, 560);
    m_log = new QPlainTextEdit(this);
    m_log->setReadOnly(true);
    setCentralWidget(m_log);
    runSelfCheck();
}

void MainWindow::runSelfCheck() {
    auto db = common::DbManager::instance().db();
    auto say = [&](const QString& s) { m_log->appendPlainText(s); };

    say(QStringLiteral("DB 路径: ") + common::DbManager::instance().dbPath());
    say(QStringLiteral("Schema 版本: %1").arg(common::SchemaInitializer::currentVersion()));

    QSqlQuery q(db);
    q.exec(QStringLiteral("PRAGMA foreign_keys"));
    if (q.next()) say(QStringLiteral("foreign_keys = %1  (必须为 1)").arg(q.value(0).toInt()));
    q.exec(QStringLiteral("PRAGMA journal_mode"));
    if (q.next()) say(QStringLiteral("journal_mode = %1").arg(q.value(0).toString()));

    const QStringList tables = db.tables();
    int bizCount = 0;
    say(QStringLiteral("\n--- 表清单 ---"));
    for (const QString& t : tables) {
        if (t.startsWith(QLatin1String("t_")) && t != QLatin1String("t_schema_version")) ++bizCount;
        if (t.startsWith(QLatin1String("t_"))) say(QStringLiteral("  ") + t);
    }
    say(QStringLiteral("业务表数量 = %1").arg(bizCount));

    // 自检 1：CHECK 约束 / 外键（负库存必须被拒）
    say(QStringLiteral("\n--- 约束自检 ---"));
    q.exec(QStringLiteral("INSERT INTO t_location(code,name) VALUES('__TEST__','测试库位')"));
    const bool negOk = q.exec(QStringLiteral(
        "INSERT INTO t_stock_balance(material_id,batch_id,location_id,qty_milli,updated_at) "
        "VALUES(999999,999999,999999,-1,'2026-01-01')"));
    say(negOk ? QStringLiteral("[FAIL] 负库存/外键未被拦截！")
              : QStringLiteral("[OK] 非法写入被拒: ") + q.lastError().text().left(80));
    q.exec(QStringLiteral("DELETE FROM t_location WHERE code='__TEST__'"));

    // 自检 2：事务回滚
    {
        common::Transaction tx(db);
        QString err;
        tx.begin(&err);
        QSqlQuery q2(db);
        q2.exec(QStringLiteral("INSERT INTO t_supplier(name) VALUES('__ROLLBACK__')"));
        // 不 commit，析构应回滚
    }
    q.exec(QStringLiteral("SELECT COUNT(*) FROM t_supplier WHERE name='__ROLLBACK__'"));
    q.next();
    say(q.value(0).toInt() == 0 ? QStringLiteral("[OK] 事务析构自动回滚生效")
                                : QStringLiteral("[FAIL] 事务未回滚！"));

    say(QStringLiteral("\n骨架自检完成。下一步：种子数据 + 登录。"));
}

} // namespace ui
