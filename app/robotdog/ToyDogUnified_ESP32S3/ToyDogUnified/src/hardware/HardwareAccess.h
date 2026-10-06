/** HardwareAccess：迁移内核的引用门面，无第二份ADC/复位数据。 */
#pragma once
#include "Hardware.h"
#include "../services/Logger.h"
class HardwareAccess : protected BoardConfig {
 protected:
  Hardware& hw;
  decltype(ControlState::pwmReady)& pwmReady;
  decltype(ControlState::adc)& adc;
  decltype(ControlState::electricalPWM)& electricalPWM;
  decltype(ControlState::adcCommand)& adcCommand;
  decltype(ControlState::goalADC)& goalADC;
  decltype(ControlState::homeLocked)& homeLocked;
  decltype(ControlState::homeDesiredAdcSign)& homeDesiredAdcSign;
  decltype(ControlState::homeDriveSign)& homeDriveSign;
  decltype(ControlState::learnedAdcResponseSign)& learnedAdcResponseSign;
  decltype(ControlState::homeDirectionConfirmed)& homeDirectionConfirmed;
  decltype(ControlState::directionBrakeTicks)& directionBrakeTicks;
  decltype(ControlState::previousADC)& previousADC;
  decltype(ControlState::previousCenterError)& previousCenterError;
  decltype(ControlState::previousCenterDistance)& previousCenterDistance;
  decltype(ControlState::dynamicBrakeLead)& dynamicBrakeLead;
  decltype(ControlState::filteredSpeed)& filteredSpeed;
  decltype(ControlState::adcFilterReady)& adcFilterReady;
  decltype(ControlState::adcLastGood)& adcLastGood;
  decltype(ControlState::adcWrapPendingSide)& adcWrapPendingSide;
  decltype(ControlState::adcWrapPendingCount)& adcWrapPendingCount;
  decltype(ControlState::adcRejectedCount)& adcRejectedCount;
  decltype(ControlState::adcBatchCandidate)& adcBatchCandidate;
  decltype(ControlState::adcCandidateAcceptedThisTick)& adcCandidateAcceptedThisTick;
  decltype(ControlState::adcLargeJumpRejectedThisTick)& adcLargeJumpRejectedThisTick;
  decltype(ControlState::adcRecoveryPending)& adcRecoveryPending;
  decltype(ControlState::adcRecoveryCandidate)& adcRecoveryCandidate;
  decltype(ControlState::adcRecoveryDirection)& adcRecoveryDirection;
  decltype(ControlState::adcRecoveryCount)& adcRecoveryCount;
  decltype(ControlState::adcRecoveredCount)& adcRecoveredCount;
  explicit HardwareAccess(Hardware& hardware)
      : hw(hardware),
        pwmReady(hardware.data.pwmReady),
        adc(hardware.data.adc),
        electricalPWM(hardware.data.electricalPWM),
        adcCommand(hardware.data.adcCommand),
        goalADC(hardware.data.goalADC),
        homeLocked(hardware.data.homeLocked),
        homeDesiredAdcSign(hardware.data.homeDesiredAdcSign),
        homeDriveSign(hardware.data.homeDriveSign),
        learnedAdcResponseSign(hardware.data.learnedAdcResponseSign),
        homeDirectionConfirmed(hardware.data.homeDirectionConfirmed),
        directionBrakeTicks(hardware.data.directionBrakeTicks),
        previousADC(hardware.data.previousADC),
        previousCenterError(hardware.data.previousCenterError),
        previousCenterDistance(hardware.data.previousCenterDistance),
        dynamicBrakeLead(hardware.data.dynamicBrakeLead),
        filteredSpeed(hardware.data.filteredSpeed),
        adcFilterReady(hardware.data.adcFilterReady),
        adcLastGood(hardware.data.adcLastGood),
        adcWrapPendingSide(hardware.data.adcWrapPendingSide),
        adcWrapPendingCount(hardware.data.adcWrapPendingCount),
        adcRejectedCount(hardware.data.adcRejectedCount),
        adcBatchCandidate(hardware.data.adcBatchCandidate),
        adcCandidateAcceptedThisTick(hardware.data.adcCandidateAcceptedThisTick),
        adcLargeJumpRejectedThisTick(hardware.data.adcLargeJumpRejectedThisTick),
        adcRecoveryPending(hardware.data.adcRecoveryPending),
        adcRecoveryCandidate(hardware.data.adcRecoveryCandidate),
        adcRecoveryDirection(hardware.data.adcRecoveryDirection),
        adcRecoveryCount(hardware.data.adcRecoveryCount),
        adcRecoveredCount(hardware.data.adcRecoveredCount) {}
  void electric(int i, int u) {
    hw.legs[i].electric(u);
  }
  void driveADC(int i, int u) {
    hw.legs[i].driveADC(u);
  }
  void brakeLeg(int i) {
    hw.legs[i].brake();
  }
  void brakeAllHardware() {
    hw.motor.brakeAllHardware();
  }
  void releaseAllHardware() {
    hw.motor.releaseAllHardware();
  }
  bool sampleAll() {
    return hw.filter.sampleAll();
  }
  void resetAdcFilters() {
    hw.filter.resetAdcFilters();
  }
  static int normalizeADC(int x) {
    return AdcMath::normalizeADC(x);
  }
  static int circularSignedDelta(int x, int y) {
    return AdcMath::circularSignedDelta(x, y);
  }
  static int circularAbsoluteDistance(int x, int y) {
    return AdcMath::circularAbsoluteDistance(x, y);
  }
  int circularCenterError(int i, int x) {
    return circularSignedDelta(CENTER[i], x);
  }
  int chooseNearestAdcSign(int i, int e) {
    if (abs(e) <= START_ACCEPT_DB)
      return 0;
    return abs(e) == ADC_PERIOD / 2 ? HALF_TURN_TIE_SIGN[i] : (e > 0 ? 1 : -1);
  }
  void printPosition(const char* prefix) {
    Console.printf("%s ADC=%d,%d,%d,%d pwm=%d,%d,%d,%d\n", prefix, adc[0], adc[1], adc[2], adc[3],
                   electricalPWM[0], electricalPWM[1], electricalPWM[2], electricalPWM[3]);
  }
};
