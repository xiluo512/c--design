#include <QApplication>
#include <QStandardPaths>
#include <QDir>
#include <QMessageBox>
#include "common/DbManager.h"
#include "common/SchemaInitializer.h"
#include "ui/MainWindow.h"

int main(int argc, char* argv[]) {
    QApplication app(argc, argv);
    QApplication::setApplicationName(QStringLiteral("LabInventory"));
    QApplication::setOrganizationName(QStringLiteral("CourseDesign"));

    const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    const QString dbPath = QDir(dir).filePath(QStringLiteral("lab_inventory.db"));

    QString err;
    if (!common::DbManager::instance().open(dbPath, &err)) {
        QMessageBox::critical(nullptr, QStringLiteral("启动失败"), err);
        return 1;
    }
    auto st = common::SchemaInitializer::run(&err);
    if (!st.isOk()) {
        QMessageBox::critical(nullptr, QStringLiteral("建库失败"), st.message() + "\n" + err);
        return 2;
    }

    ui::MainWindow w;
    w.show();
    const int rc = app.exec();
    common::DbManager::instance().close();
    return rc;
}
