/** ActionManager只依赖无线门接口，方便用假时钟/假无线做调度回归。 */
#pragma once
#include <cstdint>
class IOtaControl {
 public:
  virtual ~IOtaControl() = default;
  virtual bool isOff() const = 0;
  virtual bool isUploading() const = 0;
  virtual bool blocksInput(uint32_t) const {
    return false;
  }  // 上传期积压事件是否拒绝。
  virtual void close(const char* reason) = 0;
  virtual void open(uint32_t now, bool release) = 0;
  virtual bool takeExpired() = 0;
};
