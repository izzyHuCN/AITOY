/** Logger：统一UART及已认证Telnet输出。主线程使用；有限环形缓存，慢终端丢日志而不阻塞电机。
 * print/println兼容原动作输出，自动识别WARN/FAULT/ERROR前缀；log可显式指定级别。
 * printf/println统一加[毫秒][级别]，不打印任何密码。
 */
#pragma once
#include <Arduino.h>
#include <cstdarg>
#include <cstdio>
enum class LogLevel : uint8_t { Debug, Info, Warning, Error };
class Logger : public Print {
 public:
  using Sink = size_t (*)(const uint8_t*, size_t);
  size_t write(uint8_t c) override {
    if (count == kCapacity) {
      ++dropped;
      return 0;
    }
    bytes[tail] = c;
    tail = (tail + 1) % kCapacity;
    ++count;
    return 1;
  }
  using Print::write;
  int availableForWrite() override {
    return int(kCapacity - count);
  }  // 旧动作按缓存余量节流日志。
  /** 最低输出级别；默认Info，调试时可显式Debug。只影响业务格式化日志。 */
  void setLevel(LogLevel level) {
    minimum = level;
  }
  using Print::println;
  size_t println(const char* line) {
    LogLevel level = infer(line);
    if (level < minimum)
      return 0;
    prefix(level);
    size_t n = print(line);
    return n + Print::println();
  }
  /** 兼容原printf；WARN/FAULT/ERROR归类，其他为Info，不改变原参数值。 */
  void printf(const char* fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    emit(infer(fmt), fmt, ap);
    va_end(ap);
  }
  /** 新模块显式级别入口；格式、缓存及不阻塞语义与printf相同。 */
  void log(LogLevel level, const char* fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    emit(level, fmt, ap);
    va_end(ap);
  }
  void setSink(Sink fn) {
    sink = fn;
  }
  void flushBudget() {
    uint8_t out[kBudget];
    size_t n = 0;
    int room = Serial.availableForWrite();
    while (count && n < sizeof(out) && n < size_t(room > 0 ? room : 0)) {
      out[n++] = bytes[head];
      head = (head + 1) % kCapacity;
      --count;
    }
    if (n) {
      Serial.write(out, n);
      if (sink)
        sink(out, n);
    }  // 远程慢客户端只丢远程日志，不拖延UART。
  }
  uint32_t droppedCount() const {
    return dropped;
  }

 private:
  static LogLevel infer(const char* text) {
    if (strncmp(text, "ERROR", 5) == 0 || strncmp(text, "FAULT", 5) == 0)
      return LogLevel::Error;
    if (strncmp(text, "WARN", 4) == 0)
      return LogLevel::Warning;
    return LogLevel::Info;
  }
  void prefix(LogLevel level) {
    static constexpr const char* names[] = {"DEBUG", "INFO", "WARN", "ERROR"};
    char prefixText[48];
    snprintf(prefixText, sizeof(prefixText), "[%lu][%s] ", (unsigned long)millis(),
             names[uint8_t(level)]);
    print(prefixText);
  }
  void emit(LogLevel level, const char* fmt, va_list args) {
    if (level < minimum)
      return;
    char line[kLine];
    vsnprintf(line, sizeof(line), fmt, args);
    prefix(level);
    print(line);
  }
  LogLevel minimum = LogLevel::Info;
  static constexpr size_t kCapacity = 16384, kLine = 768, kBudget = 64;
  uint8_t bytes[kCapacity]{};
  size_t head = 0, tail = 0, count = 0;
  uint32_t dropped = 0;
  Sink sink = nullptr;
};
inline Logger Console;
