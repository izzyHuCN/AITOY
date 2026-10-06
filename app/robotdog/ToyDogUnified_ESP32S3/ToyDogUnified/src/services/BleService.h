/** BleService/BleInputSource：S3 BLE NUS按钮服务。回调只入队或置连接标志。
 * 不访问ADC、电机、复位或WiFi。notify由主线程节流执行，20字节兼容默认MTU。
 * 临时测试默认不配对；量产安全/遥控器协议必须另行设计。
 */
#pragma once
#include "IInputSource.h"
#include "Logger.h"
#include "../hardware/NetworkConfig.h"
#if TOYDOG_BLE_ENABLED
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>
#endif
class BleInputSource final : public BufferedInput {
 public:
  BleInputSource() : BufferedInput(InputOrigin::Ble) {}
};
class BleService {
 public:
  explicit BleService(BleInputSource& input)
      : source(input)
#if TOYDOG_BLE_ENABLED
        ,
        writeCallbacks(*this),
        serverCallbacks(*this)
#endif
  {
  }
  void begin() {
#if TOYDOG_BLE_ENABLED
    BLEDevice::init(NetworkConfig::BLE_NAME);
    auto server = BLEDevice::createServer();
    server->setCallbacks(&serverCallbacks);
    auto service = server->createService(NetworkConfig::BLE_SERVICE);
    auto rx = service->createCharacteristic(
        NetworkConfig::BLE_RX,
        BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR);
    rx->setCallbacks(&writeCallbacks);
    tx = service->createCharacteristic(NetworkConfig::BLE_TX, BLECharacteristic::PROPERTY_NOTIFY |
                                                                  BLECharacteristic::PROPERTY_READ);
    tx->addDescriptor(new BLE2902());
    service->start();
    auto adv = BLEDevice::getAdvertising();
    adv->addServiceUUID(NetworkConfig::BLE_SERVICE);
    adv->setScanResponse(true);
    BLEDevice::startAdvertising();
    Console.println("BLE ready name=ToyDog-S3 NUS RX(write)/TX(notify)");
#else
    Console.println("BLE disabled: use UART/remote input");
#endif
  }
  void update(uint32_t now, const char* status) {
#if TOYDOG_BLE_ENABLED
    bool restart = false, online = false;
    portENTER_CRITICAL(&mux);
    restart = advertisePending;
    advertisePending = false;
    online = connected;
    portEXIT_CRITICAL(&mux);
    if (restart)
      BLEDevice::startAdvertising();
    if (online && now - lastNotify >= kNotifyMs) {
      lastNotify = now;
      char packet[kPacketBytes + 1];
      snprintf(packet, sizeof(packet), "%.20s", status);
      tx->setValue(reinterpret_cast<uint8_t*>(packet), strlen(packet));
      tx->notify();
    }
#else
    (void)now;
    (void)status;
#endif
  }

 private:
  BleInputSource& source;
#if TOYDOG_BLE_ENABLED
  static constexpr uint32_t kNotifyMs = 200;
  static constexpr size_t kPacketBytes = 20, kCommandBytes = 16;
  BLECharacteristic* tx = nullptr;
  uint32_t lastNotify = 0;
  bool connected = false, advertisePending = false;
  portMUX_TYPE mux = portMUX_INITIALIZER_UNLOCKED;
  class WriteCallbacks final : public BLECharacteristicCallbacks {
    BleService& owner;

   public:
    explicit WriteCallbacks(BleService& o) : owner(o) {}
    void onWrite(BLECharacteristic* c) override {
      String data = c->getValue();
      size_t n = std::min(size_t(data.length()), kCommandBytes);
      for (size_t i = 0; i < n; ++i)
        owner.source.feed(uint8_t(data[i]), millis());
    }
  } writeCallbacks;
  class ServerCallbacks final : public BLEServerCallbacks {
    BleService& owner;

   public:
    explicit ServerCallbacks(BleService& o) : owner(o) {}
    void onConnect(BLEServer*) override {
      portENTER_CRITICAL(&owner.mux);
      owner.connected = true;
      portEXIT_CRITICAL(&owner.mux);
    }
    void onDisconnect(BLEServer*) override {
      portENTER_CRITICAL(&owner.mux);
      owner.connected = false;
      owner.advertisePending = true;
      portEXIT_CRITICAL(&owner.mux);
    }
  } serverCallbacks;
#endif
};
