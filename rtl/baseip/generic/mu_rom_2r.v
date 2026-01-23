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

    mu_ram_2rw #(
        .AW(AW),
        .DW(DW),
        .INITIALIZE(1),
        .INIT_FILE(INIT_FILE)
    ) ram (
        .clka(clka),
        .wea(1'b0),
        .addra(addra),
        .dina({DW{1'b0}}),
        .douta(douta),
        .clkb(clkb),
        .web(1'b0),
        .addrb(addrb),
        .dinb({DW{1'b0}}),
        .doutb(doutb)
    );

endmodule
