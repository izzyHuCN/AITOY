/** HttpControl：WiFi窗口内的浏览器备选控制，增量解析、有界缓冲、2秒超时。
 * Basic用户名dog，密码复用TELNET_PASSWORD。仅POST /cmd单字符，先响应再入队。
 * 无readString/阻塞等待；WiFi关闭后网页不能打断动作。没有实现WebSocket，避免误导。
 */
#pragma once
#include <WiFi.h>
#include <mbedtls/base64.h>
#include "IInputSource.h"
#include "../hardware/NetworkConfig.h"
class HttpControl {
 public:
  explicit HttpControl(BufferedInput& input) : source(input), server(NetworkConfig::HTTP_PORT) {}
  void begin() {
    char plain[160];
    snprintf(plain, sizeof(plain), "dog:%s", NetworkConfig::TELNET_PASSWORD);
    size_t n = 0;
    mbedtls_base64_encode(reinterpret_cast<unsigned char*>(auth), sizeof(auth) - 1, &n,
                          reinterpret_cast<unsigned char*>(plain), strlen(plain));
    auth[n] = '\0';
    memset(plain, 0, sizeof(plain));
    server.begin();
  }
  void end() {
    client.stop();
    server.end();
    reset();
  }
  void update(uint32_t now) {
    if (!client || !client.connected()) {
      client = server.accept();
      if (!client)
        return;
      reset();
      accepted = now;
    }
    if (now - accepted >= kTimeoutMs) {
      client.stop();
      reset();
      return;
    }
    if (responseSize) {
      int room = client.availableForWrite();
      if (room > 0) {
        size_t n = std::min(size_t(room), std::min(kWriteBudget, responseSize - sent));
        sent += client.write(reinterpret_cast<uint8_t*>(response + sent), n);
      }
      if (sent == responseSize) {
        if (command)
          source.feed(command, now);
        client.stop();
        reset();
      }
      return;
    }
    for (size_t n = 0; n < kReadBudget && client.available(); ++n) {
      if (size >= sizeof(request) - 1) {
        reply("413 Payload Too Large", "too large");
        return;
      }
      request[size++] = char(client.read());
      request[size] = '\0';
    }
    char* body = strstr(request, "\r\n\r\n");
    if (!body)
      return;
    body += 4;
    char supplied[256];
    bool found = header("Authorization", supplied, sizeof(supplied), body - 4);
    char expected[256];
    snprintf(expected, sizeof(expected), "Basic %s", auth);
    if (!found || strcmp(supplied, expected) != 0) {
      snprintf(response, sizeof(response),
               "HTTP/1.1 401 Unauthorized\r\nWWW-Authenticate: Basic "
               "realm=\"ToyDog\"\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
      responseSize = strlen(response);
      return;
    }
    if (strncmp(request, "GET / HTTP/", 11) == 0) {
      reply("200 OK", page, "text/html; charset=utf-8");
      return;
    }
    if (strncmp(request, "POST /cmd HTTP/", 15) != 0) {
      reply("404 Not Found", "use POST /cmd");
      return;
    }
    char length[24];
    if (!header("Content-Length", length, sizeof(length), body - 4) || strcmp(length, "1") != 0) {
      reply("400 Bad Request", "one command byte required");
      return;
    }
    if (size_t(body - request) >= size)
      return;
    ButtonId b;
    if (!decodeButton(uint8_t(*body), b)) {
      reply("400 Bad Request", "unknown command");
      return;
    }
    command = uint8_t(*body);
    reply("202 Accepted", "queued; motion closes WiFi, use BLE to interrupt");
  }

 private:
  static constexpr size_t kReadBudget = 64, kWriteBudget = 128;
  static constexpr uint32_t kTimeoutMs = 2000;
  BufferedInput& source;
  NetworkServer server;
  NetworkClient client;
  char auth[224]{}, request[768]{}, response[4096]{};
  size_t size = 0, responseSize = 0, sent = 0;
  uint32_t accepted = 0;
  uint8_t command = 0;
  bool header(const char* name, char* out, size_t capacity, const char* end) {
    const char* line = strstr(request, "\r\n");
    if (!line)
      return false;
    line += 2;
    size_t keyLength = strlen(name);
    while (line < end) {
      const char* next = strstr(line, "\r\n");
      if (!next || next > end)
        return false;
      if (size_t(next - line) > keyLength && strncasecmp(line, name, keyLength) == 0 &&
          line[keyLength] == ':') {
        const char* value = line + keyLength + 1;
        while (value < next && *value == ' ')
          ++value;
        size_t n = next - value;
        while (n && value[n - 1] == ' ')
          --n;
        if (n >= capacity)
          return false;
        memcpy(out, value, n);
        out[n] = '\0';
        return true;
      }
      line = next + 2;
    }
    return false;
  }
  void reset() {
    size = responseSize = sent = 0;
    command = 0;
    request[0] = '\0';
  }
  void reply(const char* code, const char* body, const char* type = "text/plain; charset=utf-8") {
    snprintf(response, sizeof(response),
             "HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %u\r\nConnection: close\r\n\r\n%s",
             code, type, unsigned(strlen(body)), body);
    responseSize = strlen(response);
  }
  static constexpr const char* page =
      R"HTML(<!doctype html><html lang="zh"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>ToyDog窗口控制</title><style>body{font:18px sans-serif;max-width:760px;margin:24px auto;padding:16px}button{font-size:18px;margin:6px;padding:16px}#msg{padding:16px;background:#eef}</style><h1>ToyDog WiFi窗口控制</h1><p>发送动作后WiFi会关闭。动作期间请用BLE或串口打断；本页面的停止按钮届时无效。</p><div id="keys"></div><p id="msg">待命</p><script>const keys=[['r','复位'],['w','前进'],['x','后退'],['l','左转'],['d','右转'],['L','左翻滚'],['R','右翻滚'],['f','前翻滚'],['k','后翻滚'],['g','打招呼'],['u','撒尿'],['h','倒立'],['j','蛙跳'],['q','停止后复位'],['b','保持刹车'],['s','释放'],['o','续开OTA']];for(const[c,label]of keys){let b=document.createElement('button');b.textContent=label;b.onclick=async()=>{try{let r=await fetch('/cmd',{method:'POST',body:c});document.querySelector('#msg').textContent=await r.text()}catch(e){document.querySelector('#msg').textContent='连接关闭：请用BLE/串口；动作结束后重新打开页面'}};document.querySelector('#keys').appendChild(b)}</script></html>)HTML";
};
