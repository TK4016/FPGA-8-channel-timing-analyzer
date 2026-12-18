//=====================================================================
// font_rom_freq.v -- 16x16 点阵字库（由 tools/gen_font.py 自动生成，勿手改）
// 字符集：原 font_rom 字形 + 'i' 'n' '.'
// 用法：font_lookup(ASCII码, 行号0~15) -> 16 位点阵，bit15 = 最左像素
//=====================================================================
`timescale 1ns / 1ps
module font_rom_freq (
    input  wire [7:0] code,   // ASCII
    input  wire [3:0] row,    // 0~15
    output reg  [15:0] bits   // bit15 = 最左
);
    always @(*) begin
        case (code)
            8'h30: begin  // '0'
                case (row)
                    4'd0 : bits = 16'h0FC0;
                    4'd1 : bits = 16'h0FC0;
                    4'd2 : bits = 16'h3CF0;
                    4'd3 : bits = 16'h3CF0;
                    4'd4 : bits = 16'h3030;
                    4'd5 : bits = 16'h3030;
                    4'd6 : bits = 16'h3030;
                    4'd7 : bits = 16'h3030;
                    4'd8 : bits = 16'h3030;
                    4'd9 : bits = 16'h3030;
                    4'd10: bits = 16'h3030;
                    4'd11: bits = 16'h3030;
                    4'd12: bits = 16'h3CF0;
                    4'd13: bits = 16'h3CF0;
                    4'd14: bits = 16'h0FC0;
                    4'd15: bits = 16'h0FC0;
                    default: bits = 16'h0000;
                endcase
            end
            8'h31: begin  // '1'
                case (row)
                    4'd0 : bits = 16'h03C0;
                    4'd1 : bits = 16'h03C0;
                    4'd2 : bits = 16'h0FC0;
                    4'd3 : bits = 16'h0FC0;
                    4'd4 : bits = 16'h00C0;
                    4'd5 : bits = 16'h00C0;
                    4'd6 : bits = 16'h00C0;
                    4'd7 : bits = 16'h00C0;
                    4'd8 : bits = 16'h00C0;
                    4'd9 : bits = 16'h00C0;
                    4'd10: bits = 16'h00C0;
                    4'd11: bits = 16'h00C0;
                    4'd12: bits = 16'h00C0;
                    4'd13: bits = 16'h00C0;
                    4'd14: bits = 16'h00C0;
                    4'd15: bits = 16'h00C0;
                    default: bits = 16'h0000;
                endcase
            end
            8'h32: begin  // '2'
                case (row)
                    4'd0 : bits = 16'h0FC0;
                    4'd1 : bits = 16'h0FC0;
                    4'd2 : bits = 16'h0C30;
                    4'd3 : bits = 16'h0C30;
                    4'd4 : bits = 16'h0030;
                    4'd5 : bits = 16'h0030;
                    4'd6 : bits = 16'h00F0;
                    4'd7 : bits = 16'h00F0;
                    4'd8 : bits = 16'h00C0;
                    4'd9 : bits = 16'h00C0;
                    4'd10: bits = 16'h0300;
                    4'd11: bits = 16'h0300;
                    4'd12: bits = 16'h0C00;
                    4'd13: bits = 16'h0C00;
                    4'd14: bits = 16'h3FF0;
                    4'd15: bits = 16'h3FF0;
                    default: bits = 16'h0000;
                endcase
            end
            8'h33: begin  // '3'
                case (row)
                    4'd0 : bits = 16'h0FC0;
                    4'd1 : bits = 16'h0FC0;
                    4'd2 : bits = 16'h3C30;
                    4'd3 : bits = 16'h3C30;
                    4'd4 : bits = 16'h0030;
                    4'd5 : bits = 16'h0030;
                    4'd6 : bits = 16'h03C0;
                    4'd7 : bits = 16'h03C0;
                    4'd8 : bits = 16'h0030;
                    4'd9 : bits = 16'h0030;
                    4'd10: bits = 16'h3030;
                    4'd11: bits = 16'h3030;
                    4'd12: bits = 16'h3030;
                    4'd13: bits = 16'h3030;
                    4'd14: bits = 16'h0FC0;
                    4'd15: bits = 16'h0FC0;
                    default: bits = 16'h0000;
                endcase
            end
            8'h34: begin  // '4'
                case (row)
                    4'd0 : bits = 16'h0030;
                    4'd1 : bits = 16'h0030;
                    4'd2 : bits = 16'h00F0;
                    4'd3 : bits = 16'h00F0;
                    4'd4 : bits = 16'h0330;
                    4'd5 : bits = 16'h0330;
                    4'd6 : bits = 16'h0330;
                    4'd7 : bits = 16'h0330;
                    4'd8 : bits = 16'h0C30;
                    4'd9 : bits = 16'h0C30;
                    4'd10: bits = 16'h0FFC;
                    4'd11: bits = 16'h0FFC;
                    4'd12: bits = 16'h0030;
                    4'd13: bits = 16'h0030;
                    4'd14: bits = 16'h0030;
                    4'd15: bits = 16'h0030;
                    default: bits = 16'h0000;
                endcase
            end
            8'h35: begin  // '5'
                case (row)
                    4'd0 : bits = 16'h0FF0;
                    4'd1 : bits = 16'h0FF0;
                    4'd2 : bits = 16'h3C00;
                    4'd3 : bits = 16'h3C00;
                    4'd4 : bits = 16'h3000;
                    4'd5 : bits = 16'h3000;
                    4'd6 : bits = 16'h3FC0;
                    4'd7 : bits = 16'h3FC0;
                    4'd8 : bits = 16'h3C30;
                    4'd9 : bits = 16'h3C30;
                    4'd10: bits = 16'h0030;
                    4'd11: bits = 16'h0030;
                    4'd12: bits = 16'h3030;
                    4'd13: bits = 16'h3030;
                    4'd14: bits = 16'h0FC0;
                    4'd15: bits = 16'h0FC0;
                    default: bits = 16'h0000;
                endcase
            end
            8'h36: begin  // '6'
                case (row)
                    4'd0 : bits = 16'h0FC0;
                    4'd1 : bits = 16'h0FC0;
                    4'd2 : bits = 16'h3C30;
                    4'd3 : bits = 16'h3C30;
                    4'd4 : bits = 16'h3030;
                    4'd5 : bits = 16'h3030;
                    4'd6 : bits = 16'h3FC0;
                    4'd7 : bits = 16'h3FC0;
                    4'd8 : bits = 16'h3030;
                    4'd9 : bits = 16'h3030;
                    4'd10: bits = 16'h3030;
                    4'd11: bits = 16'h3030;
                    4'd12: bits = 16'h3030;
                    4'd13: bits = 16'h3030;
                    4'd14: bits = 16'h0FC0;
                    4'd15: bits = 16'h0FC0;
                    default: bits = 16'h0000;
                endcase
            end
            8'h37: begin  // '7'
                case (row)
                    4'd0 : bits = 16'h3FF0;
                    4'd1 : bits = 16'h3FF0;
                    4'd2 : bits = 16'h00F0;
                    4'd3 : bits = 16'h00F0;
                    4'd4 : bits = 16'h00C0;
                    4'd5 : bits = 16'h00C0;
                    4'd6 : bits = 16'h00C0;
                    4'd7 : bits = 16'h00C0;
                    4'd8 : bits = 16'h0300;
                    4'd9 : bits = 16'h0300;
                    4'd10: bits = 16'h0300;
                    4'd11: bits = 16'h0300;
                    4'd12: bits = 16'h0C00;
                    4'd13: bits = 16'h0C00;
                    4'd14: bits = 16'h0C00;
                    4'd15: bits = 16'h0C00;
                    default: bits = 16'h0000;
                endcase
            end
            8'h38: begin  // '8'
                case (row)
                    4'd0 : bits = 16'h0FC0;
                    4'd1 : bits = 16'h0FC0;
                    4'd2 : bits = 16'h3030;
                    4'd3 : bits = 16'h3030;
                    4'd4 : bits = 16'h3030;
                    4'd5 : bits = 16'h3030;
                    4'd6 : bits = 16'h0FC0;
                    4'd7 : bits = 16'h0FC0;
                    4'd8 : bits = 16'h3030;
                    4'd9 : bits = 16'h3030;
                    4'd10: bits = 16'h3030;
                    4'd11: bits = 16'h3030;
                    4'd12: bits = 16'h3030;
                    4'd13: bits = 16'h3030;
                    4'd14: bits = 16'h0FC0;
                    4'd15: bits = 16'h0FC0;
                    default: bits = 16'h0000;
                endcase
            end
            8'h39: begin  // '9'
                case (row)
                    4'd0 : bits = 16'h0FC0;
                    4'd1 : bits = 16'h0FC0;
                    4'd2 : bits = 16'h3030;
                    4'd3 : bits = 16'h3030;
                    4'd4 : bits = 16'h3030;
                    4'd5 : bits = 16'h3030;
                    4'd6 : bits = 16'h3030;
                    4'd7 : bits = 16'h3030;
                    4'd8 : bits = 16'h0FF0;
                    4'd9 : bits = 16'h0FF0;
                    4'd10: bits = 16'h3030;
                    4'd11: bits = 16'h3030;
                    4'd12: bits = 16'h30F0;
                    4'd13: bits = 16'h30F0;
                    4'd14: bits = 16'h0FC0;
                    4'd15: bits = 16'h0FC0;
                    default: bits = 16'h0000;
                endcase
            end
            8'h41: begin  // 'A'
                case (row)
                    4'd0 : bits = 16'h03C0;
                    4'd1 : bits = 16'h03C0;
                    4'd2 : bits = 16'h03F0;
                    4'd3 : bits = 16'h03F0;
                    4'd4 : bits = 16'h0330;
                    4'd5 : bits = 16'h0330;
                    4'd6 : bits = 16'h0330;
                    4'd7 : bits = 16'h0330;
                    4'd8 : bits = 16'h0FF0;
                    4'd9 : bits = 16'h0FF0;
                    4'd10: bits = 16'h0C0C;
                    4'd11: bits = 16'h0C0C;
                    4'd12: bits = 16'h0C0C;
                    4'd13: bits = 16'h0C0C;
                    4'd14: bits = 16'h300C;
                    4'd15: bits = 16'h300C;
                    default: bits = 16'h0000;
                endcase
            end
            8'h42: begin  // 'B'
                case (row)
                    4'd0 : bits = 16'h0FF0;
                    4'd1 : bits = 16'h0FF0;
                    4'd2 : bits = 16'h0C0C;
                    4'd3 : bits = 16'h0C0C;
                    4'd4 : bits = 16'h0C0C;
                    4'd5 : bits = 16'h0C0C;
                    4'd6 : bits = 16'h0C00;
                    4'd7 : bits = 16'h0C00;
                    4'd8 : bits = 16'h0FFC;
                    4'd9 : bits = 16'h0FFC;
                    4'd10: bits = 16'h0C0C;
                    4'd11: bits = 16'h0C0C;
                    4'd12: bits = 16'h0C0C;
                    4'd13: bits = 16'h0C0C;
                    4'd14: bits = 16'h0FF0;
                    4'd15: bits = 16'h0FF0;
                    default: bits = 16'h0000;
                endcase
            end
            8'h43: begin  // 'C'
                case (row)
                    4'd0 : bits = 16'h0FF0;
                    4'd1 : bits = 16'h0FF0;
                    4'd2 : bits = 16'h0C0C;
                    4'd3 : bits = 16'h0C0C;
                    4'd4 : bits = 16'h300C;
                    4'd5 : bits = 16'h300C;
                    4'd6 : bits = 16'h3000;
                    4'd7 : bits = 16'h3000;
                    4'd8 : bits = 16'h3000;
                    4'd9 : bits = 16'h3000;
                    4'd10: bits = 16'h300C;
                    4'd11: bits = 16'h300C;
                    4'd12: bits = 16'h0C0C;
                    4'd13: bits = 16'h0C0C;
                    4'd14: bits = 16'h0FF0;
                    4'd15: bits = 16'h0FF0;
                    default: bits = 16'h0000;
                endcase
            end
            8'h44: begin  // 'D'
                case (row)
                    4'd0 : bits = 16'h0FFC;
                    4'd1 : bits = 16'h0FFC;
                    4'd2 : bits = 16'h0C0C;
                    4'd3 : bits = 16'h0C0C;
                    4'd4 : bits = 16'h0C03;
                    4'd5 : bits = 16'h0C03;
                    4'd6 : bits = 16'h0C03;
                    4'd7 : bits = 16'h0C03;
                    4'd8 : bits = 16'h0C03;
                    4'd9 : bits = 16'h0C03;
                    4'd10: bits = 16'h0C03;
                    4'd11: bits = 16'h0C03;
                    4'd12: bits = 16'h0C0C;
                    4'd13: bits = 16'h0C0C;
                    4'd14: bits = 16'h0FF0;
                    4'd15: bits = 16'h0FF0;
                    default: bits = 16'h0000;
                endcase
            end
            8'h45: begin  // 'E'
                case (row)
                    4'd0 : bits = 16'h0FFC;
                    4'd1 : bits = 16'h0FFC;
                    4'd2 : bits = 16'h0C00;
                    4'd3 : bits = 16'h0C00;
                    4'd4 : bits = 16'h0C00;
                    4'd5 : bits = 16'h0C00;
                    4'd6 : bits = 16'h0C00;
                    4'd7 : bits = 16'h0C00;
                    4'd8 : bits = 16'h0FF0;
                    4'd9 : bits = 16'h0FF0;
                    4'd10: bits = 16'h0C00;
                    4'd11: bits = 16'h0C00;
                    4'd12: bits = 16'h0C00;
                    4'd13: bits = 16'h0C00;
                    4'd14: bits = 16'h0FFC;
                    4'd15: bits = 16'h0FFC;
                    default: bits = 16'h0000;
                endcase
            end
            8'h46: begin  // 'F'
                case (row)
                    4'd0 : bits = 16'h0FFC;
                    4'd1 : bits = 16'h0FFC;
                    4'd2 : bits = 16'h0C00;
                    4'd3 : bits = 16'h0C00;
                    4'd4 : bits = 16'h0C00;
                    4'd5 : bits = 16'h0C00;
                    4'd6 : bits = 16'h0C00;
                    4'd7 : bits = 16'h0C00;
                    4'd8 : bits = 16'h0FF0;
                    4'd9 : bits = 16'h0FF0;
                    4'd10: bits = 16'h0C00;
                    4'd11: bits = 16'h0C00;
                    4'd12: bits = 16'h0C00;
                    4'd13: bits = 16'h0C00;
                    4'd14: bits = 16'h0C00;
                    4'd15: bits = 16'h0C00;
                    default: bits = 16'h0000;
                endcase
            end
            8'h20: begin  // 'space'
                case (row)
                    4'd0 : bits = 16'h0000;
                    4'd1 : bits = 16'h0000;
                    4'd2 : bits = 16'h0000;
                    4'd3 : bits = 16'h0000;
                    4'd4 : bits = 16'h0000;
                    4'd5 : bits = 16'h0000;
                    4'd6 : bits = 16'h0000;
                    4'd7 : bits = 16'h0000;
                    4'd8 : bits = 16'h0000;
                    4'd9 : bits = 16'h0000;
                    4'd10: bits = 16'h0000;
                    4'd11: bits = 16'h0000;
                    4'd12: bits = 16'h0000;
                    4'd13: bits = 16'h0000;
                    4'd14: bits = 16'h0000;
                    4'd15: bits = 16'h0000;
                    default: bits = 16'h0000;
                endcase
            end
            8'h54: begin  // 'T'
                case (row)
                    4'd0 : bits = 16'h0FFC;
                    4'd1 : bits = 16'h0FFC;
                    4'd2 : bits = 16'h00C0;
                    4'd3 : bits = 16'h00C0;
                    4'd4 : bits = 16'h00C0;
                    4'd5 : bits = 16'h00C0;
                    4'd6 : bits = 16'h00C0;
                    4'd7 : bits = 16'h00C0;
                    4'd8 : bits = 16'h00C0;
                    4'd9 : bits = 16'h00C0;
                    4'd10: bits = 16'h00C0;
                    4'd11: bits = 16'h00C0;
                    4'd12: bits = 16'h00C0;
                    4'd13: bits = 16'h00C0;
                    4'd14: bits = 16'h00C0;
                    4'd15: bits = 16'h00C0;
                    default: bits = 16'h0000;
                endcase
            end
            8'h57: begin  // 'W'
                case (row)
                    4'd0 : bits = 16'h303C;
                    4'd1 : bits = 16'h303C;
                    4'd2 : bits = 16'h3C3C;
                    4'd3 : bits = 16'h3C3C;
                    4'd4 : bits = 16'h0C3C;
                    4'd5 : bits = 16'h0C3C;
                    4'd6 : bits = 16'h0CCC;
                    4'd7 : bits = 16'h0CCC;
                    4'd8 : bits = 16'h0CCF;
                    4'd9 : bits = 16'h0CCF;
                    4'd10: bits = 16'h0FC3;
                    4'd11: bits = 16'h0FC3;
                    4'd12: bits = 16'h03C3;
                    4'd13: bits = 16'h03C3;
                    4'd14: bits = 16'h0303;
                    4'd15: bits = 16'h0303;
                    default: bits = 16'h0000;
                endcase
            end
            8'h46: begin  // 'F'
                case (row)
                    4'd0 : bits = 16'h0FFC;
                    4'd1 : bits = 16'h0FFC;
                    4'd2 : bits = 16'h0C00;
                    4'd3 : bits = 16'h0C00;
                    4'd4 : bits = 16'h0C00;
                    4'd5 : bits = 16'h0C00;
                    4'd6 : bits = 16'h0C00;
                    4'd7 : bits = 16'h0C00;
                    4'd8 : bits = 16'h0FF0;
                    4'd9 : bits = 16'h0FF0;
                    4'd10: bits = 16'h0C00;
                    4'd11: bits = 16'h0C00;
                    4'd12: bits = 16'h0C00;
                    4'd13: bits = 16'h0C00;
                    4'd14: bits = 16'h0C00;
                    4'd15: bits = 16'h0C00;
                    default: bits = 16'h0000;
                endcase
            end
            8'h73: begin  // 's'
                case (row)
                    4'd0 : bits = 16'h0000;
                    4'd1 : bits = 16'h0000;
                    4'd2 : bits = 16'h0000;
                    4'd3 : bits = 16'h0000;
                    4'd4 : bits = 16'h3F00;
                    4'd5 : bits = 16'h3F00;
                    4'd6 : bits = 16'h30C0;
                    4'd7 : bits = 16'h30C0;
                    4'd8 : bits = 16'h3C00;
                    4'd9 : bits = 16'h3C00;
                    4'd10: bits = 16'h03C0;
                    4'd11: bits = 16'h03C0;
                    4'd12: bits = 16'h30C0;
                    4'd13: bits = 16'h30C0;
                    4'd14: bits = 16'h3FC0;
                    4'd15: bits = 16'h3FC0;
                    default: bits = 16'h0000;
                endcase
            end
            8'h6B: begin  // 'k'
                case (row)
                    4'd0 : bits = 16'h0C00;
                    4'd1 : bits = 16'h0C00;
                    4'd2 : bits = 16'h0C00;
                    4'd3 : bits = 16'h0C00;
                    4'd4 : bits = 16'h0C30;
                    4'd5 : bits = 16'h0C30;
                    4'd6 : bits = 16'h0CC0;
                    4'd7 : bits = 16'h0CC0;
                    4'd8 : bits = 16'h0FC0;
                    4'd9 : bits = 16'h0FC0;
                    4'd10: bits = 16'h0FC0;
                    4'd11: bits = 16'h0FC0;
                    4'd12: bits = 16'h0CF0;
                    4'd13: bits = 16'h0CF0;
                    4'd14: bits = 16'h0C30;
                    4'd15: bits = 16'h0C30;
                    default: bits = 16'h0000;
                endcase
            end
            8'h48: begin  // 'H'
                case (row)
                    4'd0 : bits = 16'h0C03;
                    4'd1 : bits = 16'h0C03;
                    4'd2 : bits = 16'h0C03;
                    4'd3 : bits = 16'h0C03;
                    4'd4 : bits = 16'h0C03;
                    4'd5 : bits = 16'h0C03;
                    4'd6 : bits = 16'h0C03;
                    4'd7 : bits = 16'h0C03;
                    4'd8 : bits = 16'h0FFF;
                    4'd9 : bits = 16'h0FFF;
                    4'd10: bits = 16'h0C03;
                    4'd11: bits = 16'h0C03;
                    4'd12: bits = 16'h0C03;
                    4'd13: bits = 16'h0C03;
                    4'd14: bits = 16'h0C03;
                    4'd15: bits = 16'h0C03;
                    default: bits = 16'h0000;
                endcase
            end
            8'h7A: begin  // 'z'
                case (row)
                    4'd0 : bits = 16'h0000;
                    4'd1 : bits = 16'h0000;
                    4'd2 : bits = 16'h0000;
                    4'd3 : bits = 16'h0000;
                    4'd4 : bits = 16'h0FF0;
                    4'd5 : bits = 16'h0FF0;
                    4'd6 : bits = 16'h00F0;
                    4'd7 : bits = 16'h00F0;
                    4'd8 : bits = 16'h00C0;
                    4'd9 : bits = 16'h00C0;
                    4'd10: bits = 16'h0300;
                    4'd11: bits = 16'h0300;
                    4'd12: bits = 16'h0F00;
                    4'd13: bits = 16'h0F00;
                    4'd14: bits = 16'h0FF0;
                    4'd15: bits = 16'h0FF0;
                    default: bits = 16'h0000;
                endcase
            end
            8'h3D: begin  // '='
                case (row)
                    4'd0 : bits = 16'h0000;
                    4'd1 : bits = 16'h0000;
                    4'd2 : bits = 16'h0000;
                    4'd3 : bits = 16'h0000;
                    4'd4 : bits = 16'h0000;
                    4'd5 : bits = 16'h0000;
                    4'd6 : bits = 16'h0FF0;
                    4'd7 : bits = 16'h0FF0;
                    4'd8 : bits = 16'h0000;
                    4'd9 : bits = 16'h0000;
                    4'd10: bits = 16'h0FF0;
                    4'd11: bits = 16'h0FF0;
                    4'd12: bits = 16'h0000;
                    4'd13: bits = 16'h0000;
                    4'd14: bits = 16'h0000;
                    4'd15: bits = 16'h0000;
                    default: bits = 16'h0000;
                endcase
            end
            8'h2D: begin  // '-'（游标时间负号）
                case (row)
                    4'd0 : bits = 16'h0000;
                    4'd1 : bits = 16'h0000;
                    4'd2 : bits = 16'h0000;
                    4'd3 : bits = 16'h0000;
                    4'd4 : bits = 16'h0000;
                    4'd5 : bits = 16'h0000;
                    4'd6 : bits = 16'h0000;
                    4'd7 : bits = 16'h0FF0;
                    4'd8 : bits = 16'h0FF0;
                    4'd9 : bits = 16'h0000;
                    4'd10: bits = 16'h0000;
                    4'd11: bits = 16'h0000;
                    4'd12: bits = 16'h0000;
                    4'd13: bits = 16'h0000;
                    4'd14: bits = 16'h0000;
                    4'd15: bits = 16'h0000;
                    default: bits = 16'h0000;
                endcase
            end
            8'h75: begin  // 'u'
                case (row)
                    4'd0 : bits = 16'h0000;
                    4'd1 : bits = 16'h0000;
                    4'd2 : bits = 16'h0F0F;
                    4'd3 : bits = 16'h0F0F;
                    4'd4 : bits = 16'h0F0F;
                    4'd5 : bits = 16'h0F0F;
                    4'd6 : bits = 16'h0F0F;
                    4'd7 : bits = 16'h0F0F;
                    4'd8 : bits = 16'h0F0F;
                    4'd9 : bits = 16'h0F0F;
                    4'd10: bits = 16'h0F0F;
                    4'd11: bits = 16'h0F0F;
                    4'd12: bits = 16'h0FFF;
                    4'd13: bits = 16'h0FFF;
                    4'd14: bits = 16'h0000;
                    4'd15: bits = 16'h0000;
                    default: bits = 16'h0000;
                endcase
            end
            8'h69: begin  // 'i'
                case (row)
                    4'd0 : bits = 16'h0C00;
                    4'd1 : bits = 16'h0C00;
                    4'd2 : bits = 16'h0000;
                    4'd3 : bits = 16'h0000;
                    4'd4 : bits = 16'h0C00;
                    4'd5 : bits = 16'h0C00;
                    4'd6 : bits = 16'h0C00;
                    4'd7 : bits = 16'h0C00;
                    4'd8 : bits = 16'h0C00;
                    4'd9 : bits = 16'h0C00;
                    4'd10: bits = 16'h0C00;
                    4'd11: bits = 16'h0C00;
                    4'd12: bits = 16'h0C00;
                    4'd13: bits = 16'h0C00;
                    4'd14: bits = 16'h0C00;
                    4'd15: bits = 16'h0C00;
                    default: bits = 16'h0000;
                endcase
            end
            8'h6E: begin  // 'n'
                case (row)
                    4'd0 : bits = 16'h0000;
                    4'd1 : bits = 16'h0000;
                    4'd2 : bits = 16'h0000;
                    4'd3 : bits = 16'h0000;
                    4'd4 : bits = 16'h0FF0;
                    4'd5 : bits = 16'h0FF0;
                    4'd6 : bits = 16'h0F0C;
                    4'd7 : bits = 16'h0F0C;
                    4'd8 : bits = 16'h0C0C;
                    4'd9 : bits = 16'h0C0C;
                    4'd10: bits = 16'h0C0C;
                    4'd11: bits = 16'h0C0C;
                    4'd12: bits = 16'h0C0C;
                    4'd13: bits = 16'h0C0C;
                    4'd14: bits = 16'h0C0C;
                    4'd15: bits = 16'h0C0C;
                    default: bits = 16'h0000;
                endcase
            end
            8'h2E: begin  // '.'
                case (row)
                    4'd0 : bits = 16'h0000;
                    4'd1 : bits = 16'h0000;
                    4'd2 : bits = 16'h0000;
                    4'd3 : bits = 16'h0000;
                    4'd4 : bits = 16'h0000;
                    4'd5 : bits = 16'h0000;
                    4'd6 : bits = 16'h0000;
                    4'd7 : bits = 16'h0000;
                    4'd8 : bits = 16'h0000;
                    4'd9 : bits = 16'h0000;
                    4'd10: bits = 16'h0000;
                    4'd11: bits = 16'h0000;
                    4'd12: bits = 16'h0000;
                    4'd13: bits = 16'h0000;
                    4'd14: bits = 16'h3000;
                    4'd15: bits = 16'h3000;
                    default: bits = 16'h0000;
                endcase
            end
            default: bits = 16'h0000;
        endcase
    end
endmodule
