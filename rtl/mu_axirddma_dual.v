`timescale 1ns / 1ps
`default_nettype none
`include "mu_defines.vh"
//
// mu_axirddma.v: Reusable AXI read-only DMA module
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
module mu_axirddma_dual #(
    parameter AXI_AW = 32,
    parameter AXI_DW = 64
) (
    input  wire                 clk,    // Clock
    input  wire                 rst,    // Synchronous reset active high
    // AXI master port
    /* verilator lint_off UNUSEDSIGNAL */
    `AXI_MASTER_IF_NAMED(m0_, AXI_AW, AXI_DW, 1),
    `AXI_MASTER_IF_NAMED(m1_, AXI_AW, AXI_DW, 1),
    /* verilator lint_on UNUSEDSIGNAL */
    // Data output
    output wire [AXI_DW*2-1:0]  rd_dout,
    output wire                 rd_valid,
    input  wire                 rd_ready,
    // Control
    input  wire [AXI_AW-1:0]    ctl_startaddr,
    input  wire [AXI_AW-1:0]    ctl_endaddr,
    input  wire [7:0]           ctl_burstlen,
    input  wire [7:0]           ctl_maxinflight,
    input  wire                 ctl_trigger,
    output reg                  ctl_busy,
    output reg                  ctl_error
);

    localparam ARSIZE = $clog2(AXI_DW / 8); // Pick data bus width

    // Tieoff AXI AW/W/B channel, not used
    assign m0_axi_awid = 'd0;
    assign m0_axi_awaddr = 'd0;
    assign m0_axi_awlen = 'd0;
    assign m0_axi_awsize = 'd0;
    assign m0_axi_awburst = 'd0;
    assign m0_axi_awvalid = 'd0;
    assign m0_axi_wdata = 'd0;
    assign m0_axi_wstrb = 'd0;
    assign m0_axi_wlast = 'd0;
    assign m0_axi_wvalid = 'd0;
    assign m0_axi_bready = 'd0;

    assign m1_axi_awid = 'd0;
    assign m1_axi_awaddr = 'd0;
    assign m1_axi_awlen = 'd0;
    assign m1_axi_awsize = 'd0;
    assign m1_axi_awburst = 'd0;
    assign m1_axi_awvalid = 'd0;
    assign m1_axi_wdata = 'd0;
    assign m1_axi_wstrb = 'd0;
    assign m1_axi_wlast = 'd0;
    assign m1_axi_wvalid = 'd0;
    assign m1_axi_bready = 'd0;

    reg [AXI_AW-1:0] next_addr;
    reg reachend_issue;
    reg port_select;

    reg [AXI_AW-1:0] araddr0;
    reg [AXI_AW-1:0] araddr1;
    reg arvalid0;
    reg arvalid1;

    assign m0_axi_arid = 'd0; // This module doesn't use ID
    assign m0_axi_araddr = araddr0;
    assign m0_axi_arlen = ctl_burstlen - 'd1;
    assign m0_axi_arsize = ARSIZE[2:0];
    assign m0_axi_arburst = `AXI_BURST_INCR;
    assign m0_axi_arvalid = arvalid0;

    assign m1_axi_arid = 'd0; // This module doesn't use ID
    assign m1_axi_araddr = araddr1;
    assign m1_axi_arlen = ctl_burstlen - 'd1;
    assign m1_axi_arsize = ARSIZE[2:0];
    assign m1_axi_arburst = `AXI_BURST_INCR;
    assign m1_axi_arvalid = arvalid1;

    wire pair_valid = m0_axi_rvalid && m1_axi_rvalid;
    wire pair_ready = pair_valid && rd_ready;

    assign rd_dout = {m1_axi_rdata, m0_axi_rdata};
    assign rd_valid = pair_valid;
    assign m0_axi_rready = pair_ready;
    assign m1_axi_rready = pair_ready;

    reg [7:0] inflight;

    wire arhandshake0 = m0_axi_arvalid && m0_axi_arready;
    wire arhandshake1 = m1_axi_arvalid && m1_axi_arready;
    wire rburstfinish0 = pair_ready && m0_axi_rlast;
    wire rburstfinish1 = pair_ready && m1_axi_rlast;
    wire [1:0] ar_inc = {1'b0, arhandshake0} + {1'b0, arhandshake1};
    wire [1:0] r_dec = {1'b0, rburstfinish0} + {1'b0, rburstfinish1};
    wire [8:0] slots_used = {1'b0, inflight} + {{8{1'b0}}, arvalid0} + {{8{1'b0}}, arvalid1};
    wire [8:0] inflight_limit = {1'b0, ctl_maxinflight};
    /* verilator lint_off WIDTHEXPAND */
    wire [AXI_AW-1:0] araddr_next;
    assign araddr_next = next_addr + {ctl_burstlen, {ARSIZE{1'b0}}};
    /* verilator lint_on WIDTHEXPAND */
    wire next_reached = araddr_next == ctl_endaddr;
    
    always @(posedge clk) begin
        if (!ctl_busy) begin
            // Not currently active
            if (ctl_trigger) begin
               inflight <= 'd0;
               next_addr <= ctl_startaddr;
               reachend_issue <= (ctl_startaddr == ctl_endaddr);
               araddr0 <= ctl_startaddr;
               araddr1 <= ctl_startaddr;
               arvalid0 <= 1'b0;
               arvalid1 <= 1'b0;
               port_select <= 1'b0;
               ctl_busy <= 1'b1;
               ctl_error <= 1'b0; 
            end
        end
        else begin
            // Currently active

            // Finish handshake
            if (arhandshake0)
                arvalid0 <= 1'b0;
            if (arhandshake1)
                arvalid1 <= 1'b0;

            // Generate new requests, prefer alternating ports for balance
            if (!reachend_issue && (slots_used < inflight_limit)) begin
                if ((!arvalid0) || (!arvalid1)) begin
                    if (!arvalid0 && ((port_select == 1'b0) || arvalid1)) begin
                        araddr0 <= next_addr;
                        arvalid0 <= 1'b1;
                        next_addr <= araddr_next;
                        if (next_reached)
                            reachend_issue <= 1'b1;
                        port_select <= 1'b1;
                    end
                    else if (!arvalid1) begin
                        araddr1 <= next_addr;
                        arvalid1 <= 1'b1;
                        next_addr <= araddr_next;
                        if (next_reached)
                            reachend_issue <= 1'b1;
                        port_select <= 1'b0;
                    end
                end
            end

            // Update inflight counter
            inflight <= inflight + ar_inc - r_dec;

            // Check accepted response
            if (rburstfinish0) begin
                if (m0_axi_rresp != `AXI_RESP_OKAY)
                    ctl_error <= 1'b1;
            end
            if (rburstfinish1) begin
                if (m1_axi_rresp != `AXI_RESP_OKAY)
                    ctl_error <= 1'b1;
            end

            // Check end condition
            if (reachend_issue && (inflight == 'd0) && !arvalid0 && !arvalid1)
                ctl_busy <= 1'b0;
        end

        if (rst) begin
            next_addr <= 'd0;
            reachend_issue <= 1'b0;
            araddr0 <= 'd0;
            araddr1 <= 'd0;
            arvalid0 <= 1'b0;
            arvalid1 <= 1'b0;
            port_select <= 1'b0;
            inflight <= 'd0;
            ctl_busy <= 1'b0;
            ctl_error <= 1'b0;
        end
    end

endmodule

`default_nettype wire
