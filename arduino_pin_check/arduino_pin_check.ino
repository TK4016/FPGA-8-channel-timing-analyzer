/*
 * ============================================================
 *  Arduino 引脚静态检查（专门配合万用表 / 单个 LED）
 * ============================================================
 *
 * 和自检程序的区别：
 *   自检程序是"二进制计数"，信号一直在变，万用表读不准；
 *   这个程序把每个脚轮流"定住"高电平 4 秒，方便万用表稳稳读数。
 *
 * 用法：
 *   1. 上传本程序。
 *   2. 万用表打到【直流电压 DCV】档（不要用 AC 交流档）。
 *   3. 黑表笔接 Arduino 的 GND，红表笔接要测的脚（2~9）。
 *   4. 看串口打印：轮到哪个脚，那个脚约 5V，其他脚约 0V。
 *   5. 8 个脚轮流走完一轮，每个都能稳定读到约 5V 就说明 8 路全好。
 *
 * 引脚：CH0..CH7 = 2..9（和正式信号源一致）
 */

const uint8_t CH_PINS[8] = {2, 3, 4, 5, 6, 7, 8, 9};

#define LED_PIN 13
#define HOLD_MS 10000   // 每个脚保持高电平 4 秒（够万用表读数）
#define GAP_MS 1000    // 切换间隔（全灭 1 秒）

void allLow() {
  for (uint8_t i = 0; i < 8; i++) digitalWrite(CH_PINS[i], LOW);
}

void setup() {
  Serial.begin(9600);
  pinMode(LED_PIN, OUTPUT);
  for (uint8_t i = 0; i < 8; i++) {
    pinMode(CH_PINS[i], OUTPUT);
    digitalWrite(CH_PINS[i], LOW);
  }
  delay(1500);
  Serial.println();
  Serial.println("=== PIN CHECK (multimeter mode) ===");
  Serial.println("万用表打到【DC 直流电压】档，黑表笔接 GND。");
  Serial.println("轮到哪个脚，串口会打印，那个脚约 5V，其余约 0V。");
}

void loop() {
  for (uint8_t ch = 0; ch < 8; ch++) {
    allLow();
    digitalWrite(CH_PINS[ch], HIGH);
    digitalWrite(LED_PIN, HIGH);          // D13 同步亮，方便肉眼对照

    Serial.print("CH");
    Serial.print(ch);
    Serial.print(" (pin ");
    Serial.print(CH_PINS[ch]);
    Serial.println(") = HIGH  <-- 量这个脚，应为 ~5V");

    delay(HOLD_MS);

    digitalWrite(CH_PINS[ch], LOW);
    digitalWrite(LED_PIN, LOW);

    Serial.print("CH");
    Serial.print(ch);
    Serial.println(" = LOW");

    delay(GAP_MS);
  }
  Serial.println("--- 8 个脚都检查完了，再来一轮 ---\n");
}
