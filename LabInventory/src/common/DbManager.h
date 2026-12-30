#pragma once
#include <QSqlDatabase>
#include <QString>

namespace common {

class DbManager {
public:
    static DbManager& instance();

    bool open(const QString& filePath, QString* errOut = nullptr);
    QSqlDatabase db() const;
    QString dbPath() const { return m_path; }
    void close();

private:
    DbManager() = default;
    DbManager(const DbManager&) = delete;
    DbManager& operator=(const DbManager&) = delete;

    QString m_connName = QStringLiteral("lab_main");
    QString m_path;
};

} // namespace common
