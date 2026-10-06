/** RemoteConsole：UART日志由Logger输出，Telnet只在认证后接收命令和实时日志。
 * 首行 AUTH <TELNET_PASSWORD>，10秒未通过关闭。屏蔽Telnet IAC协商，不回显密码。
 * 读写都有字节预算，不用readString或阻塞等待；只允许一个测试客户端。
 */
#pragma once
#include <WiFi.h>
#include "Logger.h"
#include "TelnetInputSource.h"
#include "../hardware/NetworkConfig.h"
class RemoteConsole {
 public:
  explicit RemoteConsole(TelnetInputSource& source)
      : input(source), server(NetworkConfig::TELNET_PORT) {}
  void begin() {
    server.begin();
    active = this;
    Console.setSink(&remoteSink);
    Console.printf("TELNET_READY port=%u AUTH required\n", NetworkConfig::TELNET_PORT);
  }
  void end() {
    client.stop();
    server.end();
    authenticated = false;
    if (active == this) {
      active = nullptr;
      Console.setSink(nullptr);
    }
  }
  void update(uint32_t now) {
    if (!client || !client.connected()) {
      auto incoming = server.accept();
      if (incoming) {
        client = incoming;
        client.setNoDelay(true);
        authenticated = false;
        lineSize = 0;
        acceptedAt = now;
        iac = 0;
        client.print("ToyDog AUTH <password>\r\n");
      } else
        return;
    }
    if (!authenticated && now - acceptedAt >= NetworkConfig::AUTH_TIMEOUT_MS) {
      client.stop();
      return;
    }
    for (uint8_t budget = 0; budget < kReadBudget && client.available(); ++budget) {
      uint8_t c = client.read();
      if (c == 255) {
        iac = 2;
        continue;
      }
      if (iac) {
        --iac;
        continue;
      }
      if (authenticated) {
        input.feed(c, now);
        continue;
      }
      if (c == '\r')
        continue;
      if (c == '\n') {
        line[lineSize] = '\0';
        authenticated =
            strncmp(line, "AUTH ", 5) == 0 && strcmp(line + 5, NetworkConfig::TELNET_PASSWORD) == 0;
        memset(line, 0, sizeof(line));
        lineSize = 0;
        if (authenticated) {
          client.print("AUTH OK\r\n");
          Console.println("TELNET authenticated");
        } else {
          client.print("AUTH FAILED\r\n");
          client.stop();
        }
        break;
      }
      if (c == 8 || c == 127) {
        if (lineSize)
          --lineSize;
        continue;
      }
      if (lineSize < sizeof(line) - 1)
        line[lineSize++] = char(c);
      else {
        client.stop();
        break;
      }
    }
  }

 private:
  static constexpr uint8_t kReadBudget = 32;
  TelnetInputSource& input;
  NetworkServer server;
  NetworkClient client;
  bool authenticated = false;
  uint32_t acceptedAt = 0;
  char line[128]{};
  size_t lineSize = 0;
  uint8_t iac = 0;
  static inline RemoteConsole* active = nullptr;
  static size_t remoteSink(const uint8_t* p, size_t n) {
    if (!active || !active->authenticated || !active->client.connected())
      return 0;
    int room = active->client.availableForWrite();
    return room > 0 ? active->client.write(p, std::min(n, size_t(room))) : 0;
  }
};
