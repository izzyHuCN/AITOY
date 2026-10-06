/** 原复位源码的独立参考内核，仅用于主机差分回归，不参与固件编译。 */
#pragma once
#include <limits.h>
namespace Reference {
using ::ResetState;
const uint8_t M[4][2] = {{4, 5}, {6, 7}, {15, 16}, {17, 18}};
const uint8_t POT[4] = {14, 13, 12, 11};
const uint8_t SLEEP_PIN = 19;
const int CENTER[4] = {1881, 2763, 2510, 3050};
const int SGN[4] = {-1, -1, -1, -1};
const int motorDir[4] = {+1, -1, +1, -1};
const int ADC_PERIOD = 4096;
const int ADC_SAMPLE_COUNT = 16;
const int ADC_TRIM_COUNT = 2;
const int ADC_SEAM_LOW = 450;
const int ADC_SEAM_HIGH = 3645;
const int ADC_MAX_NORMAL_STEP = 300;
const int ADC_MAX_WRAP_STEP = 1000;
const uint8_t ADC_WRAP_CONFIRM_COUNT = 2;
const int ADC_RECOVERY_MAX_FROM_LAST = 1200;
const int ADC_RECOVERY_MAX_STEP = 700;
const uint8_t ADC_RECOVERY_CONFIRM_COUNT = 2;
const int RAW_CENTER_ARM_DISTANCE = 800;
const int RAW_CENTER_CAPTURE_WINDOW = 120;
const int HALF_TURN_TIE_SIGN[4] = {+1, +1, +1, +1};
const int FAST_PWM[4] = {255, 255, 255, 255};
const int NEAR_PWM[4] = {200, 200, 200, 200};
const int NEAR_ZONE[4] = {300, 300, 300, 300};
const int BASE_BRAKE_LEAD[4] = {40, 40, 40, 40};
const float SPEED_BRAKE_GAIN[4] = {2.50f, 2.50f, 2.50f, 2.50f};
const int MIN_BRAKE_LEAD = 90;
const int MAX_BRAKE_LEAD = 230;
const int START_ACCEPT_DB = 40;
const int DIRECTION_CONFIRM_MIN_DELTA = 10;
const uint8_t DIRECTION_REVERSE_BRAKE_TICKS = 1;
const float SPEED_FILTER_ALPHA = 0.35f;
const int MAX_VALID_PROGRESS_PER_TICK = 180;
const int CENTER_CROSS_MAX_SPAN = 1600;
const int CENTER_APPROACH_TOLERANCE = 8;
const uint32_t POWER_ON_WAIT_MS = 1000;
const uint32_t FINAL_BRAKE_HOLD_MS = 150;
const uint32_t HOME_MAX_MS = 5000;
const uint32_t TICK_MS = 10;
const bool AUTO_HOME_ON_BOOT = true;
const int MAX_PWM = 255;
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
int normalizeADC(int value) {
  value %= ADC_PERIOD;
  if (value < 0)
    value += ADC_PERIOD;
  return value;
}
int circularSignedDelta(int current, int previous) {
  int delta = current - previous;
  if (delta > ADC_PERIOD / 2)
    delta -= ADC_PERIOD;
  if (delta < -ADC_PERIOD / 2)
    delta += ADC_PERIOD;
  return delta;
}
int circularAbsoluteDistance(int a, int b) {
  return abs(circularSignedDelta(a, b));
}
int chooseCircularAnchor(const int raw[ADC_SAMPLE_COUNT]) {
  int bestAnchor = raw[0];
  int bestScore = INT_MAX;

  for (int candidate = 0; candidate < ADC_SAMPLE_COUNT; candidate++) {
    int score = 0;
    for (int k = 0; k < ADC_SAMPLE_COUNT; k++) {
      score += circularAbsoluteDistance(raw[candidate], raw[k]);
    }
    if (score < bestScore) {
      bestScore = score;
      bestAnchor = raw[candidate];
    }
  }
  return bestAnchor;
}
void resetAdcFilters() {
  for (int i = 0; i < 4; i++) {
    adcFilterReady[i] = false;
    adcLastGood[i] = 0;
    adcWrapPendingSide[i] = 0;
    adcWrapPendingCount[i] = 0;
    adcRejectedCount[i] = 0;
    adcBatchCandidate[i] = 0;
    adcCandidateAcceptedThisTick[i] = false;
    adcLargeJumpRejectedThisTick[i] = false;
    adcRecoveryPending[i] = false;
    adcRecoveryCandidate[i] = 0;
    adcRecoveryDirection[i] = 0;
    adcRecoveryCount[i] = 0;
    adcRecoveredCount[i] = 0;
  }
}
void acceptFilteredADC(int i, int candidate) {
  candidate = normalizeADC(candidate);
  adcLastGood[i] = candidate;
  adc[i] = candidate;
  adcFilterReady[i] = true;
  adcWrapPendingSide[i] = 0;
  adcWrapPendingCount[i] = 0;
  adcCandidateAcceptedThisTick[i] = true;
  adcRecoveryPending[i] = false;
  adcRecoveryDirection[i] = 0;
  adcRecoveryCount[i] = 0;
}
void rejectFilteredADC(int i) {
  adc[i] = adcLastGood[i];
  adcRejectedCount[i]++;
}
void filterADCCandidate(int i, int candidate) {
  candidate = normalizeADC(candidate);

  if (!adcFilterReady[i]) {
    acceptFilteredADC(i, candidate);
    return;
  }

  int previous = adcLastGood[i];
  int delta = circularSignedDelta(candidate, previous);
  int deltaAbs = abs(delta);

  bool highToLow = previous >= ADC_SEAM_HIGH && candidate <= ADC_SEAM_LOW;
  bool lowToHigh = previous <= ADC_SEAM_LOW && candidate >= ADC_SEAM_HIGH;
  bool crossing = highToLow || lowToHigh;

  if (crossing) {
    adcRecoveryPending[i] = false;
    adcRecoveryDirection[i] = 0;
    adcRecoveryCount[i] = 0;

    int8_t side = highToLow ? +1 : -1;

    if (deltaAbs > ADC_MAX_WRAP_STEP) {
      adcWrapPendingSide[i] = 0;
      adcWrapPendingCount[i] = 0;
      rejectFilteredADC(i);
      return;
    }

    if (adcWrapPendingSide[i] == side) {
      if (adcWrapPendingCount[i] < 255)
        adcWrapPendingCount[i]++;
    } else {
      adcWrapPendingSide[i] = side;
      adcWrapPendingCount[i] = 1;
    }

    if (adcWrapPendingCount[i] < ADC_WRAP_CONFIRM_COUNT) {
      rejectFilteredADC(i);
      return;
    }

    acceptFilteredADC(i, candidate);
    return;
  }

  adcWrapPendingSide[i] = 0;
  adcWrapPendingCount[i] = 0;

  if (deltaAbs > ADC_MAX_NORMAL_STEP) {
    adcLargeJumpRejectedThisTick[i] = true;

    if (deltaAbs > ADC_RECOVERY_MAX_FROM_LAST) {
      adcRecoveryPending[i] = false;
      adcRecoveryDirection[i] = 0;
      adcRecoveryCount[i] = 0;
      rejectFilteredADC(i);
      return;
    }

    if (state == ST_HOMING && !homeDirectionConfirmed[i]) {
      adcRecoveryPending[i] = false;
      adcRecoveryDirection[i] = 0;
      adcRecoveryCount[i] = 0;
      rejectFilteredADC(i);
      return;
    }

    int8_t candidateDirection = delta > 0 ? +1 : -1;

    int expectedAdcDirection = 0;
    if (state == ST_HOMING && !homeLocked[i] && homeDirectionConfirmed[i] &&
        learnedAdcResponseSign[i] != 0) {
      expectedAdcDirection = homeDesiredAdcSign[i];
    }
    if (expectedAdcDirection != 0 && candidateDirection != expectedAdcDirection) {
      adcRecoveryPending[i] = false;
      adcRecoveryDirection[i] = 0;
      adcRecoveryCount[i] = 0;
      rejectFilteredADC(i);
      return;
    }

    if (adcRecoveryPending[i]) {
      int continuation = circularSignedDelta(candidate, adcRecoveryCandidate[i]);
      int continuationAbs = abs(continuation);
      bool sameDirection = continuation == 0 || (continuation > 0 && adcRecoveryDirection[i] > 0) ||
                           (continuation < 0 && adcRecoveryDirection[i] < 0);
      bool plausibleStep = continuationAbs <= ADC_RECOVERY_MAX_STEP;

      if (sameDirection && plausibleStep) {
        adcRecoveryCandidate[i] = candidate;
        if (adcRecoveryCount[i] < 255)
          adcRecoveryCount[i]++;

        if (adcRecoveryCount[i] >= ADC_RECOVERY_CONFIRM_COUNT) {
          adcRecoveredCount[i]++;
          acceptFilteredADC(i, candidate);
          return;
        }

        rejectFilteredADC(i);
        return;
      }
    }

    adcRecoveryPending[i] = true;
    adcRecoveryCandidate[i] = candidate;
    adcRecoveryDirection[i] = candidateDirection;
    adcRecoveryCount[i] = 1;
    rejectFilteredADC(i);
    return;
  }

  acceptFilteredADC(i, candidate);
}
int circularCenterError(int i, int value) {
  return circularSignedDelta(CENTER[i], value);
}
int chooseNearestAdcSign(int i, int centerError) {
  int distance = abs(centerError);
  if (distance <= START_ACCEPT_DB)
    return 0;
  if (distance == ADC_PERIOD / 2)
    return HALF_TURN_TIE_SIGN[i];
  return centerError > 0 ? +1 : -1;
}
void clearHomeControllers() {
  for (int i = 0; i < 4; i++) {
    goalADC[i] = CENTER[i];
    homeLocked[i] = false;
    adcCommand[i] = 0;
    previousADC[i] = adc[i];
    previousCenterError[i] = circularCenterError(i, adc[i]);
    previousCenterDistance[i] = abs(previousCenterError[i]);
    homeDesiredAdcSign[i] = chooseNearestAdcSign(i, previousCenterError[i]);

    if (homeDesiredAdcSign[i] == 0) {
      homeDriveSign[i] = 0;
      homeDirectionConfirmed[i] = true;
    } else if (learnedAdcResponseSign[i] != 0) {
      homeDriveSign[i] = homeDesiredAdcSign[i] * learnedAdcResponseSign[i];
      homeDirectionConfirmed[i] = true;
    } else {
      homeDriveSign[i] = homeDesiredAdcSign[i];
      homeDirectionConfirmed[i] = false;
    }

    directionBrakeTicks[i] = 0;
    dynamicBrakeLead[i] = BASE_BRAKE_LEAD[i];
    filteredSpeed[i] = 0.0f;
  }
}
bool configurationValid() {
  for (int i = 0; i < 4; i++) {
    if (CENTER[i] < 0 || CENTER[i] >= ADC_PERIOD)
      return false;
    if (HALF_TURN_TIE_SIGN[i] != 1 && HALF_TURN_TIE_SIGN[i] != -1)
      return false;
    if (FAST_PWM[i] <= 0 || FAST_PWM[i] > MAX_PWM)
      return false;
    if (NEAR_PWM[i] <= 0 || NEAR_PWM[i] > FAST_PWM[i])
      return false;
    if (NEAR_ZONE[i] <= MAX_BRAKE_LEAD || NEAR_ZONE[i] >= ADC_PERIOD / 2)
      return false;
    if (BASE_BRAKE_LEAD[i] < 0 || SPEED_BRAKE_GAIN[i] < 0.0f)
      return false;
  }
  return START_ACCEPT_DB >= 0 && MIN_BRAKE_LEAD > START_ACCEPT_DB &&
         MIN_BRAKE_LEAD <= MAX_BRAKE_LEAD && DIRECTION_CONFIRM_MIN_DELTA > 0 &&
         ADC_RECOVERY_MAX_FROM_LAST > ADC_MAX_NORMAL_STEP &&
         ADC_RECOVERY_MAX_FROM_LAST < ADC_PERIOD / 2 &&
         ADC_RECOVERY_MAX_STEP >= ADC_MAX_NORMAL_STEP && ADC_RECOVERY_CONFIRM_COUNT >= 2 &&
         RAW_CENTER_CAPTURE_WINDOW > START_ACCEPT_DB &&
         RAW_CENTER_ARM_DISTANCE > RAW_CENTER_CAPTURE_WINDOW &&
         RAW_CENTER_ARM_DISTANCE < ADC_PERIOD / 2 && ADC_SAMPLE_COUNT > 2 * ADC_TRIM_COUNT &&
         ADC_SEAM_LOW > 0 && ADC_SEAM_HIGH < ADC_PERIOD && ADC_SEAM_LOW < ADC_SEAM_HIGH &&
         ADC_MAX_NORMAL_STEP > 0 && ADC_MAX_WRAP_STEP >= ADC_MAX_NORMAL_STEP &&
         ADC_WRAP_CONFIRM_COUNT > 0 && CENTER_CROSS_MAX_SPAN > ADC_RECOVERY_MAX_FROM_LAST &&
         CENTER_CROSS_MAX_SPAN < ADC_PERIOD;
}
void electric(int i, int u) {
  u = constrain(u, -MAX_PWM, MAX_PWM);

  if (u > 0) {
    ledcWrite(M[i][1], 0);
    ledcWrite(M[i][0], u);
  } else if (u < 0) {
    ledcWrite(M[i][0], 0);
    ledcWrite(M[i][1], -u);
  } else {
    ledcWrite(M[i][0], 0);
    ledcWrite(M[i][1], 0);
  }

  electricalPWM[i] = u;
}
void driveADC(int i, int u) {
  electric(i, u * SGN[i] * motorDir[i]);
}
void brakeLeg(int i) {
  ledcWrite(M[i][0], 255);
  ledcWrite(M[i][1], 255);
  adcCommand[i] = 0;
  electricalPWM[i] = 0;
}
void brakeAllHardware() {
  digitalWrite(SLEEP_PIN, HIGH);
  for (int i = 0; i < 4; i++)
    brakeLeg(i);
}
void releaseAllHardware() {
  if (pwmReady) {
    for (int i = 0; i < 4; i++) {
      electric(i, 0);
      adcCommand[i] = 0;
    }
  }
  digitalWrite(SLEEP_PIN, LOW);
}
void lockHomeLeg(int i, int centerError, const char* reason) {
  homeLocked[i] = true;
  brakeLeg(i);
  Serial.printf(
      "HOME lock leg=%d reason=%s adc=%d center=%d centerErr=%d distance=%d adcSign=%d "
      "driveSign=%d response=%d speed=%.1f lead=%d\n",
      i, reason, adc[i], CENTER[i], centerError, abs(centerError), homeDesiredAdcSign[i],
      homeDriveSign[i], learnedAdcResponseSign[i], filteredSpeed[i], dynamicBrakeLead[i]);
}
void controlHomeLeg(int i) {
  if (homeLocked[i]) {
    brakeLeg(i);
    return;
  }

  int centerError = circularCenterError(i, adc[i]);
  int centerDistance = abs(centerError);
  int delta = circularSignedDelta(adc[i], previousADC[i]);

  int movement = constrain(abs(delta), 0, MAX_VALID_PROGRESS_PER_TICK);
  filteredSpeed[i] =
      (1.0f - SPEED_FILTER_ALPHA) * filteredSpeed[i] + SPEED_FILTER_ALPHA * (float)movement;

  int calculatedLead = BASE_BRAKE_LEAD[i] + (int)(SPEED_BRAKE_GAIN[i] * filteredSpeed[i] + 0.5f);
  dynamicBrakeLead[i] = constrain(calculatedLead, MIN_BRAKE_LEAD, MAX_BRAKE_LEAD);

  bool directionConsistentCross = (previousCenterError[i] > 0 && centerError <= 0 && delta > 0) ||
                                  (previousCenterError[i] < 0 && centerError >= 0 && delta < 0);
  int crossSpan = abs(previousCenterError[i]) + centerDistance;
  bool crossedCenter =
      directionConsistentCross && crossSpan <= CENTER_CROSS_MAX_SPAN && filteredSpeed[i] >= 1.0f;

  bool approachingCenter = centerDistance <= previousCenterDistance[i] + CENTER_APPROACH_TOLERANCE;

  int rawCenterDistance = circularAbsoluteDistance(adcBatchCandidate[i], CENTER[i]);
  int rawFromLastGood = abs(circularSignedDelta(adcBatchCandidate[i], adcLastGood[i]));
  bool rawCenterCapture = !adcCandidateAcceptedThisTick[i] && adcLargeJumpRejectedThisTick[i] &&
                          previousCenterDistance[i] <= RAW_CENTER_ARM_DISTANCE &&
                          rawCenterDistance <= RAW_CENTER_CAPTURE_WINDOW &&
                          rawFromLastGood <= ADC_RECOVERY_MAX_FROM_LAST;

  if (homeDesiredAdcSign[i] == 0) {
    lockHomeLeg(i, centerError, "start-deadband");
  } else if (crossedCenter) {
    lockHomeLeg(i, centerError, "crossed-either-direction");
  } else if (centerDistance <= START_ACCEPT_DB) {
    lockHomeLeg(i, centerError, "at-center");
  } else if (rawCenterCapture) {
    acceptFilteredADC(i, adcBatchCandidate[i]);
    centerError = circularCenterError(i, adc[i]);
    centerDistance = abs(centerError);
    lockHomeLeg(i, centerError, "raw-center-capture");
  } else if (directionBrakeTicks[i] > 0) {
    brakeLeg(i);
    directionBrakeTicks[i]--;
  } else if (!homeDirectionConfirmed[i] && abs(delta) >= DIRECTION_CONFIRM_MIN_DELTA) {
    int observedAdcSign = delta > 0 ? +1 : -1;
    learnedAdcResponseSign[i] = observedAdcSign * homeDriveSign[i];
    int correctedDriveSign = homeDesiredAdcSign[i] * learnedAdcResponseSign[i];
    homeDirectionConfirmed[i] = true;

    if (correctedDriveSign != homeDriveSign[i]) {
      int oldDriveSign = homeDriveSign[i];
      homeDriveSign[i] = correctedDriveSign;
      directionBrakeTicks[i] = DIRECTION_REVERSE_BRAKE_TICKS;
      brakeLeg(i);
      Serial.printf(
          "HOME direction corrected leg=%d adcDelta=%d desiredAdcSign=%d oldDrive=%d newDrive=%d "
          "response=%d\n",
          i, delta, homeDesiredAdcSign[i], oldDriveSign, homeDriveSign[i],
          learnedAdcResponseSign[i]);
    } else {
      Serial.printf(
          "HOME direction confirmed leg=%d adcDelta=%d desiredAdcSign=%d driveSign=%d "
          "response=%d\n",
          i, delta, homeDesiredAdcSign[i], homeDriveSign[i], learnedAdcResponseSign[i]);
    }
  } else if (filteredSpeed[i] >= 1.0f && approachingCenter &&
             centerDistance <= dynamicBrakeLead[i]) {
    lockHomeLeg(i, centerError, "dynamic-brake");
  } else {
    int pwm = centerDistance > NEAR_ZONE[i] ? FAST_PWM[i] : NEAR_PWM[i];
    int command = homeDriveSign[i] * pwm;
    adcCommand[i] = command;
    driveADC(i, command);
  }

  previousADC[i] = adc[i];
  previousCenterError[i] = centerError;
  previousCenterDistance[i] = centerDistance;
}
bool allHomeLocked() {
  for (int i = 0; i < 4; i++) {
    if (!homeLocked[i])
      return false;
  }
  return true;
}
}  // namespace Reference
