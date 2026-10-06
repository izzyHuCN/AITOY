/** AdcRingFilter：基准16次环形解包、双端各去2样本、接缝确认与大跳恢复。
 * 输入共享复位状态，输出adc与批候选；每次采样有限64次analogRead。
 * ADC2入口有二次闸门：motionAllowed && WIFI_OFF；禁止OTA时采样。
 */
#pragma once
#include "ControlState.h"
#include "AdcMath.h"
#include <algorithm>
#include <limits.h>
#include <WiFi.h>
class AdcRingFilter {
 public:
  explicit AdcRingFilter(ControlState& data) : s(data) {}
  /** chooseCircularAnchor：基准滤波步骤；仅主循环调用，有限执行。 */
  int chooseCircularAnchor(const int raw[BoardConfig::ADC_SAMPLE_COUNT]) {
    int bestAnchor = raw[0];
    int bestScore = INT_MAX;
    for (int candidate = 0; candidate < BoardConfig::ADC_SAMPLE_COUNT; candidate++) {
      int score = 0;
      for (int k = 0; k < BoardConfig::ADC_SAMPLE_COUNT; k++) {
        score += AdcMath::circularAbsoluteDistance(raw[candidate], raw[k]);
      }
      if (score < bestScore) {
        bestScore = score;
        bestAnchor = raw[candidate];
      }
    }
    return bestAnchor;
  }
  /** resetAdcFilters：基准滤波步骤；仅主循环调用，有限执行。 */
  void resetAdcFilters() {
    for (int i = 0; i < 4; i++) {
      s.adcFilterReady[i] = false;
      s.adcLastGood[i] = 0;
      s.adcWrapPendingSide[i] = 0;
      s.adcWrapPendingCount[i] = 0;
      s.adcRejectedCount[i] = 0;
      s.adcBatchCandidate[i] = 0;
      s.adcCandidateAcceptedThisTick[i] = false;
      s.adcLargeJumpRejectedThisTick[i] = false;
      s.adcRecoveryPending[i] = false;
      s.adcRecoveryCandidate[i] = 0;
      s.adcRecoveryDirection[i] = 0;
      s.adcRecoveryCount[i] = 0;
      s.adcRecoveredCount[i] = 0;
    }
  }
  /** acceptFilteredADC：基准滤波步骤；仅主循环调用，有限执行。 */
  void acceptFilteredADC(int i, int candidate) {
    candidate = AdcMath::normalizeADC(candidate);
    s.adcLastGood[i] = candidate;
    s.adc[i] = candidate;
    s.adcFilterReady[i] = true;
    s.adcWrapPendingSide[i] = 0;
    s.adcWrapPendingCount[i] = 0;
    s.adcCandidateAcceptedThisTick[i] = true;
    s.adcRecoveryPending[i] = false;
    s.adcRecoveryDirection[i] = 0;
    s.adcRecoveryCount[i] = 0;
  }
  /** rejectFilteredADC：基准滤波步骤；仅主循环调用，有限执行。 */
  void rejectFilteredADC(int i) {
    s.adc[i] = s.adcLastGood[i];
    s.adcRejectedCount[i]++;
  }
  /** filterADCCandidate：基准滤波步骤；仅主循环调用，有限执行。 */
  void filterADCCandidate(int i, int candidate) {
    candidate = AdcMath::normalizeADC(candidate);
    if (!s.adcFilterReady[i]) {
      acceptFilteredADC(i, candidate);
      return;
    }
    int previous = s.adcLastGood[i];
    int delta = AdcMath::circularSignedDelta(candidate, previous);
    int deltaAbs = abs(delta);
    bool highToLow =
        previous >= BoardConfig::ADC_SEAM_HIGH && candidate <= BoardConfig::ADC_SEAM_LOW;
    bool lowToHigh =
        previous <= BoardConfig::ADC_SEAM_LOW && candidate >= BoardConfig::ADC_SEAM_HIGH;
    bool crossing = highToLow || lowToHigh;
    if (crossing) {
      s.adcRecoveryPending[i] = false;
      s.adcRecoveryDirection[i] = 0;
      s.adcRecoveryCount[i] = 0;
      int8_t side = highToLow ? +1 : -1;
      if (deltaAbs > BoardConfig::ADC_MAX_WRAP_STEP) {
        s.adcWrapPendingSide[i] = 0;
        s.adcWrapPendingCount[i] = 0;
        rejectFilteredADC(i);
        return;
      }
      if (s.adcWrapPendingSide[i] == side) {
        if (s.adcWrapPendingCount[i] < 255)
          s.adcWrapPendingCount[i]++;
      } else {
        s.adcWrapPendingSide[i] = side;
        s.adcWrapPendingCount[i] = 1;
      }
      if (s.adcWrapPendingCount[i] < BoardConfig::ADC_WRAP_CONFIRM_COUNT) {
        rejectFilteredADC(i);
        return;
      }
      acceptFilteredADC(i, candidate);
      return;
    }
    s.adcWrapPendingSide[i] = 0;
    s.adcWrapPendingCount[i] = 0;
    if (deltaAbs > BoardConfig::ADC_MAX_NORMAL_STEP) {
      s.adcLargeJumpRejectedThisTick[i] = true;
      if (deltaAbs > BoardConfig::ADC_RECOVERY_MAX_FROM_LAST) {
        s.adcRecoveryPending[i] = false;
        s.adcRecoveryDirection[i] = 0;
        s.adcRecoveryCount[i] = 0;
        rejectFilteredADC(i);
        return;
      }
      if (s.state == ST_HOMING && !s.homeDirectionConfirmed[i]) {
        s.adcRecoveryPending[i] = false;
        s.adcRecoveryDirection[i] = 0;
        s.adcRecoveryCount[i] = 0;
        rejectFilteredADC(i);
        return;
      }
      int8_t candidateDirection = delta > 0 ? +1 : -1;
      int expectedAdcDirection = 0;
      if (s.state == ST_HOMING && !s.homeLocked[i] && s.homeDirectionConfirmed[i] &&
          s.learnedAdcResponseSign[i] != 0) {
        expectedAdcDirection = s.homeDesiredAdcSign[i];
      }
      if (expectedAdcDirection != 0 && candidateDirection != expectedAdcDirection) {
        s.adcRecoveryPending[i] = false;
        s.adcRecoveryDirection[i] = 0;
        s.adcRecoveryCount[i] = 0;
        rejectFilteredADC(i);
        return;
      }
      if (s.adcRecoveryPending[i]) {
        int continuation = AdcMath::circularSignedDelta(candidate, s.adcRecoveryCandidate[i]);
        int continuationAbs = abs(continuation);
        bool sameDirection = continuation == 0 ||
                             (continuation > 0 && s.adcRecoveryDirection[i] > 0) ||
                             (continuation < 0 && s.adcRecoveryDirection[i] < 0);
        bool plausibleStep = continuationAbs <= BoardConfig::ADC_RECOVERY_MAX_STEP;
        if (sameDirection && plausibleStep) {
          s.adcRecoveryCandidate[i] = candidate;
          if (s.adcRecoveryCount[i] < 255)
            s.adcRecoveryCount[i]++;
          if (s.adcRecoveryCount[i] >= BoardConfig::ADC_RECOVERY_CONFIRM_COUNT) {
            s.adcRecoveredCount[i]++;
            acceptFilteredADC(i, candidate);
            return;
          }
          rejectFilteredADC(i);
          return;
        }
      }
      s.adcRecoveryPending[i] = true;
      s.adcRecoveryCandidate[i] = candidate;
      s.adcRecoveryDirection[i] = candidateDirection;
      s.adcRecoveryCount[i] = 1;
      rejectFilteredADC(i);
      return;
    }
    acceptFilteredADC(i, candidate);
  }
  /** sampleAll：基准滤波步骤；仅主循环调用，有限执行。 */
  bool sampleAll() {
    if (!s.motionAllowed || s.otaUploading || WiFi.getMode() != WIFI_OFF)
      return false;
    for (int i = 0; i < 4; i++) {
      s.adcCandidateAcceptedThisTick[i] = false;
      s.adcLargeJumpRejectedThisTick[i] = false;
      int raw[BoardConfig::ADC_SAMPLE_COUNT];
      for (int k = 0; k < BoardConfig::ADC_SAMPLE_COUNT; k++) {
        int value = analogRead(BoardConfig::POT[i]);
        if (value < 5)
          value = 0;
        if (value > 4090)
          value = 4095;
        raw[k] = value;
      }
      int anchor = s.adcFilterReady[i] ? s.adcLastGood[i] : chooseCircularAnchor(raw);
      int unwrapped[BoardConfig::ADC_SAMPLE_COUNT];
      for (int k = 0; k < BoardConfig::ADC_SAMPLE_COUNT; k++) {
        int value = raw[k];
        int delta = value - anchor;
        if (delta > BoardConfig::ADC_PERIOD / 2)
          value -= BoardConfig::ADC_PERIOD;
        if (delta < -BoardConfig::ADC_PERIOD / 2)
          value += BoardConfig::ADC_PERIOD;
        unwrapped[k] = value;
      }
      std::sort(unwrapped, unwrapped + BoardConfig::ADC_SAMPLE_COUNT);
      long sum = 0;
      for (int k = BoardConfig::ADC_TRIM_COUNT;
           k < BoardConfig::ADC_SAMPLE_COUNT - BoardConfig::ADC_TRIM_COUNT; k++) {
        sum += unwrapped[k];
      }
      const int keptCount = BoardConfig::ADC_SAMPLE_COUNT - 2 * BoardConfig::ADC_TRIM_COUNT;
      int candidate = AdcMath::normalizeADC((int)(sum / keptCount));
      s.adcBatchCandidate[i] = candidate;
      filterADCCandidate(i, candidate);
    }
    return true;
  }

 private:
  ControlState& s;
};
