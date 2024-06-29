`timescale 1ns / 1ps
`default_nettype none
`include "mu_defines.vh"
//
// mu_dsilite.v: Very basic DSI display controller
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
module mu_dsilite #(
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
	// Display interface
    input  wire         dpi_ext_vsync,
    // DSI LP, to IO mux
    output reg          dsi_lp_cp,
    output reg          dsi_lp_cn,
    output reg  [1:0]   dsi_lp_dp,
    output reg  [1:0]   dsi_lp_dn,
    // DSI HS, to HS serializer / PHY
    output wire [15:0]  dsi_hs_dat,
    output wire         dsi_hsck_ten,
    output wire         dsi_hsdat_ten
);

    localparam DDIF_REG_PCTL        = 16'h0;
    localparam DDIF_REG_DMACTL      = 16'h4;
    localparam DDIF_REG_VPORCH      = 16'h10;
    localparam DDIF_REG_VACT        = 16'h14;
    localparam DDIF_REG_HPORCH      = 16'h18;
    localparam DDIF_REG_HACT        = 16'h1C;
    localparam DDIF_REG_STARTADDR_L = 16'h20;
    localparam DDIF_REG_ENDADDR_L   = 16'h28;

    /* verilator lint_off UNUSEDSIGNAL */
    reg [19:0] ddif_pctl;
    reg [15:0] ddif_dmactl;
    reg [23:0] ddif_vporch;
    reg [11:0] ddif_vact;
    reg [23:0] ddif_hporch;
    reg [11:0] ddif_hact;
    reg [31:0] ddif_startaddr_l;
    reg [31:0] ddif_endaddr_l;
    /* verilator lint_on UNUSEDSIGNAL */

    // APB Access
    always @(posedge clk) begin
        if (s_apb_penable && s_apb_pwrite && s_apb_psel) begin
            case (s_apb_paddr[15:0])
            DDIF_REG_PCTL: ddif_pctl <= s_apb_pwdata[19:0];
            DDIF_REG_DMACTL: ddif_dmactl <= s_apb_pwdata[15:0];
            DDIF_REG_VPORCH: ddif_vporch <= s_apb_pwdata[23:0];
            DDIF_REG_VACT: ddif_vact <= s_apb_pwdata[11:0];
            DDIF_REG_HPORCH: ddif_hporch <= s_apb_pwdata[23:0];
            DDIF_REG_HACT: ddif_hact <= s_apb_pwdata[11:0];
            DDIF_REG_STARTADDR_L: ddif_startaddr_l <= s_apb_pwdata;
            DDIF_REG_ENDADDR_L: ddif_endaddr_l <= s_apb_pwdata;
            default: ; // nothing
            endcase
        end

        if (rst) begin
            ddif_pctl <= 20'd0;
            ddif_dmactl <= 16'd0;
        end
    end

    assign s_apb_pready = 1'b1;
    reg [31:0] reg_rd;
    always @(*) begin
        case (s_apb_paddr[15:0])
        DDIF_REG_PCTL: reg_rd = {12'd0, ddif_pctl};
        DDIF_REG_DMACTL: reg_rd = {16'd0, ddif_dmactl};
        DDIF_REG_VPORCH: reg_rd = {8'd0, ddif_vporch};
        DDIF_REG_VACT: reg_rd = {20'd0, ddif_vact};
        DDIF_REG_HPORCH: reg_rd = {8'd0, ddif_hporch};
        DDIF_REG_HACT: reg_rd = {20'd0, ddif_hact};
        DDIF_REG_STARTADDR_L: reg_rd = ddif_startaddr_l;
        DDIF_REG_STARTADDR_H: reg_rd = ddif_startaddr_h;
        DDIF_REG_ENDADDR_L: reg_rd = ddif_endaddr_l;
        DDIF_REG_ENDADDR_H: reg_rd = ddif_endaddr_h;
        default: reg_rd = 32'hdeadbeef;
        endcase
    end
    assign s_apb_prdata = reg_rd;

    // Register fields
    // Fields used in clk domain
    wire dc_swap_32b = ddif_pctl[2]; // 0 - low 32b first, 1 - high 32b first
    wire dc_swap_rgbx = ddif_pctl[3]; // 0 - xrgb, 1 - rgbx
    wire dc_swap_bgr = ddif_pctl[4]; // 0 - rgb, 1 - bgr
    wire [7:0] ctl_burstlen = ddif_dmactl[7:0];
    wire [7:0] ctl_maxinflight = ddif_dmactl[15:8];

    // Fields used in clk_pix domain
    wire [19:0] ddif_pctl_clk_pix;
    mu_dbsync #(20) pctl_sync (clk_pix, epdif_pctl, epdif_pctl_clk_pix);
    wire tgen_en = ddif_pctl_clk_pix[0];
    wire tgen_use_ext_vsync = ddif_pctl_clk_pix[1];
    wire [7:0] tgen_ext_vsync_delay = ddif_pctl_clk_pix[15:8];

    parameter HBP = 7'd10;
    parameter HFP = 7'd10;
    parameter HACT = 12'd480;
    parameter HACT_CYC = HACT / 2;
    parameter HACT_BYTES = HACT * 3;
    parameter BLKL_CYC = HBP + HFP + HACT * 3 / 2; 
    parameter VBP = 7'd10;
    parameter VFP = 7'd10;
    parameter VACT = 12'd480;

    // DMA Data output
    wire [AXI_DW-1:0] dmard_dout;
    wire dmard_valid;
    wire dmard_ready;
    // DMA Control
    wire [AXI_AW-1:0] ctl_startaddr;
    wire [AXI_AW-1:0] ctl_endaddr;
    generate
        if (AXI_AW > 32) begin: gen_addr_64
            assign ctl_startaddr =
                {ddif_startaddr_h[AXI_AW-32-1:0], ddif_startaddr_l};
            assign ctl_endaddr =
                {ddif_endaddr_h[AXI_AW-32-1:0], ddif_endaddr_l};
        end
        else begin: gen_addr_32
            assign ctl_startaddr = ddif_startaddr_l[AXI_AW-1:0];
            assign ctl_endaddr = ddif_endaddr_l[AXI_AW-1:0];
        end
    endgenerate

    reg ctl_trigger; // internal DMA trigger
    wire ctl_busy;
    wire ctl_error;

    wire ctl_trigger_apb_clk;
    mu_dsync trigger_sync (clk, ctl_trigger, ctl_trigger_apb_clk);

    mu_axirddma mu_axirddma (
        .clk(clk),
        .rst(rst),
        `AXI_CONN(m_, m_),
        // Data output
        .rd_dout(dmard_dout),
        .rd_valid(dmard_valid),
        .rd_ready(dmard_ready),
        // Control
        .ctl_startaddr(ctl_startaddr),
        .ctl_endaddr(ctl_endaddr),
        .ctl_burstlen(ctl_burstlen),
        .ctl_maxinflight(ctl_maxinflight),
        .ctl_trigger(ctl_trigger_apb_clk),
        .ctl_busy(ctl_busy),
        .ctl_error(ctl_error)
    ); 

    wire [23:0] p1h = dc_swap_rgbx ? dmard_dout[63:40] : dmard_dout[55:32];
    wire [23:0] p1l = dc_swap_rgbx ? dmard_dout[31:8] : dmard_dout[23:0];
    wire [23:0] p2h = dc_swap_bgr ? {p1h[7:0], p1h[15:8], p1h[23:16]} : p1h;
    wire [23:0] p2l = dc_swap_bgr ? {p1l[7:0], p1l[15:8], p1l[23:16]} : p1l;
    wire [47:0] dmard_pix = dc_swap_32b ? {p2h, p2l} : {p2l, p2h};

    wire [23:0] dmapix_data;
    wire dmapix_valid;
    wire dmapix_ready;
    mu_widthadapt_2_to_1 #(
        .IW(48),
        .OW(24)
    ) pix_width_adapt (
        .clk(clk),
        .rst(rst),
        // Incoming port
        .wr_data(dmard_pix),
        .wr_valid(dmard_valid),
        .wr_ready(dmard_ready),
        // Outgoing port
        .rd_data(dmapix_data),
        .rd_valid(dmapix_valid),
        .rd_ready(dmapix_ready)
    );

    reg scan_fifo_ready;
    wire [23:0] scan_pixel;

    wire scan_fifo_valid;
    mu_fifo_async #(.DW(24), .DEPTH(512)) pixel_fifo (
        .wr_clk(clk),
        .wr_nreset(!rst),
        .wr_din(dmapix_data),
        .wr_valid(dmapix_valid),
        .wr_ready(dmapix_ready),
        .wr_full(),
        .rd_clk(clk_pix),
        .rd_nreset(!rst_pix),
        .rd_dout(scan_pixel),
        .rd_ready(scan_fifo_ready),
        .rd_valid(scan_fifo_valid)
    );

    // Timing and Packet Gen
    localparam DSI_VSYNC_START  = 8'h01;
    localparam DSI_VSYNC_END    = 8'h11;
    localparam DSI_HSYNC_START  = 8'h21;
    localparam DSI_HSYNC_END    = 8'h31;
    localparam DSI_BLANKING     = 8'h19;
    localparam DSI_PIXEL_24BPP  = 8'h3e;
    localparam DSI_END_OF_XMIT  = 8'h08;

    localparam DSI_SYNC_WORD    = 8'b00011101;

    parameter DSI_LP_BIT_LEN    = 12'd16;
    parameter DSI_LP_MIN_WAIT   = 12'd16;
    parameter DSI_HS_EXIT_DELAY = 12'd2;

    reg [15:0] dsi_outbuf; // Lower: lane 0 (DI), higher: lane 1 (WC LSB)
    reg [7:0] dsi_par2buf; // WC MSB
    wire [7:0] dsi_ecc;
    reg dsi_d_hsen;
    reg dsi_c_hsen;

    reg [11:0] scan_v_cnt;
    reg [11:0] scan_h_cnt;

    reg pkt_is_pix;
    reg [11:0] data_cnt;

    reg [3:0] scan_state;
    localparam SCAN_IDLE = 4'd0;
    localparam SCAN_CLK_HS_01 = 4'd1;
    localparam SCAN_CLK_HS_00 = 4'd2;
    localparam SCAN_DAT_LP_WAIT = 4'd3;
    localparam SCAN_DAT_HS_01 = 4'd4;
    localparam SCAN_DAT_HS_00 = 4'd5;
    localparam SCAN_DAT_HS_WAIT = 4'd6;
    localparam SCAN_DAT_HS_PKT1 = 4'd7;
    localparam SCAN_DAT_HS_PKT2 = 4'd8;
    localparam SCAN_DAT_HS_BLK = 4'd9;
    localparam SCAN_DAT_HS_PIX1 = 4'd10; // 3 cycles 2 pixels
    localparam SCAN_DAT_HS_PIX2 = 4'd11;
    localparam SCAN_DAT_HS_PIX3 = 4'd12;
    localparam SCAN_DAT_HS_CRC = 4'd13;
    localparam SCAN_DAT_HS_EXIT = 4'd14;

    //wire scan_in_vbp = (scan_v_cnt < (vsync + vbp));
    wire scan_in_vact = (scan_v_cnt >= VBP) && (scan_v_cnt < (VBP + VACT));
    //wire scan_in_vfp = (scan_v_cnt >= (vsync + vbp + vact));

    always @(posedge clk_pix) begin
        case (scan_state)
        SCAN_IDLE: begin
            if (tgen_en) begin
                if (dsi_c_hsen) begin
                    // Clock lane already in HS,
                    scan_state <= SCAN_DAT_LP_WAIT;
                    ctl_trigger <= 1'b1;
                end
                else begin
                    // Bring clock lane into HS first
                    dsi_lp_cp <= 1'b0;
                    dsi_lp_cn <= 1'b1;
                    scan_state <= SCAN_CLK_HS_01;
                end
            end
            scan_h_cnt <= 'd0;
            scan_v_cnt <= 'd0;
        end
        SCAN_CLK_HS_01: begin
            scan_h_cnt <= scan_h_cnt + 'd1;
            if (scan_h_cnt == DSI_LP_BIT_LEN) begin
                scan_h_cnt <= 'd0;
                dsi_lp_cp <= 1'b0;
                dsi_lp_cn <= 1'b0;
                scan_state <= SCAN_CLK_HS_00;
            end
        end
        SCAN_CLK_HS_00: begin
            scan_h_cnt <= scan_h_cnt + 'd1;
            if (scan_h_cnt == DSI_LP_BIT_LEN) begin
                scan_h_cnt <= 'd0;
                dsi_c_hsen <= 1'b1;
                scan_state <= SCAN_DAT_LP_WAIT;
                ctl_trigger <= 1'b1;
            end
        end
        SCAN_DAT_LP_WAIT: begin
            scan_h_cnt <= scan_h_cnt + 'd1;
            if (scan_h_cnt == htotal - 'd1) begin
                scan_h_cnt <= 'd0;
                dsi_lp_dp <= 2'b00;
                dsi_lp_dn <= 2'b11;
                scan_state <= SCAN_DAT_HS_01;
            end
        end
        SCAN_DAT_HS_01: begin
            scan_h_cnt <= scan_h_cnt + 'd1;
            if (scan_h_cnt == DSI_LP_BIT_LEN) begin
                scan_h_cnt <= 'd0;
                dsi_lp_dp <= 2'b00;
                dsi_lp_dn <= 2'b00;
                scan_state <= SCAN_DAT_HS_00;
            end
        end
        SCAN_DAT_HS_00: begin
            scan_h_cnt <= scan_h_cnt + 'd1;
            if (scan_h_cnt == DSI_LP_BIT_LEN) begin
                scan_h_cnt <= 'd0;
                dsi_outbuf <= 'd0;
                dsi_d_hsen <= 1'b1;
                scan_state <= SCAN_DAT_HS_WAIT;
            end
        end
        SCAN_DAT_HS_WAIT: begin
            scan_h_cnt <= scan_h_cnt + 'd1;
            if (scan_h_cnt == DSI_LP_MIN_WAIT) begin
                scan_h_cnt <= 'd0;
                dsi_outbuf <= {2{DSI_SYNC_WORD}};
                scan_state <= SCAN_DAT_HS_PKT1;
            end
        end
        SCAN_DAT_HS_PKT1: begin
            scan_h_cnt <= scan_h_cnt + 'd1;
            if (scan_h_cnt == 'd0) begin
                // Always start with send a sync packet
                if (scan_v_cnt == 'd0) begin
                    // Send vsync
                    data_cnt <= 'd0;
                    pkt_is_pix <= 1'b0;
                    dsi_outbuf <= {8'd0, DSI_VSYNC_START};
                    dsi_par2buf <= 8'd0;
                end
                else begin
                    // Send hsync
                    data_cnt <= 'd0;
                    pkt_is_pix <= 1'b0;
                    dsi_outbuf <= {8'd0, DSI_HSYNC_START};
                    dsi_par2buf <= 8'd0;
                end
            end
            else begin
                // Depends on the line
                if (scan_in_vact) begin
                    // Pixel lines
                    scan_h_cnt <= scan_h_cnt + 'd1;
                    if (scan_h_cnt == 'd1) begin
                        // HBP
                        data_cnt <= HBP;
                        pkt_is_pix <= 1'b0;
                        dsi_outbuf <= {HBP[6:0], 1'b0, DSI_BLANKING};
                        dsi_par2buf <= 8'd0;
                    end
                    else if (scan_h_cnt == 'd2) begin
                        // Valid pixel
                        data_cnt <= HACT_CYC;
                        pkt_is_pix <= 1'b1;
                        dsi_outbuf <= {HACT_BYTES[7:0], DSI_BLANKING};
                        dsi_par2buf <= {4'd0, HACT_BYTES[11:0]};
                    end
                    else begin
                        // HFP
                        data_cnt <= HFP;
                        pkt_is_pix <= 1'b0;
                        dsi_outbuf <= {HFP[6:0], 1'b0, DSI_BLANKING};
                        dsi_par2buf <= 8'd0;
                        // Line also ends
                        scan_h_cnt <= 'd0;
                        scan_v_cnt <= scan_v_cnt + 'd1;
                    end
                end
                else if (scan_v_cnt == vtotal) begin
                    // Finished
                    scan_h_cnt <= 'd0;
                    data_cnt <= 'd0;
                    pkt_is_pix <= 1'b0;
                    dsi_outbuf <= {8'd0, DSI_END_OF_XMIT};
                    dsi_par2buf <= 8'd0;
                end
                else begin
                    // Normal Blanking lines
                    scan_h_cnt <= 'd0;
                    scan_v_cnt <= scan_v_cnt + 'd1;
                    data_cnt <= BLKL_CYC;
                    pkt_is_pix <= 1'b0;
                    dsi_outbuf <= {BLKL_CYC[6:0], 1'b0, DSI_BLANKING};
                    dsi_par2buf <= {3'd0, BLKL_CYC[11:7]};
                end
            end
            state <= SCAN_DAT_HS_PKT2;
        end
        SCAN_DAT_HS_PKT2: begin
            dsi_outbuf <= {dsi_ecc, dsi_par2buf};
            if (data_cnt != 'd0) begin
                // LPa, enter data phase
                if (pkt_is_pix)
                    scan_state <= SCAN_DAT_HS_PIX1;
                else
                    scan_state <= SCAN_DAT_HS_BLK;
            end
            else begin
                // SPa
                if (scan_v_cnt == vtotal) begin
                    // Exit
                    scan_state <= SCAN_DAT_HS_EXIT;
                end
                else begin
                    // send next packet
                    scan_state <= SCAN_DAT_HS_PKT1;
                end
            end
        end
        SCAN_DAT_HS_BLK: begin
            dsi_outbuf <= 'd0;
            data_cnt <= data_cnt - 'd1;
            if (data_cnt == 'd0) begin
                scan_state <= SCAN_DAT_HS_CRC;
            end
        end
        SCAN_DAT_HS_PIX1: begin
            // RG pixel 1
            dsi_outbuf <= {scan_pixel[15:8], scan_pixel[23:16]};
            dsi_par2buf <= scan_pixel[7:0];
            scan_fifo_ready <= 1'b1;
            scan_state <= SCAN_DAT_HS_PIX2;
        end
        SCAN_DAT_HS_PIX2: begin
            // BR pixel 1 2
            dsi_outbuf <= {scan_pixel[23:16], dsi_par2buf};
            scan_fifo_ready <= 1'b0;
            scan_state <= SCAN_DAT_HS_PIX3;
        end
        SCAN_DAT_HS_PIX3: begin
            // GB pixel 2
            dsi_outbuf <= {scan_pixel[7:0], scan_pixel[15:8]};
            scan_fifo_ready <= 1'b1;
            data_cnt <= data_cnt - 'd1;
            if (data_cnt == 'd0)
                scan_state <= SCAN_DAT_HS_CRC;
            else
                scan_state <= SCAN_DAT_HS_PIX1;
        end
        SCAN_DAT_HS_CRC: begin
            dsi_outbuf <= 'hFFFF; // We don't do that here
            scan_state <= SCAN_DAT_HS_PKT1;
            scan_fifo_ready <= 1'b0;
        end
        SCAN_DAT_HS_EXIT: begin
            scan_h_cnt <= scan_h_cnt + 'd1;
            if (scan_h_cnt == DSI_HS_EXIT_DELAY) begin
                dsi_d_hsen <= 1'b0;
                scan_state <= SCAN_DAT_LP_WAIT;
                scan_h_cnt <= 'd0;
            end
        end
        default: begin
            // Invalid state
            $display("Scan FSM in invalid state");
            scan_state <= SCAN_IDLE;
        end
        endcase

        if (rst) begin
            scan_state <= SCAN_IDLE;
            scan_h_cnt <= 0;
            scan_v_cnt <= 0;
            scan_fifo_ready <= 1'b0;
            dsi_d_hsen <= 1'b0;
            dsi_c_hsen <= 1'b0;
            dsi_lp_cp <= 1'b1;
            dsi_lp_cn <= 1'b1;
            dsi_lp_dp <= 2'b11;
            dsi_lp_dn <= 2'b11;
        end
    end

    assign dsi_hsdat_ten = !dsi_d_hsen;
    assign dsi_hsck_ten = !dsi_c_hsen;

    mu_dsiecc mu_dsiecc (
        .d({dsi_par2buf, dsi_outbuf}),
        .ecc({dsi_ecc})
    );

endmodule

`default_nettype wire
