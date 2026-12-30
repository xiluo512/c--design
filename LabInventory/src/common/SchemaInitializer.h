#pragma once
#include <QString>
#include "domain/Result.h"

namespace common{
    class SchemaInitializer{
        public:
            static domain::Status run(QString* errOut = nullptr);
            static int currentVersion();
    };
}