/*
 * ============================================================
 *  Arduino 板子自检 / 输出信号测试
 *  （先跑这个，确认 Arduino 本身正常，再连 EGO1）
 * ============================================================
 *
 * 目的：不接 EGO1，也能确认"我的 Arduino 板子能不能正常输出 8 路信号"。
 *
 * 它按顺序做这些事：
 *   [0] 上电后 8 路一起亮 0.5 秒、再全灭
 *       → 有 8 个 LED 时，一眼确认 8 个脚都接对了
 *   [1] D13 板载 LED 闪 3 下
 *       → 确认板子活着、程序真的跑起来了
 *   [2] 8 路二进制计数 0→255 循环（每步 200ms）
 *       → 有 8 个 LED 时，能看到"二进制计数器"的亮灭规律
 *   [3] 8 路逐一扫描（每次只亮一路，CH0→CH7）
 *       → 只有 1 个 LED 或万用表时，也能逐个脚验证
 *   [4] 串口 9600 打印每一步的"期望电平"
 *       → 完全没有 LED/万用表时，也能通过串口确认逻辑正确
 *
 * 引脚：CH0..CH7 默认 = 数字脚 2..9（和正式的信号源程序一致）
 *      如果你的板子引脚编号不一样，只改下面 CH_PINS 这一行即可。
 *      注意：这里用 digitalWrite，慢但通用；正式信号源才用端口直写求速度。
 */

// ---- 可改：8 个输出脚 ----
// Uno R3 / Nano 上，数字脚 2~9 就是丝印的 2~9（板上不写 "D" 前缀）。
// 若你的板子引脚不同，改成你的编号即可，顺序 = CH0..CH7。
const uint8_t CH_PINS[8] = {2, 3, 4, 5, 6, 7, 8, 9};

// D13 板载 LED（Uno R3 板上标 "L" 的那颗）
#define LED_PIN 13

#define COUNT_STEP_MS 200   // 二进制计数每步时长
#define SWEEP_STEP_MS 300   // 逐脚扫描每步时长

// 把 8 位值写到 8 个脚上（bit0 -> CH0，bit7 -> CH7）
void setChannels(uint8_t v) {
  for (uint8_t i = 0; i < 8; i++) {
    digitalWrite(CH_PINS[i], (v >> i) & 1);
  }
}

// D13 闪 3 下，证明板子活着
void blinkBoard() {
  for (uint8_t k = 0; k < 3; k++) {
    digitalWrite(LED_PIN, HIGH);
    delay(200);
    digitalWrite(LED_PIN, LOW);
    delay(200);
  }
}

// 打印当前值和 8 路期望电平（CH7..CH0 从高到低）
void printPattern(uint8_t v) {
  Serial.print("value=0x");
  if (v < 0x10) Serial.print('0');
  Serial.print(v, HEX);
  Serial.print("  CH7..CH0 = ");
  for (int i = 7; i >= 0; i--) {
    Serial.print((v >> i) & 1);
  }
  Serial.println();
}

void setup() {
  Serial.begin(9600);
  pinMode(LED_PIN, OUTPUT);
  for (uint8_t i = 0; i < 8; i++) {
    pinMode(CH_PINS[i], OUTPUT);
    digitalWrite(CH_PINS[i], LOW);
  }

  delay(1500);  // 等串口 / bootloader 稳定
  Serial.println();
  Serial.println("=== ARDUINO SELFTEST START ===");

  // [0] 8 路一起亮一下，确认 8 个脚都通
  Serial.println("[0] all 8 channels ON 0.5s ...");
  setChannels(0xFF);
  delay(500);
  setChannels(0x00);
  delay(200);

  // [1] 板载 LED 闪 3 下
  Serial.println("[1] D13 blink x3 ...");
  blinkBoard();
  Serial.println("    BLINK OK -> board is alive");

  Serial.println("[2] next: binary count 0..255");
  Serial.println("[3] then: one-hot sweep CH0..CH7");
}

void loop() {
  // ========== 阶段 2：8 路二进制计数 ==========
  Serial.println("--- PHASE 2: binary count (0..255) ---");
  for (uint16_t v = 0; v <= 255; v++) {
    setChannels((uint8_t)v);
    printPattern((uint8_t)v);
    delay(COUNT_STEP_MS);
  }

  // ========== 阶段 3：逐脚扫描，每次只亮一路 ==========
  Serial.println("--- PHASE 3: one-hot sweep (CH0..CH7) ---");
  for (uint8_t ch = 0; ch < 8; ch++) {
    setChannels((uint8_t)(1 << ch));
    Serial.print("    sweep CH");
    Serial.print(ch);
    Serial.print(" (pin ");
    Serial.print(CH_PINS[ch]);
    Serial.println(") should be HIGH");
    delay(SWEEP_STEP_MS);
  }

  // 全灭，稍等再进入下一轮
  setChannels(0x00);
  Serial.println("--- round done, restart ---\n");
  delay(500);
}
