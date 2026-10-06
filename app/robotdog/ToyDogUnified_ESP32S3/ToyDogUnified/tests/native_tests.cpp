/** 主机测试：真实调度器+真实滤波/复位服务+原文件参考内核，电机/无线只替换物理接口。 */
#include <cassert>
#include <iostream>
#include <random>
#include "../src/app/ActionManager.h"
#include "../src/services/ResetService.h"
#include "../src/services/InputManager.h"
#include "../src/services/WindowTimer.h"
#include "../src/services/UploadInputGate.h"
#include "reference_kernel.h"
#include "../src/actions/ForwardAction.h"
#include "../src/actions/BackwardAction.h"
#include "../src/actions/TurnLeftAction.h"
#include "../src/actions/TurnRightAction.h"
#include "../src/actions/RollLeftAction.h"
#include "../src/actions/RollRightAction.h"
#include "../src/actions/FrontRollAction.h"
#include "../src/actions/BackRollAction.h"
#include "../src/actions/GreetAction.h"
#include "../src/actions/PeeAction.h"
#include "../src/actions/HandstandAction.h"
#include "../src/actions/FrogJumpAction.h"
struct FakeReset : IResetControl {
  int requests = 0, aborts = 0;
  bool done = false, fault = false;
  ResetOptions last{};
  bool requestReset(ResetOptions o, uint32_t) override {
    ++requests;
    last = o;
    done = false;
    return true;
  }
  void update(uint32_t) override {}
  bool isDone() const override {
    return done;
  }
  bool isFault() const override {
    return fault;
  }
  void abort() override {
    ++aborts;
  }
  const char* phase() override {
    return "FAKE";
  }
};
struct FakeOta : IOtaControl {
  bool off = true, upload = false, expired = false;
  int opens = 0, closes = 0;
  bool isOff() const override {
    return off;
  }
  bool isUploading() const override {
    return upload;
  }
  void close(const char*) override {
    ++closes;
  }
  void open(uint32_t, bool) override {
    ++opens;
    off = false;
  }
  bool takeExpired() override {
    bool e = expired;
    expired = false;
    return e;
  }
};
struct FakeAction : IAction {
  ActionType kind;
  uint8_t v;
  int starts = 0, cancels = 0;
  bool done = false;
  FakeAction(ActionType t, uint8_t version) : kind(t), v(version) {}
  const char* name() const override {
    return "TEST";
  }
  ActionType type() const override {
    return kind;
  }
  uint8_t version() const override {
    return v;
  }
  void begin(uint32_t) override {
    ++starts;
    done = false;
  }
  void update(uint32_t, uint32_t) override {}
  bool isFinished() const override {
    return done;
  }
  void cancel() override {
    ++cancels;
    done = true;
  }
  void printParameters() override {}
  bool validate() override {
    return true;
  }
};
void send(ActionManager& m, ButtonId b) {
  m.handle({b, PressType::Down, testNow, InputOrigin::Ble});
}
void tick(ActionManager& m) {
  testNow += 10;
  m.update(testNow, 10);
}
void ready(ActionManager& m, FakeReset& r) {
  tick(m);
  r.done = true;
  tick(m);
}
void testUploadInput() {
  UploadInputGate g(30);
  assert(!g.blocks(99, 99));
  g.begin(100);
  assert(g.blocks(101, 200));
  g.end(1000);
  assert(g.blocks(900, 1050));
  assert(g.blocks(1001, 1001));
  assert(!g.blocks(1031, 1031));
  assert(!g.blocks(99, 1050));
  g.begin(0xfffffff0);
  g.end(0x20);
  assert(g.blocks(0x10, 0x80));
  assert(!g.blocks(0x80, 0x80));
}
void testWindow() {
  WindowTimer t(300000);
  t.reset(0);
  t.update(0, false, false);
  t.update(10000, true, false);
  assert(t.remaining() == 300000);
  t.update(12000, false, false);
  assert(t.remaining() == 298000);
  t.update(50000, true, false);
  assert(t.remaining() == 298000);
  t.update(52000, true, true);
  assert(t.remaining() == 296000);
  t.update(200000, true, false);
  assert(t.remaining() == 296000);
  t.update(496000, true, false);
  assert(t.expired());
  t.reset(0xfffffff0);
  t.update(0xfffffff0, true, false);
  t.update(0x20, true, false);
  assert(t.remaining() == 300000 - 48);
}
void testQueue() {
  Hardware h;
  h.begin();
  h.allowMotion(true);
  FakeReset r;
  FakeOta o;
  FaultManager f;
  ActionManager m(h, r, o, f);
  FakeAction a(ActionType::Dance, 1), b(ActionType::Dance, 2), c(ActionType::Dance, 3),
      right(ActionType::TurnRight, 1);
  assert(m.registerAction(a) && m.registerAction(b) && m.registerAction(c) &&
         m.registerAction(right));
  assert(!m.registerAction(a));
  m.boot(0, true);
  r.done = true;
  tick(m);
  assert(m.getState() == ManagerState::Idle);
  send(m, ButtonId::DANCE);
  ready(m, r);
  assert(m.activeAction() == &a);
  send(m, ButtonId::DANCE);
  send(m, ButtonId::DANCE);
  assert(m.queuedCount() == 2);
  a.done = true;
  tick(m);
  assert(m.getState() == ManagerState::AfterReset);
  int count = r.requests;
  r.done = true;
  tick(m);
  assert(m.activeAction() == &b && r.requests == count);
  b.done = true;
  tick(m);
  r.done = true;
  tick(m);
  assert(m.activeAction() == &c);
  send(m, ButtonId::DANCE);
  assert(m.queuedCount() == 1);
  send(m, ButtonId::TURN_RIGHT);
  assert(c.cancels == 1 && m.queuedCount() == 0 && m.getState() == ManagerState::WaitRadioOff);
  ready(m, r);
  assert(m.activeAction() == &right);
  send(m, ButtonId::DANCE);
  assert(right.cancels == 1);
  ready(m, r);
  assert(m.activeAction() == &b);  // Dance轮转索引独立，不因异键被重置。
  send(m, ButtonId::RELEASE);
  assert(m.getState() == ManagerState::Released && testPins[19] == LOW);
  int resets = r.requests;
  for (int i = 0; i < 1000; ++i)
    tick(m);
  assert(r.requests == resets && testPins[19] == LOW);
  o.upload = true;
  send(m, ButtonId::FORWARD);
  send(m, ButtonId::RESET);
  assert(m.getState() == ManagerState::Released && r.requests == resets);
  o.upload = false;
  send(m, ButtonId::STOP);
  ready(m, r);
  assert(m.getState() == ManagerState::Idle);
  o.off = false;
  send(m, ButtonId::DANCE);
  tick(m);
  assert(m.getState() == ManagerState::WaitRadioOff && r.requests == resets + 1);
  o.off = true;
  ready(m, r);
  assert(m.activeAction() == &c);
  for (int i = 0; i < 16; ++i) {
    send(m, ButtonId::DANCE);
  }
  assert(m.queuedCount() == 16);
  send(m, ButtonId::DANCE);
  assert(m.queuedCount() == 16);
  send(m, ButtonId::BRAKE);
  assert(m.queuedCount() == 0 && testPins[19] == HIGH);
}
void testRecovery() {
  Hardware h;
  h.begin();
  h.allowMotion(true);
  FakeReset r;
  FakeOta o;
  FaultManager f;
  ActionManager m(h, r, o, f);
  m.boot(testNow, true);
  r.done = true;
  tick(m);
  testNow += 3001;
  m.update(testNow, 10);
  assert(m.getState() == ManagerState::OtaMode);
  int prior = r.requests;
  o.expired = true;
  o.off = true;
  tick(m);
  ready(m, r);
  assert(m.getState() == ManagerState::Idle && r.requests == prior + 1);
  testNow += 3001;
  m.update(testNow, 10);
  assert(m.getState() == ManagerState::OtaMode);
  o.off = true;
  send(m, ButtonId::RESET);
  tick(m);
  r.fault = true;
  tick(m);
  assert(m.getState() == ManagerState::Fault && f.hasFault() && testPins[19] == LOW &&
         o.opens >= 2);
  prior = r.requests;
  o.expired = true;
  o.off = true;
  tick(m);
  assert(r.requests == prior && testPins[19] == LOW);
}
void testInputs() {
  BufferedInput ble(InputOrigin::Ble), serial(InputOrigin::Serial);
  InputManager m;
  m.add(ble);
  m.add(serial);
  int events = 0;
  ble.feed('w', 100);
  ble.feed('w', 110);
  ble.feed('w', 130);
  ble.feed('d', 131);
  m.dispatch([&](const InputEvent&) { ++events; });
  assert(events == 3);
  ble.feed('q', 132);
  ble.feed('q', 133);
  m.dispatch([&](const InputEvent& e) {
    assert(e.button == ButtonId::STOP);
    ++events;
  });
  assert(events == 4);
  ButtonId b;
  assert(decodeButton(0x80 + uint8_t(ButtonId::RELEASE), b) && b == ButtonId::RELEASE);
  assert(!decodeButton(0, b));
}
void testInterlock() {
  Hardware h;
  h.begin();
  h.allowMotion(true);
  WiFi.mode(WIFI_STA);
  auto before = testReads;
  assert(!h.filter.sampleAll() && testReads == before);
  WiFi.mode(WIFI_OFF);
  h.allowMotion(false);
  assert(!h.filter.sampleAll() && testReads == before);
  h.motor.driveADC(0, 200);
  assert(testPWM[4] == 0 && testPWM[5] == 0);
  h.allowMotion(true);
  assert(h.filter.sampleAll() && testReads == before + 64);
  h.data.otaUploading = true;
  h.motor.brakeAllHardware();
  assert(testPins[19] == LOW);
  assert(!h.filter.sampleAll());
  h.data.otaUploading = false;
  testAttach = false;
  Hardware failed;
  assert(!failed.begin());
  failed.allowMotion(true);
  failed.motor.wake();
  assert(testPins[19] == LOW);
  testAttach = true;
}
void testReferenceFilter() {
  Hardware h;
  h.begin();
  h.allowMotion(true);
  std::mt19937 rng(8173);
  Reference::resetAdcFilters();
  h.filter.resetAdcFilters();
  Reference::state = ST_HOMING;
  h.data.state = ST_HOMING;
  for (int i = 0; i < 4; ++i) {
    Reference::homeDirectionConfirmed[i] = h.data.homeDirectionConfirmed[i] = true;
    Reference::learnedAdcResponseSign[i] = h.data.learnedAdcResponseSign[i] = 1;
    Reference::homeDesiredAdcSign[i] = h.data.homeDesiredAdcSign[i] = i % 2 ? 1 : -1;
  }
  for (int n = 0; n < 40000; ++n) {
    int leg = n % 4, candidate = rng() % 4096;
    Reference::filterADCCandidate(leg, candidate);
    h.filter.filterADCCandidate(leg, candidate);
    assert(Reference::adc[leg] == h.data.adc[leg]);
    assert(Reference::adcLastGood[leg] == h.data.adcLastGood[leg]);
    assert(Reference::adcWrapPendingCount[leg] == h.data.adcWrapPendingCount[leg]);
    assert(Reference::adcRecoveryCount[leg] == h.data.adcRecoveryCount[leg]);
    assert(Reference::adcRecoveredCount[leg] == h.data.adcRecoveredCount[leg]);
    assert(Reference::adcRejectedCount[leg] == h.data.adcRejectedCount[leg]);
  }
  int seam[16] = {4095, 0, 1, 4094, 4095, 2, 0, 4093, 4094, 1, 4095, 0, 2, 4094, 4095, 1};
  assert(h.filter.chooseCircularAnchor(seam) == Reference::chooseCircularAnchor(seam));
  h.filter.resetAdcFilters();
  h.filter.filterADCCandidate(0, 4090);
  h.filter.filterADCCandidate(0, 10);
  assert(h.data.adc[0] == 4090);
  h.filter.filterADCCandidate(0, 12);
  assert(h.data.adc[0] == 12);
  h.data.state = ST_ACTION;
  h.filter.resetAdcFilters();
  h.filter.filterADCCandidate(0, 1000);
  h.filter.filterADCCandidate(0, 1400);
  assert(h.data.adc[0] == 1000);
  h.filter.filterADCCandidate(0, 1450);
  assert(h.data.adc[0] == 1450 && h.data.adcRecoveredCount[0] == 1);
}
struct ResetKernelProbe {
  static void step(ResetService& r, int leg) {
    r.controlHomeLeg(leg);
  }
};
void testHomeKernel() {
  Hardware h;
  h.begin();
  h.allowMotion(true);
  ResetService reset(h);
  std::mt19937 rng(50991);
  Reference::pwmReady = true;
  for (int n = 0; n < 20000; ++n) {
    int i = n % 4;
#define COPY(field, value) Reference::field[i] = h.data.field[i] = (value)
    COPY(adc, int(rng() % 4096));
    COPY(homeLocked, false);
    COPY(homeDesiredAdcSign, int(rng() % 3) - 1);
    COPY(homeDriveSign, int(rng() % 3) - 1);
    COPY(learnedAdcResponseSign, int(rng() % 3) - 1);
    COPY(homeDirectionConfirmed, bool(rng() % 2));
    COPY(directionBrakeTicks, rng() % 2);
    COPY(previousADC, int(rng() % 4096));
    COPY(previousCenterError, int(rng() % 4096) - 2048);
    COPY(previousCenterDistance, int(rng() % 2048));
    COPY(filteredSpeed, float(rng() % 180));
    COPY(adcBatchCandidate, int(rng() % 4096));
    COPY(adcLastGood, int(rng() % 4096));
    COPY(adcCandidateAcceptedThisTick, bool(rng() % 2));
    COPY(adcLargeJumpRejectedThisTick, bool(rng() % 2));
    COPY(adcCommand, 0);
    COPY(electricalPWM, 0);
    COPY(adcRecoveryCount, 0);
    COPY(adcRecoveryDirection, 0);
    COPY(adcRecoveryPending, false);
#undef COPY
    ResetKernelProbe::step(reset, i);
    Reference::controlHomeLeg(i);
#define EQUAL(field) assert(Reference::field[i] == h.data.field[i])
    EQUAL(homeLocked);
    EQUAL(homeDirectionConfirmed);
    EQUAL(homeDriveSign);
    EQUAL(learnedAdcResponseSign);
    EQUAL(directionBrakeTicks);
    EQUAL(dynamicBrakeLead);
    EQUAL(filteredSpeed);
    EQUAL(electricalPWM);
    EQUAL(adcCommand);
    EQUAL(previousADC);
    EQUAL(previousCenterError);
    EQUAL(previousCenterDistance);
    EQUAL(adc);
#undef EQUAL
  }
}
void testReset() {
  WiFi.mode(WIFI_OFF);
  Hardware h;
  h.begin();
  h.allowMotion(true);
  ResetService r(h);
  assert(r.valid());
  testNow = 0;
  assert(r.requestReset({ResetReason::Boot, false, true}, testNow));
  r.update(999);
  assert(!r.isDone() && testPins[19] == LOW);
  testNow = 1000;
  r.update(testNow);
  assert(testPins[19] == HIGH);
  testNow = 1010;
  h.filter.sampleAll();
  r.update(testNow);
  assert(h.data.state == ST_FINAL_BRAKE);
  testNow = 1159;
  r.update(testNow);
  assert(!r.isDone());
  testNow = 1160;
  r.update(testNow);
  assert(r.isDone());
  r.abort();
  assert(h.data.state == ST_MANUAL_BRAKE);
  testNow = 1200;
  assert(r.requestReset({ResetReason::User, true, false}, testNow));
  r.update(testNow);
  testNow += 10;
  h.filter.sampleAll();
  r.update(testNow);
  testNow += 150;
  r.update(testNow);
  assert(r.isDone() && testPins[19] == LOW);
  r.update(testNow + 10);
  assert(testPins[19] == LOW);
  testNow = 2000;
  assert(r.requestReset({ResetReason::BeforeAction, true, true}, testNow));
  r.update(testNow);
  testNow += 10;
  h.filter.sampleAll();
  r.update(testNow);
  assert(h.data.state == ST_FINAL_BRAKE);
  testNow += 150;
  r.update(testNow);
  assert(r.isDone());
  for (int i = 0; i < 4; ++i) {
    testAnalog[i] = BoardConfig::CENTER[i] - 600;
  }
  testNow = 3000;
  assert(r.requestReset({ResetReason::User, true, true}, testNow));
  r.update(testNow);
  testNow += 10;
  r.update(testNow);
  testNow += 5001;
  r.update(testNow);
  assert(r.isFault() && testPins[19] == LOW);
  for (int i = 0; i < 4; ++i)
    testAnalog[i] = BoardConfig::CENTER[i];
}
struct DirectionProbe : ActionSupport {
  DirectionProbe(Hardware& h, bool old) : ActionSupport(h, old) {}
  const char* name() const override {
    return "probe";
  }
  ActionType type() const override {
    return ActionType::Reset;
  }
  uint8_t version() const override {
    return 1;
  }
  void begin(uint32_t) override {}
  void update(uint32_t, uint32_t) override {}
  void printParameters() override {}
  bool validate() override {
    return true;
  }
  void command(int i, int u) {
    driveADC(i, u);
  }
};
void testDirections() {
  Hardware h;
  h.begin();
  h.allowMotion(true);
  DirectionProbe old(h, true), latest(h, false);
  for (int i = 0; i < 4; ++i)
    for (int u : {-255, -120, 0, 120, 255}) {
      old.command(i, u);
      assert(h.data.electricalPWM[i] == u * (-1) * (-1));
      latest.command(i, u);
      assert(h.data.electricalPWM[i] == u * BoardConfig::SGN[i] * BoardConfig::motorDir[i]);
    }
}
void testActions() {
  Hardware h;
  h.begin();
  h.allowMotion(true);
  ForwardAction forward(h);
  assert(forward.validate());
  forward.begin(0);
  forward.update(10, 10);
  forward.cancel();
  assert(forward.isFinished());
  BackwardAction backward(h);
  assert(backward.validate());
  backward.begin(0);
  backward.update(10, 10);
  backward.cancel();
  assert(backward.isFinished());
  TurnLeftAction turnleft(h);
  assert(turnleft.validate());
  turnleft.begin(0);
  turnleft.update(10, 10);
  turnleft.cancel();
  assert(turnleft.isFinished());
  TurnRightAction turnright(h);
  assert(turnright.validate());
  turnright.begin(0);
  turnright.update(10, 10);
  turnright.cancel();
  assert(turnright.isFinished());
  RollLeftAction rollleft(h);
  assert(rollleft.validate());
  rollleft.begin(0);
  rollleft.update(10, 10);
  rollleft.cancel();
  assert(rollleft.isFinished());
  RollRightAction rollright(h);
  assert(rollright.validate());
  rollright.begin(0);
  rollright.update(10, 10);
  rollright.cancel();
  assert(rollright.isFinished());
  FrontRollAction frontroll(h);
  assert(frontroll.validate());
  frontroll.begin(0);
  frontroll.update(10, 10);
  frontroll.cancel();
  assert(frontroll.isFinished());
  BackRollAction backroll(h);
  assert(backroll.validate());
  backroll.begin(0);
  backroll.update(10, 10);
  backroll.cancel();
  assert(backroll.isFinished());
  GreetAction greet(h);
  assert(greet.validate());
  greet.begin(0);
  greet.update(10, 10);
  greet.cancel();
  assert(greet.isFinished());
  PeeAction pee(h);
  assert(pee.validate());
  pee.begin(0);
  pee.update(10, 10);
  pee.cancel();
  assert(pee.isFinished());
  HandstandAction handstand(h);
  assert(handstand.validate());
  handstand.begin(0);
  handstand.update(10, 10);
  handstand.cancel();
  assert(handstand.isFinished());
  FrogJumpAction frogjump(h);
  assert(frogjump.validate());
  frogjump.begin(0);
  frogjump.update(10, 10);
  frogjump.cancel();
  assert(frogjump.isFinished());
}
int main() {
  testUploadInput();
  testRecovery();
  testWindow();
  testQueue();
  testInputs();
  testInterlock();
  testReferenceFilter();
  testHomeKernel();
  testReset();
  testDirections();
  testActions();
  std::cout << "PASS: window, queue/version/interrupt, input/debounce, radio/PWM gate, 40000 "
               "reference filter candidates, 20000 reference homing cases, reset timing/timeout, "
               "electrical direction, 12 action validate/cancel\n";
}
