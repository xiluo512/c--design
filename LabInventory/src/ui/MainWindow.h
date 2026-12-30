// MainWindow.h
#pragma once
#include <QMainWindow>
class QPlainTextEdit;

namespace ui {
class MainWindow : public QMainWindow {
    Q_OBJECT
public:
    explicit MainWindow(QWidget* parent = nullptr);
private:
    void runSelfCheck();
    QPlainTextEdit* m_log = nullptr;
};
} // namespace ui
