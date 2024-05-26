`timescale 1ns / 1ps
`default_nettype none
`include "mu_defines.vh"
//
// mu_dcif.v: Digital camera interface controller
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
module mu_dcif #(
    parameter AXI_AW = 32,
    parameter AXI_DW = 64   // This module only works with 64-bit wide DW
) (
    input  wire         clk,        // Clock
    input  wire         clk_pix,    // Pixel clock
    input  wire         rst,
    input  wire         rst_pix,
    // APB device port for register access
    `APB_SLAVE_IF,
    // AXI host port for direct memory access
    `AXI_MASTER_IF(AXI_AW, AXI_DW, 1), // Doesn't really need ID
    // Camera interface
    input  wire [13:0]  dvp_d,
    input  wire         dvp_hsync,
    input  wire         dvp_vsync,
    input  wire         dvp_pclk
);



endmodule

`default_nettype wire
