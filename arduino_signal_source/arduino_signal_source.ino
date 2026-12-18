/*
 * ============================================================
 *  8 通道数字时序分析装置 —— Arduino Uno R3 外部信号源
 *  （对应题目第一问：外部 8 路数字信号接入 EGO1 扩展 IO）
 * ============================================================
 *
 *  功能：在 Arduino 的 8 个引脚上输出 8 路数字方波，给 EGO1 的
 *        J5 扩展口当"外部待测信号"。8 路是一个 8 位二进制计数器的
 *        各位，所以频率严格成 1:2:4:8:16:32:64:128 的阶梯关系：
 *
 *            CH0 最快（计数器最低位，每步翻转一次）
 *            CH1 次之（每 2 步翻转一次）
 *            CH2 每 4 步，…… CH7 最慢（每 128 步翻转一次）
 *
 *  为什么选计数器而不是走马灯（walking-1）：
 *    计数器会依次经过 0x00~0xFF 全部 256 个值，所以不管你用拨码
 *    把触发字 TW 设成什么（0x00~0xFF 任意值），都能触发捕获；
 *    而走马灯只会出现 8 个 one-hot 值（0x80/0x40/.../0x01），
 *    触发字必须拨成 one-hot 才能触发，演示起来门槛更高。
 *
 *  串口输出（本版新增）：
 *    上电打一条"启动横幅"（配置摘要），之后每秒打一行心跳
 *    [alive] t=..s  hb=..  cycles=..   （hb 递增、cycles 每秒 +~176，证明方波在跑）
 *    串口监视器请选 115200 baud。
 *    ⚠ 看到横幅 = 跑的是"信号源"；看不到横幅 = 还在跑自检(/pin_check) 程序。
 *    心跳只是把字符串塞进 64 字节发送缓冲（后台中断真正发送），
 *    对 45kHz 的信号节拍几乎没有影响；介意的话把 HEARTBEAT_MS 设 0。
 *
 *  接线（重要，见同目录 README.md）：
 *     - 8 路输出用数字引脚 D2 ~ D9（8 根连续排针，CH0=D2 ... CH7=D9）。
 *     - Arduino 输出是 5V，EGO1 的 J5 只接受 3.3V，直接连会烧 IO！
 *       每路都要加一个电阻分压（R2 ≈ 2 × R1，R1 ≥ 1kΩ），把 5V 降到约 3.3V。
 *     - 两块板必须共地（Arduino GND <-> EGO1 GND）。
 *
 *  使用：
 *     1. 用 Arduino IDE 打开本文件，选"Arduino Uno"，上传。
 *     2. 打开串口监视器（115200），能看到启动横幅和每秒心跳。
 *     3. 接好 8 路分压 + 共地 + J5（引脚对照见 README）。
 *     4. EGO1 上把信号源切到"外部输入"，拨好触发字，复位即可看到 8 行波形。
 */

// ------------------------------------------------------------------
// 可调参数
// ------------------------------------------------------------------
#define STEP_US      20       // 计数器每步停留（微秒）
                              //   调小 -> 波形更快更密（CH0 别快过 ~40kHz）
                              //   调大 -> 波形更慢更疏
#define BAUD         115200   // 串口波特率（串口监视器选一样）
#define HEARTBEAT_MS 1000     // 心跳间隔（毫秒）；设 0 可关闭心跳

// ------------------------------------------------------------------
// 引脚映射：CH0..CH7 -> Arduino 数字脚 D2..D9
//   D2,D3,D4,D5,D6,D7 属于 PORTD 的 bit2..bit7
//   D8,D9              属于 PORTB 的 bit0..bit1
// 这样 8 路正好是 8 根连续排针，而且避开了 D0(RX)/D1(TX)，串口不受影响。
// ------------------------------------------------------------------

uint8_t  counter    = 0;   // 8 位计数器，0~255 循环
uint32_t cycles     = 0;   // 计数器完整循环次数（每 256 步 +1）
uint32_t hb         = 0;   // 心跳序号
uint32_t last_print = 0;   // 上次心跳时间
uint16_t tick       = 0;   // 分频计数，用来减少 millis() 调用频率

// 把 8 位值写到 D2..D9 上（直接操作端口寄存器，比 digitalWrite 快得多，
// 8 路几乎同时变化，时序才干净）
void output8(uint8_t v) {
  PORTD = (PORTD & 0b00000011) | ((v & 0b00111111) << 2); // CH0..CH5 -> D2..D7
  PORTB = (PORTB & 0b11111100) | ((v >> 6) & 0b00000011); // CH6..CH7 -> D8..D9
}

// ---------- 串口辅助：打印两位十六进制 / 8 位二进制 ----------
void print_hex2(uint8_t v) {
  Serial.print('0');
  Serial.print('x');
  if (v < 0x10) Serial.print('0');
  Serial.print(v, HEX);
}

void print_bits8(uint8_t v) {
  for (int i = 7; i >= 0; i--) {
    Serial.print((v >> i) & 1);
  }
}

void setup() {
  DDRD |= 0b11111100;  // D2..D7 设为输出（保留 D0/D1 给串口）
  DDRB |= 0b00000011;  // D8..D9 设为输出
  output8(0x00);       // 上电先输出全 0，避免初始毛刺

  Serial.begin(BAUD);
  delay(200);          // 等串口稳定

  // ---------- 启动横幅（一次性） ----------
  Serial.println();
  Serial.println(F("=== Arduino 8ch Signal Generator ==="));
  Serial.println(F("mode    : 8-bit binary counter (freq ladder 1:2:4:8:16:32:64:128)"));
  Serial.print  (F("step    : "));
  Serial.print  (STEP_US);
  Serial.println(F(" us  (~45kHz counter, CH0 ~22kHz)"));
  Serial.println(F("pins    : CH0..CH7 = D2..D9"));
  Serial.println(F("trigger : any 8-bit word 0x00..0xFF (counter visits all values)"));
  Serial.print  (F("uart    : "));
  Serial.print  (BAUD);
  Serial.println(F(" baud"));
  Serial.println(F("NOTE    : seeing this banner = GENERATOR is running (not the self-test)."));
  Serial.println(F("hb/cycles: heartbeat no. / full 256-step revolutions (~176/s) -> both keep increasing"));
  Serial.println();

  last_print = millis();
}

void loop() {
  output8(counter);             // 把当前计数值打到 8 路引脚
  counter++;                    // 递增（加到 255 后自动回 0，256 步一循环）
  if (counter == 0) cycles++;   // 从 255 回到 0 = 走完一个完整周期

  // 每 256 步查一次时间（避免每次循环都调 millis() 影响信号节拍）
  if (++tick >= 256) {
    tick = 0;
#if HEARTBEAT_MS > 0
    uint32_t now = millis();
    if (now - last_print >= HEARTBEAT_MS) {
      last_print = now;
      hb++;
      Serial.print(F("[alive] t="));
      Serial.print(now / 1000);
      Serial.print(F("s  hb="));
      Serial.print(hb);
      Serial.print(F("  cycles="));
      Serial.print(cycles);
      Serial.println();
    }
#endif
  }

  delayMicroseconds(STEP_US);   // 每步停留 STEP_US 微秒
}

/* ==================================================================
 * 扩展（需要时再打开，把上面 loop 里的对应行换掉即可）：
 *
 * 1) 走马灯模式（严格对应题目"循环移位"字面）：
 *      static uint8_t w = 0x80;
 *      output8(w);
 *      w = (w >> 1) | (w << 7);   // 循环右移：0x80->0x40->...->0x01->0x80
 *      delayMicroseconds(STEP_US);
 *    注意：这种模式触发字必须拨 one-hot（0x80/0x40/0x20/0x10/0x08/0x04/0x02/0x01）。
 *
 * 2) 用电位器实时调速（演示更直观：拧旋钮，屏幕上波形疏密变化）：
 *      int r = analogRead(A0);                       // 0~1023
 *      uint16_t us = map(r, 0, 1023, 5, 200);        // 5us ~ 200us
 *      output8(counter); counter++;
 *      delayMicroseconds(us);
 * ================================================================== */
