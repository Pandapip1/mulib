`timescale 1ns / 1ps
`default_nettype none
`include "mu_defines.vh"
//
// mu_dphy_7series.v: MIPI D-PHY implementation on 7-series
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
module mu_dphy_7series #(
    parameter LANES = 2
) (
    input  wire                 clk,
    input  wire                 ddr_bit_clk_serdes,
    input  wire                 ddr_bit_clk_output,
    input  wire                 rst,
    input  wire                 hsck_ten,
    input  wire                 hsdat_ten,
    input  wire [LANES*8-1:0]   dat,
    output wire                 dsi_hs_cp,
    output wire                 dsi_hs_cn,
    output wire [LANES-1:0]     dsi_hs_dp,
    output wire [LANES-1:0]     dsi_hs_dn
);

    // Clock output
    wire clk_q;
    ODDR #(
        .DDR_CLK_EDGE("OPPOSITE_EDGE"),
        .INIT(0),
        .SRTYPE("SYNC")
    ) clk_oddr (
        .Q(clk_q),
        .C(ddr_bit_clk_output),
        .CE(1),
        .D1(1),
        .D2(0),
        .R(0),
        .S(0)
    );

    OBUFTDS obuf_clk (
        .O(dsi_hs_cp),
        .OB(dsi_hs_cn),
        .I(clk_q),
        .T(hsck_ten)
    );

    genvar i;
    generate for (i = 0; i < LANES; i = i + 1) begin
        wire dat_q;
        // Data output
        OSERDESE2 #(
            .DATA_WIDTH(8),
            .TRISTATE_WIDTH(1),
            .DATA_RATE_OQ("DDR"),
            .DATA_RATE_TQ("SDR"),
            .SERDES_MODE("MASTER")
        ) data_serdes (
            .OQ(dat_q),
            .OCE(1'b1),
            .CLK(ddr_bit_clk_serdes),
            .RST(rst),
            .CLKDIV(clk),
            .D8(dat[lanes*8+7]),
            .D7(dat[lanes*8+6]),
            .D6(dat[lanes*8+5]),
            .D5(dat[lanes*8+4]),
            .D4(dat[lanes*8+3]),
            .D3(dat[lanes*8+2]),
            .D2(dat[lanes*8+1]),
            .D1(dat[lanes*8+0]),
            .TQ(),
            .T1(1'b0),
            .T2(1'b0),
            .T3(1'b0),
            .T4(1'b0),
            .TCE(1'b1),
            .TBYTEIN(1'b0),
            .TBYTEOUT(),
            .OFB(),
            .TFB(),
            .SHIFTOUT1(),
            .SHIFTOUT2(),
            .SHIFTIN1(1'b0),
            .SHIFTIN2(1'b0)
        );

        OBUFTDS obuf_clk (
            .O(dsi_hs_dp[i]),
            .OB(dsi_hs_dn[i]),
            .I(dat_q),
            .T(hsdat_ten)
        );
    end endgenerate

endmodule
