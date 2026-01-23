`timescale 1ns / 1ps
`default_nettype none
//
// mu_rom_2r.v: Dual port ROM model
//
// Copyright 2024 Wenting Zhang <zephray@outlook.com>
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in
// all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.
//

module mu_rom_2r #(
    parameter AW = 12,
    parameter DW = 8,
    parameter INIT_FILE = ""
) (
    input wire clka,
    input wire [AW-1:0] addra,
    output wire [DW-1:0] douta,
    input wire clkb,
    input wire [AW-1:0] addrb,
    output wire [DW-1:0] doutb
);

    localparam MEMORY_SIZE = (2 ** AW) * DW;

    xpm_memory_dprom #(
        .ADDR_WIDTH_A(AW),                          // DECIMAL
        .ADDR_WIDTH_B(AW),                          // DECIMAL
        .AUTO_SLEEP_TIME(0),                        // DECIMAL: Disabled
        .CASCADE_HEIGHT(0),                         // DECIMAL: Disabled
        .CLOCKING_MODE("independent_clock"),        // String
        .ECC_MODE("no_ecc"),                        // String: Disabled
        .MEMORY_INIT_FILE(INIT_FILE),               // String
        .MEMORY_INIT_PARAM("0"),                    // String
        .MEMORY_OPTIMIZATION("true"),               // String
        .MEMORY_PRIMITIVE("auto"),                  // String
        .MEMORY_SIZE(MEMORY_SIZE),                  // DECIMAL
        .MESSAGE_CONTROL(0),                        // DECIMAL
        .READ_DATA_WIDTH_A(DW),                     // DECIMAL
        .READ_DATA_WIDTH_B(DW),                     // DECIMAL
        .READ_LATENCY_A(1),                         // DECIMAL
        .READ_LATENCY_B(1),                         // DECIMAL
        .READ_RESET_VALUE_A("0"),                   // String
        .READ_RESET_VALUE_B("0"),                   // String
        .RST_MODE_A("SYNC"),                        // String
        .RST_MODE_B("SYNC"),                        // String
        .SIM_ASSERT_CHK(0),                         // DECIMAL: Disabled
        .USE_MEM_INIT(1),                           // DECIMAL
        .USE_MEM_INIT_MMI(0),                       // DECIMAL: Disabled
        .WAKEUP_TIME("disable_sleep")               // String: Disabled
    )
    xpm_memory_dprom_inst (
        .dbiterra(),                                // 1-bit output: Not used (ECC disabled)
        .dbiterrb(),                                // 1-bit output: Not used (ECC disabled)
        .douta(douta),                              // READ_DATA_WIDTH_A-bit output: Data output for port A
        .doutb(doutb),                              // READ_DATA_WIDTH_B-bit output: Data output for port B
        .sbiterra(),                                // 1-bit output: Not used (ECC disabled)
        .sbiterrb(),                                // 1-bit output: Not used (ECC disabled)
        .addra(addra),                              // ADDR_WIDTH_A-bit input: Address for port A
        .addrb(addrb),                              // ADDR_WIDTH_B-bit input: Address for port B
        .clka(clka),                                // 1-bit input: Clock signal for port A
        .clkb(clkb),                                // 1-bit input: Clock signal for port B
        .ena(1'b1),                                 // 1-bit input: Memory enable for port A (always enabled)
        .enb(1'b1),                                 // 1-bit input: Memory enable for port B (always enabled)
        .injectdbiterra(1'b0),                      // 1-bit input: Not used (ECC disabled)
        .injectdbiterrb(1'b0),                      // 1-bit input: Not used (ECC disabled)
        .injectsbiterra(1'b0),                      // 1-bit input: Not used (ECC disabled)
        .injectsbiterrb(1'b0),                      // 1-bit input: Not used (ECC disabled)
        .regcea(1'b1),                              // 1-bit input: Clock enable for output register (always enabled)
        .regceb(1'b1),                              // 1-bit input: Clock enable for output register (always enabled)
        .rsta(1'b0),                                // 1-bit input: Reset for port A output (not used)
        .rstb(1'b0),                                // 1-bit input: Reset for port B output (not used)
        .sleep(1'b0)                                // 1-bit input: Sleep mode (disabled)
    );


endmodule

