cmake_minimum_required(VERSION 3.16)
project(LabInventory VERSION 0.2 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
set(CMAKE_AUTOUIC ON)

# 只面向 Qt 6（本机 CMake 4.x 下旧的 QT NAMES 两步写法会导致 AUTOMOC 找不到 Qt6::moc）
find_package(Qt6 REQUIRED COMPONENTS Core Gui Widgets Sql)

add_executable(LabInventory
    src/main.cpp
    src/domain/Enums.h
    src/domain/Result.h
    src/common/DbManager.h          src/common/DbManager.cpp
    src/common/Transaction.h        src/common/Transaction.cpp
    src/common/SchemaInitializer.h  src/common/SchemaInitializer.cpp
    src/ui/MainWindow.h             src/ui/MainWindow.cpp
    resources/app.qrc
)

target_include_directories(LabInventory PRIVATE src)
target_link_libraries(LabInventory PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Widgets
    Qt6::Sql
)
