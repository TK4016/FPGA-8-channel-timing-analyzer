/*
 * ============================================================
 *  8 通道数字时序分析装置 —— Arduino 交互式外部信号源
 *  （feat/interactive-source-display 分支新增；不动原 arduino_signal_source）
 * ============================================================
 *
 *  在 arduino_signal_source（8 位二进制计数器阶梯）基础上增加：
 *    1) 串口命令行（115200，非阻塞，不打断信号节拍）
 *    2) 预设多种波形模式：counter / walking / lfsr / square
 *    3) 自由设定输出频率：freq <Hz>（自动换算步进）或 step <us>
 *
 *  命令（大小写不敏感）：
 *    help | ?          打印帮助
 *    list | modes      列出可切换的波形模式
 *    mode <name>       切换模式：counter / walking / lfsr / square
 *    freq <hz>         设 CH0 频率；整个阶梯 1:2:4:8:16:32:64:128 等比缩放
 *    step <us>         直接设每步微秒（10 ~ 5000）
 *    status            打印当前配置
 *
 *  接线与电平：与 arduino_signal_source/README.md 完全一致
 *    （8 路电阻分压 + 共地 + J5 15/17/19/21/23/25/27/29）。
 *
 *  频率上限：CH0 < 50 kHz（step >= 10 us），否则 EGO1 100 kHz 采样会混叠。
 */
#include <ctype.h>
#include <string.h>

// ---------------- 可调参数 ----------------
#define BAUD           115200
#define HEARTBEAT_MS   1000
#define STEP_MIN_US    10     // CH0 最高 ~50kHz（EGO1 100kHz 采样奈奎斯特）
#define STEP_MAX_US    5000   // CH0 最低 ~100Hz

// ---------------- 引脚：CH0..CH7 = D2..D9 ----------------
// D2..D7 = PORTD bit2..7，D8..D9 = PORTB bit0..1（避开 D0/D1 串口）

uint16_t step_us = 20;   // 每步微秒（默认 20us -> CH0 ~25kHz）
uint8_t  cur_mode = 0;   // 0 counter / 1 walking / 2 lfsr / 3 square
uint8_t  counter = 0;
uint8_t  walker  = 0x80;
uint8_t  lfsr    = 0x01;
uint8_t  sq      = 0;
uint32_t steps   = 0;
uint32_t hb      = 0;
uint32_t last_ms = 0;
uint16_t tick    = 0;

const char* const MODE_NAMES[] = {"counter", "walking", "lfsr", "square"};

// 串口行缓冲（非阻塞）
char linebuf[32];
uint8_t linepos = 0;

void output8(uint8_t v) {
  PORTD = (PORTD & 0b00000011) | ((v & 0b00111111) << 2); // CH0..CH5 -> D2..D7
  PORTB = (PORTB & 0b11111100) | ((v >> 6) & 0b00000011); // CH6..CH7 -> D8..D9
}

// 8 位最大长度 LFSR，本原多项式 x^8 + x^6 + x^5 + x^4 + 1
uint8_t lfsr_next(uint8_t x) {
  uint8_t fb = ((x >> 7) ^ (x >> 5) ^ (x >> 4) ^ (x >> 3)) & 1;
  x = (uint8_t)((x << 1) | fb);
  return x ? x : 0x01;   // 0 会锁死，兜底拉回 0x01
}

void step_once() {
  switch (cur_mode) {
    case 0: output8(counter); counter++;                    break; // 二进制计数
    case 1: output8(walker);  walker = (walker >> 1) | (walker << 7); break; // 走马灯
    case 2: output8(lfsr);    lfsr = lfsr_next(lfsr);       break; // 伪随机
    default: sq ^= 1;         output8(sq ? 0x01 : 0x00);    break; // 单路 CH0 方波
  }
  steps++;
}

uint32_t ch0_hz() { return 1000000UL / (2UL * (uint32_t)step_us); }

uint16_t clamp_us(uint32_t us) {
  if (us < STEP_MIN_US) us = STEP_MIN_US;
  if (us > STEP_MAX_US) us = STEP_MAX_US;
  return (uint16_t)us;
}

void apply_step(uint16_t us) {
  step_us = us;
  Serial.print(F("ok: mode=")); Serial.print(MODE_NAMES[cur_mode]);
  Serial.print(F("  step=")); Serial.print(step_us);
  Serial.print(F("us  CH0~")); Serial.print(ch0_hz()); Serial.println(F("Hz"));
}

int find_mode(const char* name) {
  for (int i = 0; i < 4; i++) if (!strcmp(name, MODE_NAMES[i])) return i;
  return -1;
}

void print_help() {
  Serial.println(F("--- commands ---"));
  Serial.println(F("help | ?          this help"));
  Serial.println(F("list | modes      list waveform modes"));
  Serial.println(F("mode <name>       counter | walking | lfsr | square"));
  Serial.println(F("freq <hz>         set CH0 frequency (ladder scales 1:2:4:..:128)"));
  Serial.println(F("step <us>         set step time directly (10..5000 us)"));
  Serial.println(F("status            show current config"));
}

void print_modes() {
  Serial.println(F("modes: counter  walking  lfsr  square"));
  Serial.println(F("  counter: 8-bit binary counter (freq ladder 1:2:4:8:16:32:64:128)"));
  Serial.println(F("  walking: walking-1 (0x80->0x40->..->0x01), trigger word must be one-hot"));
  Serial.println(F("  lfsr   : 8-bit pseudo-random (looks like random data on the analyzer)"));
  Serial.println(F("  square : single CH0 square wave, CH1..CH7 low"));
}

void print_status() {
  Serial.print(F("mode=")); Serial.print(MODE_NAMES[cur_mode]);
  Serial.print(F("  step=")); Serial.print(step_us);
  Serial.print(F("us  CH0~")); Serial.print(ch0_hz());
  Serial.println(F("Hz  (ladder 1:2:4:8:16:32:64:128)"));
}

void parse_cmd(char* line) {
  char cmd[16];
  if (sscanf(line, "%15s", cmd) != 1) return;
  for (char* p = cmd; *p; p++) *p = (char)tolower((unsigned char)*p);

  int val = 0;
  if (!strcmp(cmd, "help") || !strcmp(cmd, "?") || !strcmp(cmd, "h")) print_help();
  else if (!strcmp(cmd, "list") || !strcmp(cmd, "modes")) print_modes();
  else if (!strcmp(cmd, "status") || !strcmp(cmd, "s")) print_status();
  else if (!strcmp(cmd, "mode")) {
    char name[16];
    if (sscanf(line, "%*s %15s", name) == 1) {
      int m = find_mode(name);
      if (m >= 0) { cur_mode = (uint8_t)m; apply_step(step_us); }
      else Serial.println(F("ERR: unknown mode (try: list)"));
    } else Serial.println(F("usage: mode <counter|walking|lfsr|square>"));
  }
  else if (!strcmp(cmd, "freq")) {
    if (sscanf(line, "%*s %d", &val) == 1 && val > 0)
      apply_step(clamp_us(1000000UL / (2UL * (uint32_t)val)));
    else Serial.println(F("usage: freq <hz>   e.g. freq 22000"));
  }
  else if (!strcmp(cmd, "step")) {
    if (sscanf(line, "%*s %d", &val) == 1 && val > 0)
      apply_step(clamp_us((uint32_t)val));
    else Serial.println(F("usage: step <us>   (10..5000)"));
  }
  else { Serial.print(F("ERR: unknown cmd '")); Serial.print(cmd); Serial.println(F("'  (try: help)")); }
}

void handle_serial() {
  while (Serial.available()) {
    char c = (char)Serial.read();
    if (c == '\r' || c == '\n') {
      if (linepos > 0) { linebuf[linepos] = 0; parse_cmd(linebuf); linepos = 0; }
    } else if (linepos < sizeof(linebuf) - 1) {
      linebuf[linepos++] = c;
    }
  }
}

void setup() {
  DDRD |= 0b11111100;
  DDRB |= 0b00000011;
  output8(0x00);
  Serial.begin(BAUD);
  delay(200);

  Serial.println(F("=== Arduino Interactive 8ch Signal Generator ==="));
  Serial.println(F("type 'help' for commands; 'list' for modes"));
  print_status();
  last_ms = millis();
}

void loop() {
  handle_serial();     // 非阻塞读串口命令（只在新行结束才解析）
  step_once();         // 推进当前模式并输出
  delayMicroseconds(step_us);

  if (++tick >= 256) {
    tick = 0;
#if HEARTBEAT_MS > 0
    uint32_t now = millis();
    if (now - last_ms >= HEARTBEAT_MS) {
      last_ms = now; hb++;
      Serial.print(F("[alive] t=")); Serial.print(now / 1000);
      Serial.print(F("s  hb=")); Serial.print(hb);
      Serial.print(F("  steps=")); Serial.println(steps);
    }
#endif
  }
}
