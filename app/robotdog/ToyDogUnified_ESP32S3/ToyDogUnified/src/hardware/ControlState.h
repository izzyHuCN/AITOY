/** ControlState：共享采样和复位诊断存储，无动态分配。只由主循环写。 */
#pragma once
#include <Arduino.h>
enum ResetState {
  ST_RELEASED,
  ST_POWER_WAIT,
  ST_HOMING,
  ST_FINAL_BRAKE,
  ST_CENTER_HOLD,
  ST_MANUAL_BRAKE,
  ST_ACTION,
  ST_FAULT
};
struct ControlState {
  ResetState state = ST_RELEASED;
  bool pwmReady = false;
  int adc[4] = {};
  int electricalPWM[4] = {};
  int adcCommand[4] = {};
  int goalADC[4] = {};
  bool homeLocked[4] = {};
  int homeDesiredAdcSign[4] = {};
  int homeDriveSign[4] = {};
  int8_t learnedAdcResponseSign[4] = {};
  bool homeDirectionConfirmed[4] = {};
  uint8_t directionBrakeTicks[4] = {};
  int previousADC[4] = {};
  int previousCenterError[4] = {};
  int previousCenterDistance[4] = {};
  int dynamicBrakeLead[4] = {};
  float filteredSpeed[4] = {};
  bool adcFilterReady[4] = {};
  int adcLastGood[4] = {};
  int8_t adcWrapPendingSide[4] = {};
  uint8_t adcWrapPendingCount[4] = {};
  uint32_t adcRejectedCount[4] = {};
  int adcBatchCandidate[4] = {};
  bool adcCandidateAcceptedThisTick[4] = {};
  bool adcLargeJumpRejectedThisTick[4] = {};
  bool adcRecoveryPending[4] = {};
  int adcRecoveryCandidate[4] = {};
  int8_t adcRecoveryDirection[4] = {};
  uint8_t adcRecoveryCount[4] = {};
  uint32_t adcRecoveredCount[4] = {};
  uint32_t stateStart = 0;
  bool otaUploading = false;   // 上传拥有硬件：连硬刹车也不能唤醒，必须保持释放。
  bool motionAllowed = false;  // 网络启动前关闭，确认WIFI_OFF之后打开。
};
