# 03 · Verilog 语法速查（按本工程用到的来）

> 这不是完整的 Verilog 教材，只覆盖本工程真正出现的语法。每条都配本工程的例子。
> 读代码卡住时按"你想干什么"来查，不用从头读。

---

## 1. 模块骨架

```verilog
`timescale 1ns / 1ps            // 仿真时间单位/精度（只影响仿真，不影响综合）

module 模块名 #(                 // #(...) 是参数列表，可省略
    parameter A = 8
)(
    input  wire       clk,       // 输入
    input  wire [7:0] din,       // 8 位输入
    output reg  [7:0] dout       // 输出（在 always 里赋值 → reg）
);

    // 内部信号
    wire [7:0] tmp;
    reg  [3:0] cnt;

    // 逻辑

endmodule
```

**要点：**
- 文件名建议和模块名一致（`shift_gen.v` ↔ `module shift_gen`）。
- 一个文件可以放多个模块，但**一个模块只能有一个 `module...endmodule`**。
- 端口列表最后一项**不能有逗号**（老 Verilog 的坑）。
- `` `timescale `` 只在仿真里起作用；综合忽略。

---

## 2. 端口方向与类型

| 写法 | 含义 | 能不能在 `always` 里赋值 |
|---|---|---|
| `input wire` | 输入 | 不能 |
| `output wire` | 输出，`assign` 驱动 | 不能 |
| `output reg` | 输出，`always` 驱动 | 能 |
| `inout wire` | 双向（本工程没用） | — |

**小白最容易错**：`output reg` 不代表一定综合成寄存器。它只表示"这个输出在 `always` 块里被赋值"。如果 `always @(*)` 是组合逻辑，它综合出来就是组合逻辑。

---

## 3. `wire` vs `reg`

| | `wire` | `reg` |
|---|---|---|
| 怎么赋值 | `assign` 或模块输出 | `always` / `initial` |
| 能不能存值 | 不能（是连线） | 可以（时序逻辑时是触发器） |
| 本工程例子 | `wire match = (a == b);` | `reg [7:0] sig_out;` |

**记忆法**：
- "连线"用 `wire`；
- "要在 `always` 里被赋值"用 `reg`；
- `reg` ≠ 寄存器，只是语法要求。

**Verilog-2001 起**，`output reg` 也可以写成 `output logic`（SystemVerilog）。本工程用 `reg`。

---

## 4. 常量、参数、位宽字面量

### 4.1 位宽字面量

```verilog
8'h80        // 8 位十六进制 0x80
14'd0        // 14 位十进制 0
1'b1         // 1 位二进制 1
10'd639      // 10 位十进制 639
```

格式：`<位宽>'<进制><数值>`，进制 `b`=二进制、`d`=十进制、`h`=十六进制、`o`=八进制。

**为什么要写位宽？** 不写的话默认 32 位，容易在拼接/比较时出意外。本工程所有常量都带位宽。

### 4.2 `parameter` vs `localparam`

```verilog
module shift_gen #(
    parameter DIV = 1000        // 可被例化覆盖
)();
    localparam IDLE = 2'd0;     // 只能在本模块用，不可覆盖
```

| | `parameter` | `localparam` |
|---|---|---|
| 例化时能改吗 | 能 `#(.DIV(4))` | 不能 |
| 用途 | 可配置的位宽/分频/深度 | 状态编码、内部常量 |

### 4.3 参数传递

```verilog
// 定义
module top #(parameter DIV = 1000, parameter STEP = 40) (...);

// 例化时覆盖
top #(.DIV(4), .KEY_DEBOUNCE_CNT(10)) u_top (...);
shift_gen #(.DIV(DIV)) u_shift (...);   // 把顶层参数往下传
```

**注意**：`#(.DIV(4))` 是"命名参数覆盖"，推荐；`#(4)` 是"按位置覆盖"，容易错位。

---

## 5. 时序逻辑模板（最重要）

```verilog
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        q <= 1'b0;              // 复位值
    end else begin
        q <= d;                 // 正常更新
    end
end
```

**四条铁律：**
1. **敏感列表**：`posedge clk`（上升沿）+ `negedge rst_n`（异步复位低有效）。
2. **复位分支先写**：`if (!rst_n)`。
3. **全部用非阻塞 `<=`**。
4. **一个 `always` 只驱动一组相关的寄存器**（不要在两个 `always` 里给同一个 `reg` 赋值）。

### 5.1 阻塞 `=` vs 非阻塞 `<=`

```verilog
// 非阻塞：右边用"沿之前"的旧值，所有赋值同时生效
a <= b;  b <= a;      // 交换成功

// 阻塞：按顺序立即生效
a = b;   b = a;       // 两个都变成 b 的旧值（交换失败）
```

**时序逻辑一律用 `<=`**。组合逻辑（`always @(*)`）用 `=`。

### 5.2 同步复位 vs 异步复位

```verilog
// 异步复位（本工程）：复位一拉低立刻生效，不依赖时钟
always @(posedge clk or negedge rst_n)
    if (!rst_n) ... else ...

// 同步复位：复位只在时钟沿生效
always @(posedge clk)
    if (!rst_n) ... else ...
```

- 异步复位：响应快，但复位释放时可能有时序问题（要用复位同步器）；
- 同步复位：更规范，但复位信号必须比时钟慢。
- 本工程用异步复位，简单直接；代价是 BRAM 地址脚的 REQP-1840 告警。

### 5.3 计数器模板

```verilog
always @(posedge clk or negedge rst_n) begin
    if (!rst_n)              cnt <= 0;
    else if (cnt == MAX - 1) cnt <= 0;       // 到顶回绕
    else                     cnt <= cnt + 1;
end
```

---

## 6. 组合逻辑模板

```verilog
// 写法 1：assign（简单）
assign y = a & b;

// 写法 2：always @(*)（复杂，带 if/case）
always @(*) begin
    if (sel == 2'd0)      y = a;
    else if (sel == 2'd1) y = b;
    else                  y = c;    // 一定要有 else，否则综合出锁存器
end
```

**铁律**：`always @(*)` 里**每个输入分支都要给输出赋值**，否则综合出 latch（锁存器），这是新手最常见的 bug。

**`always @(*)` 的 `*`**：自动包含所有读到的信号，不用手写敏感列表。老写法 `always @(a or b or sel)` 容易漏。

---

## 7. 位操作

| 操作 | 写法 | 本工程例子 |
|---|---|---|
| 取某一位 | `x[3]` | `rd_data[ch_d2]` |
| 取一段 | `x[7:1]` | `sig_out[7:1]` |
| 拼接 | `{a, b}` | `{sig_out[0], sig_out[7:1]}` |
| 复制 | `{8{a}}` | 本工程没用（可用来扩展符号位） |
| 零扩展 | `{6'd0, sidx}` | 4 位 → 10 位 |
| 位与/或/非 | `& \| ~ ^` | `match && !match_d`（逻辑） |
| 逻辑与/或/非 | `&& \|\| !` | `if (a && b)` |

**`&` vs `&&`**：
- `&` 按位与，结果和操作数一样宽（8 位 & 8 位 = 8 位）；
- `&&` 逻辑与，结果 1 位（非零为真）。

**拼接的位宽**：`{6'd0, sidx}` 中 `sidx` 是 4 位，所以结果是 10 位。如果 `sidx` 以后改成 5 位，这里就变 11 位，赋给 10 位会截断——**改位宽时要全局搜拼接**。

---

## 8. 运算与位宽

### 8.1 加减乘除

```verilog
sum  = a + b;        // 加法，综合成进位链（CARRY4）
diff = a - b;        // 减法；无符号时结果为负会回绕！
prod = a * b;        // 乘法，综合成 DSP 或 LUT
quot = a / 8;        // 除以常数 2 的幂 → 右移，免费
quot = a / 40;       // 除以非 2 的幂 → 综合出乘法/加法，很贵！
rem  = a % 640;      // 取模，同样贵；本工程用比较+减法代替
```

**本工程的教训**：`cursor_x / 40` 这一条除法，直接把 WNS 从 2.856 ns 吃到 0.132 ns。**除以常数不是免费的**，能移位就移位，不能移位就寄存一拍。

### 8.2 位宽溢出

```verilog
wire [9:0] a, b;
wire [9:0] s = a + b;        // 可能溢出！
wire [10:0] s2 = a + b;      // 多 1 位才安全
```

本工程里 `start_addr + cursor_x` 用 11 位（`cursor_sum`），就是防溢出。

### 8.3 有符号/无符号

- `wire/reg` 默认**无符号**；
- `$signed()` / `signed` 关键字可转有符号；
- 本工程全用无符号，减法用"先加模数再减"避免负数。

---

## 9. 条件语句

### 9.1 `if / else if / else`

```verilog
if (a == 0)      y = 1;
else if (a == 1) y = 2;
else             y = 3;
```
综合成**优先级 MUX**。条件越靠前优先级越高。

### 9.2 `case`

```verilog
case (state)
    2'd0: ...
    2'd1: ...
    default: state <= IDLE;    // 一定要有 default
endcase
```
综合成**并行 MUX**。适合状态机、译码表。

### 9.3 三目运算符

```verilog
assign y = sel ? a : b;                         // 2 选 1
wire [9:0] off = (m == 0) ? 0 : (m == 1) ? 320 : 639;   // 嵌套
```
等价于 `if/else`，写起来短。嵌套时从右往左结合，建议加括号。

---

## 10. 模块例化

```verilog
// 定义
module key_debounce #(parameter CNT_MAX = 999_999, parameter PRESS_LEVEL = 1'b1)(
    input clk, rst_n, key_in, output reg key_out
);

// 例化（命名端口，推荐）
key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(KEY_PRESS_LEVEL)) u_d_mode (
    .clk(clk), .rst_n(rst_n), .key_in(key_mode), .key_out(mode_pulse)
);
```

- 实例名（`u_d_mode`）在模块内必须唯一。
- 端口名写错，综合会报"unknown port"；位宽不匹配会给 warning。
- 不用的输出可以悬空（不接），但不用的输入必须接。

---

## 11. 存储器（BRAM 推断模板）

```verilog
(* ram_style = "block" *)
reg [7:0] mem [0:639];          // 640 深 × 8 位

// 写（同步、无复位）
always @(posedge clk) begin
    if (wr_en) mem[wr_addr] <= wr_data;
end

// 读（同步，1 拍延迟）
always @(posedge clk) begin
    rd_data <= mem[rd_addr];
end
```

**三条规则：**
1. 存储体 `mem` 单独一个 `always`；
2. **不要给 `mem` 加复位**（BRAM 没有整体清零）；
3. 读用同步读（`rd_data <= mem[rd_addr]`），不要用 `assign rd_data = mem[rd_addr]`（会变成分布式 RAM）。

**`(* ram_style = "block" *)`**：强制用 Block RAM。可选值：`block`、`distributed`、`registers`、`ultra`。

---

## 12. 属性（attribute）

```verilog
(* ram_style = "block" *)  reg [7:0] mem [0:639];
(* keep = "true" *)        wire debug_sig;      // 防止被优化掉
(* mark_debug = "true" *)  reg [7:0] cnt;       // 方便在线调试（ILA）
```

属性是给综合/实现的"提示"，不影响功能。

---

## 13. 仿真专用语法

```verilog
`timescale 1ns / 1ps        // 时间单位 1ns，精度 1ps

initial begin               // 只执行一次
    clk = 0;
    rst_n = 0;
    #100 rst_n = 1;         // 等 100ns
    $display("captured=%b", captured);   // 打印
    if (captured !== 1'b1) $display("FAIL");
    $finish;                // 结束仿真
end

always #5 clk = ~clk;       // 每 5ns 翻转 → 100MHz

task press_key;             // 任务（可带参数、可被调用）
    begin
        key = 1; repeat (20) @(posedge clk);
        key = 0; repeat (20) @(posedge clk);
    end
endtask
```

| 语法 | 说明 |
|---|---|
| `` `timescale `` | 时间单位/精度 |
| `initial` | 仿真开始时执行一次（综合忽略） |
| `#10` | 延时 10 个时间单位 |
| `always #5 clk=~clk` | 产生时钟 |
| `$display` | 打印（类似 printf） |
| `$finish` | 结束仿真 |
| `repeat (n) @(posedge clk)` | 等 n 个时钟 |
| `task ... endtask` | 可复用的激励块 |
| `!==` | 四态比较（tb 里判断 x/z 用） |

**注意**：`always @(*) reg = 常数;` 在 tb 里是坑——敏感列表为空，xsim 不执行。用 `initial reg = 常数;`（交接文档 §11.5）。

---

## 14. 可综合 vs 不可综合

| 可综合（能变成电路） | 不可综合（只能仿真） |
|---|---|
| `always @(posedge clk)` | `initial` |
| `assign` | `#10` 延时 |
| `if/case/for`（固定次数） | `while`（不确定次数） |
| `+ - * /`（常数除法） | `$display`、`$finish` |
| 参数、位操作 | `real`、`time` |
| 有限状态机 | 动态数组、队列 |

`for` 循环可以综合，但会被**展开**（循环次数必须是常数）。本工程没用 `for`，因为 8 路是并行的，不需要。

---

## 15. 常见错误对照表（C 语言思维 → Verilog）

| 你可能想写 | 应该写 | 原因 |
|---|---|---|
| `int i;` | `reg [31:0] i;` 或 `integer i;` | Verilog 要明确位宽 |
| `a = b;` 在时序块 | `a <= b;` | 非阻塞避免竞争 |
| `if (a = b)` | `if (a == b)` | `=` 是赋值，`==` 才是比较 |
| `for (i=0;i<n;i++)` 动态 n | 固定循环次数 | 综合要展开 |
| `always @(a)` 漏信号 | `always @(*)` | 避免锁存器/仿真不一致 |
| `output reg` 就一定存值 | 看 `always` 是时序还是组合 | `reg` 只是语法 |
| 除以 40 随便写 | 移位/查表/打拍 | 除法很贵 |
| 两个 `always` 驱动同一个 reg | 合并成一个 | 多驱动综合报错 |
| 组合块里漏 `else` | 补全所有分支 | 否则出 latch |
| 拼接位宽变了不管 | 全局搜 `{` | 位宽不匹配会截断 |

---

## 16. 本工程语法出现位置索引

| 语法 | 去哪看 |
|---|---|
| `parameter` / 参数传递 | `shift_gen.v`、`top.v`、`key_debounce.v` |
| 异步复位 + 非阻塞 | 所有 `.v` |
| 位拼接 / 循环移位 | `shift_gen.v:37` |
| 边沿检测 | `trigger_compare.v` |
| `localparam` + `case` 状态机 | `capture_ctrl.v` |
| BRAM 推断模板 | `wave_ram.v` |
| 三目 / 模运算手写 | `top_shift_ram.v` |
| 常数除法 | `wave_render.v`（`pix_y/60`）、`top.v`（`cursor_x/40`） |
| 两级同步 | `key_debounce.v` |
| 优先级 `if` 链 | `wave_render.v` 的 rgb |
| 属性 `(* *)` | `wave_ram.v` |
| tb 的 `initial/task/$display` | `sim/tb_*.v` |

---

## 17. 建议的练习（改代码前热身）

1. 把 `shift_gen` 的 `DIV` 改成 2000，仿真看 `shift_en` 周期变 2 倍（记得改 tb 参数）。
2. 把 `cursor_ctrl` 的复位值改成 0，上板看游标是否在最左边。
3. 把 `wave_render` 的 `HI_OFF` 改成 20，看高电平线是否下移。
4. 给 `trigger_compare` 加一个 `trig_en` 输入，用拨码控制是否允许触发。
5. 把 `capture_ctrl` 的 `DEPTH-2` 改成 `DEPTH-1`，仿真看触发点是否偏 1 列（**验证完记得改回来**）。

每题改完都要跑一遍 `scripts\run_sim.bat`，养成"改一点、验一点"的习惯。
