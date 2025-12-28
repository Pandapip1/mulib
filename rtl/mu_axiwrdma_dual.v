`timescale 1ns / 1ps
`default_nettype none
`include "mu_defines.vh"
//
// mu_axiwrdma.v: Reusable AXI write-only DMA module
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
module mu_axiwrdma_dual #(
    parameter AXI_AW = 32,
    parameter AXI_DW = 64   // This module only works with 64-bit wide DW
) (
    input  wire                 clk,    // Clock
    input  wire                 rst,    // Synchronous reset active high
    // AXI master port
    /* verilator lint_off UNUSEDSIGNAL */
    `AXI_MASTER_IF_NAMED(m0_, AXI_AW, AXI_DW, 1),
    `AXI_MASTER_IF_NAMED(m1_, AXI_AW, AXI_DW, 1),
    /* verilator lint_on UNUSEDSIGNAL */
    // Data input (matches dual-port reader output)
    input  wire [AXI_DW*2-1:0]  wr_din,
    input  wire                 wr_valid,
    output wire                 wr_ready,
    // Control
    input  wire [AXI_AW-1:0]    ctl_startaddr,
    input  wire [AXI_AW-1:0]    ctl_endaddr,
    input  wire [7:0]           ctl_burstlen,
    input  wire [7:0]           ctl_maxinflight,
    input  wire                 ctl_trigger,
    output reg                  ctl_busy,
    output reg                  ctl_error
);

    localparam AWSIZE = $clog2(AXI_DW / 8);
    localparam BEATCNT_W = 16; // Enough for 255 bursts of 255 beats

    // Tie off AR/R channels, write path only
    assign m0_axi_arid = 'd0;
    assign m0_axi_araddr = 'd0;
    assign m0_axi_arlen = 'd0;
    assign m0_axi_arsize = 'd0;
    assign m0_axi_arburst = 'd0;
    assign m0_axi_arvalid = 'd0;
    assign m0_axi_rready = 'd0;

    assign m1_axi_arid = 'd0;
    assign m1_axi_araddr = 'd0;
    assign m1_axi_arlen = 'd0;
    assign m1_axi_arsize = 'd0;
    assign m1_axi_arburst = 'd0;
    assign m1_axi_arvalid = 'd0;
    assign m1_axi_rready = 'd0;

    // Address scheduler shared between the two ports
    reg [AXI_AW-1:0] next_addr;
    reg reachend_issue;
    reg port_select;
    reg [AXI_AW-1:0] awaddr0;
    reg [AXI_AW-1:0] awaddr1;
    reg awvalid0;
    reg awvalid1;

    assign m0_axi_awid = 'd0;
    assign m0_axi_awaddr = awaddr0;
    assign m0_axi_awlen = ctl_burstlen - 'd1;
    assign m0_axi_awsize = AWSIZE[2:0];
    assign m0_axi_awburst = `AXI_BURST_INCR;
    assign m0_axi_awvalid = awvalid0;

    assign m1_axi_awid = 'd0;
    assign m1_axi_awaddr = awaddr1;
    assign m1_axi_awlen = ctl_burstlen - 'd1;
    assign m1_axi_awsize = AWSIZE[2:0];
    assign m1_axi_awburst = `AXI_BURST_INCR;
    assign m1_axi_awvalid = awvalid1;

    // Track outstanding bursts and beat positions
    reg [7:0] inflight;
    reg [BEATCNT_W-1:0] lane0_beats_pending;
    reg [BEATCNT_W-1:0] lane1_beats_pending;
    reg [7:0] lane0_beat_idx;
    reg [7:0] lane1_beat_idx;

    wire awhandshake0 = m0_axi_awvalid && m0_axi_awready;
    wire awhandshake1 = m1_axi_awvalid && m1_axi_awready;
    wire [BEATCNT_W-1:0] burstlen_ext = {{(BEATCNT_W-8){1'b0}}, ctl_burstlen};
    wire lane0_has_credit = (lane0_beats_pending != 'd0);
    wire lane1_has_credit = (lane1_beats_pending != 'd0);
    wire [7:0] burstlen_m1 = ctl_burstlen - 'd1;
    wire lane0_last = (lane0_beat_idx == burstlen_m1);
    wire lane1_last = (lane1_beat_idx == burstlen_m1);
    wire pair_ready = ctl_busy && lane0_has_credit && lane1_has_credit &&
                      m0_axi_wready && m1_axi_wready;
    wire pair_fire = wr_valid && pair_ready;
    wire wburstfinish0 = pair_fire && lane0_last;
    wire wburstfinish1 = pair_fire && lane1_last;
    wire [1:0] aw_inc = {1'b0, awhandshake0} + {1'b0, awhandshake1};
    wire [1:0] w_dec = {1'b0, wburstfinish0} + {1'b0, wburstfinish1};
    wire [8:0] slots_used = {1'b0, inflight} + {{8{1'b0}}, awvalid0} + {{8{1'b0}}, awvalid1};
    wire [8:0] inflight_limit = {1'b0, ctl_maxinflight};
    /* verilator lint_off WIDTHEXPAND */
    wire [AXI_AW-1:0] awaddr_next = next_addr + {ctl_burstlen, {AWSIZE{1'b0}}};
    /* verilator lint_on WIDTHEXPAND */
    wire next_reached = awaddr_next == ctl_endaddr;

    assign wr_ready = pair_ready;

    // W channel drive (one data pair per handshake)
    assign m0_axi_wvalid = pair_fire;
    assign m0_axi_wdata = wr_din[AXI_DW-1:0];
    assign m0_axi_wstrb = {(AXI_DW / 8){1'b1}};
    assign m0_axi_wlast = pair_fire && lane0_last;

    assign m1_axi_wvalid = pair_fire;
    assign m1_axi_wdata = wr_din[AXI_DW*2-1:AXI_DW];
    assign m1_axi_wstrb = {(AXI_DW / 8){1'b1}};
    assign m1_axi_wlast = pair_fire && lane1_last;

    assign m0_axi_bready = 1'b1;
    assign m1_axi_bready = 1'b1;

    // Control/state machine
    always @(posedge clk) begin
        if (!ctl_busy) begin
            if (ctl_trigger) begin
                inflight <= 'd0;
                next_addr <= ctl_startaddr;
                reachend_issue <= (ctl_startaddr == ctl_endaddr);
                awaddr0 <= ctl_startaddr;
                awaddr1 <= ctl_startaddr;
                awvalid0 <= 1'b0;
                awvalid1 <= 1'b0;
                port_select <= 1'b0;
                lane0_beats_pending <= 'd0;
                lane1_beats_pending <= 'd0;
                lane0_beat_idx <= 'd0;
                lane1_beat_idx <= 'd0;
                ctl_busy <= 1'b1;
                ctl_error <= 1'b0;
            end
        end
        else begin
            if (awhandshake0)
                awvalid0 <= 1'b0;
            if (awhandshake1)
                awvalid1 <= 1'b0;

            if (!reachend_issue && (slots_used < inflight_limit)) begin
                if (!awvalid0 || !awvalid1) begin
                    if (!awvalid0 && ((port_select == 1'b0) || awvalid1)) begin
                        awaddr0 <= next_addr;
                        awvalid0 <= 1'b1;
                        next_addr <= awaddr_next;
                        if (next_reached)
                            reachend_issue <= 1'b1;
                        port_select <= 1'b1;
                    end
                    else if (!awvalid1) begin
                        awaddr1 <= next_addr;
                        awvalid1 <= 1'b1;
                        next_addr <= awaddr_next;
                        if (next_reached)
                            reachend_issue <= 1'b1;
                        port_select <= 1'b0;
                    end
                end
            end

            inflight <= inflight + aw_inc - w_dec;

            if (pair_fire) begin
                if (lane0_last)
                    lane0_beat_idx <= 'd0;
                else
                    lane0_beat_idx <= lane0_beat_idx + 'd1;
                if (lane1_last)
                    lane1_beat_idx <= 'd0;
                else
                    lane1_beat_idx <= lane1_beat_idx + 'd1;
            end

            case ({pair_fire, awhandshake0})
                2'b01: lane0_beats_pending <= lane0_beats_pending + burstlen_ext;
                2'b10: lane0_beats_pending <= lane0_beats_pending - 'd1;
                2'b11: lane0_beats_pending <= lane0_beats_pending + burstlen_ext - 'd1;
                default: ;
            endcase
            case ({pair_fire, awhandshake1})
                2'b01: lane1_beats_pending <= lane1_beats_pending + burstlen_ext;
                2'b10: lane1_beats_pending <= lane1_beats_pending - 'd1;
                2'b11: lane1_beats_pending <= lane1_beats_pending + burstlen_ext - 'd1;
                default: ;
            endcase

            if (m0_axi_bvalid && m0_axi_bready && (m0_axi_bresp != `AXI_RESP_OKAY))
                ctl_error <= 1'b1;
            if (m1_axi_bvalid && m1_axi_bready && (m1_axi_bresp != `AXI_RESP_OKAY))
                ctl_error <= 1'b1;

            if (reachend_issue && (inflight == 'd0) && !awvalid0 && !awvalid1 &&
                (lane0_beats_pending == 'd0) && (lane1_beats_pending == 'd0)) begin
                ctl_busy <= 1'b0;
            end
        end

        if (rst) begin
            next_addr <= 'd0;
            reachend_issue <= 1'b0;
            awaddr0 <= 'd0;
            awaddr1 <= 'd0;
            awvalid0 <= 1'b0;
            awvalid1 <= 1'b0;
            port_select <= 1'b0;
            inflight <= 'd0;
            lane0_beats_pending <= 'd0;
            lane1_beats_pending <= 'd0;
            lane0_beat_idx <= 'd0;
            lane1_beat_idx <= 'd0;
            ctl_busy <= 1'b0;
            ctl_error <= 1'b0;
        end
    end

endmodule

`default_nettype wire
