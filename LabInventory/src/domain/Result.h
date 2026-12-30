#pragma once
#include <QString>
#include <optional>
#include <utility>

namespace domain {

enum class ErrorCode {
    Ok = 0,
    Validation,     // 校验失败（超量、缺字段、超限额...）
    Permission,     // 越权 / 资质不足
    NotFound,
    Conflict,       // 状态非法 / 重复操作
    Concurrency,    // 乐观锁冲突
    Db,             // 数据库错误
    Internal
};

struct Error {
    ErrorCode code = ErrorCode::Ok;
    QString message;
};

template <class T>
class Result {
public:
    static Result ok(T v) {
        Result r;
        r.m_value = std::move(v);
        return r;
    }
    static Result fail(ErrorCode c, QString msg) {
        Result r;
        r.m_error = Error{c, std::move(msg)};
        return r;
    }

    bool isOk() const { return m_error.code == ErrorCode::Ok; }
    explicit operator bool() const { return isOk(); }

    const T& value() const { return *m_value; }
    T& value() { return *m_value; }

    const Error& error() const { return m_error; }
    QString message() const { return m_error.message; }

private:
    std::optional<T> m_value;
    Error m_error;
};

struct Unit {};
using Status = Result<Unit>;

inline Status okStatus() { return Status::ok(Unit{}); }
inline Status failStatus(ErrorCode c, QString msg) {
    return Status::fail(c, std::move(msg));
}

} // namespace domain
