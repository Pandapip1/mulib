//
// mulib
// Based on design from https://github.com/pulp-platform/apb_asynch_cdc
// The following are the original copyright
//
////////////////////////////////////////////////////////////////////////////////
//                                                                            //
// Copyright 2018 ETH Zurich and University of Bologna.                       //
// Copyright and related rights are licensed under the Solderpad Hardware     //
// License, Version 0.51 (the "License"); you may not use this file except in //
// compliance with the License.  You may obtain a copy of the License at      //
// http://solderpad.org/licenses/SHL-0.51. Unless required by applicable law  //
// or agreed to in writing, software, hardware and materials distributed under//
// this License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR     //
// CONDITIONS OF ANY KIND, either express or implied. See the License for the //
// specific language governing permissions and limitations under the License. //
//                                                                            //
// Company:        Micrel Lab @ DEIS - University of Bologna                  //
//                    Viale Risorgimento 2 40136                              //
//                    Bologna - fax 0512093785 -                              //
//                                                                            //
// Engineer:       Igor Loi - igor.loi@unibo.it                               //
//                                                                            //
// Additional contributions by:                                               //
//                                                                            //
//                                                                            //
//                                                                            //
//                                                                            //
// Create Date:    01/01/2019                                                 //
// Design Name:    APB CDC                                                    //
// Module Name:    apb_master_asynch                                          //
// Project Name:   NONE                                                       //
// Language:       SystemVerilog                                              //
//                                                                            //
// Description:    The master part of the apb cdc: the apb transaction        //
//                 and source clock comes, and they are converted with a      //
//                 simple req_o --> ack_i --> !req_o --> !ack_i               //
//                                                                            //
//                                                                            //
//                                                                            //
// Revision:                                                                  //
// Revision v0.1 - 01/01/2019 : File Created                                  //
//                                                                            //
// Additional Comments:                                                       //
//                                                                            //
//                                                                            //
//                                                                            //
//                                                                            //
////////////////////////////////////////////////////////////////////////////////
`timescale 1ns / 1ps
`default_nettype none
module mu_apb_master_asynch #(
    parameter DW = 32,
    parameter AW = 32,
    parameter TIMEOUT = 0
) (
    input  wire          clk,
    input  wire          rst_n,

    // SLAVE PORT
    input  wire [AW-1:0] paddr,
    input  wire [DW-1:0] pwdata,
    input  wire          pwrite,
    input  wire          psel,
    input  wire          penable,
    output wire [DW-1:0] prdata,
    output wire          pready,

    // Mastwe ASYNCH PORT
    output reg           asynch_req,
    input  wire          asynch_ack,

    output reg  [AW-1:0] async_paddr,
    output reg  [DW-1:0] async_pwdata,
    output reg           async_pwrite,
    output reg           async_psel,

    input  wire [DW-1:0] async_prdata
);

    localparam IDLE = 2'd0;
    localparam REQ_UP = 2'd1;
    localparam REQ_DOWN = 2'd2;
    reg [1:0] CS, NS;
    (* ASYNC_REG = "TRUE" *) reg ack_sync0, ack_sync;

    always @(posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            ack_sync0 <= 1'b0;
            ack_sync  <= 1'b0;
            CS        <= IDLE;
        end
        else begin
            ack_sync0 <= asynch_ack;
            ack_sync  <= ack_sync0;
            CS        <= NS;
        end
    end

    (* ASYNC_REG = "TRUE" *) reg [DW-1:0] sync_prdata;
    (* ASYNC_REG = "TRUE" *) reg sync_pready;
    reg comb_pready;
    always @(posedge clk) begin
        sync_prdata <= async_prdata;
        sync_pready <= comb_pready;
    end
    assign prdata = sync_prdata;
    assign pready = sync_pready;

    wire timeout_flag;
    generate if (TIMEOUT != 'd0) begin: gen_timeout
        localparam CNTW = $clog2(TIMEOUT);
        reg [CNTW-1:0] timeout_cntr;
        reg flag;
        always @(posedge clk) begin
            flag <= 1'b0;
            if (psel & penable) begin
                timeout_cntr <= TIMEOUT;
            end
            if (timeout_cntr != 'd0) begin
                timeout_cntr <= timeout_cntr - 'd1;
                if (timeout_cntr == 'd1)
                    flag <= 1'b1;
            end
            if (CS == REQ_DOWN) begin
                timeout_cntr <= 'd0;
            end
        end
        assign timeout_flag = flag;
    end
    else begin: gen_no_timeout
        assign timeout_flag = 1'b0;
    end endgenerate

    always @(*) begin
        NS = CS;

        asynch_req   = 'd0;
        comb_pready  = 'd0;
        async_paddr  = paddr;
        async_pwdata = pwdata;
        async_pwrite = pwrite;
        async_psel   = psel;

        case(CS)
        IDLE: begin
            if (psel & penable) begin
                NS = REQ_UP;
            end
            else begin
                NS = IDLE;
            end
        end

        REQ_UP: begin
            asynch_req = 1'b1;
            if (ack_sync || timeout_flag) begin
                NS = REQ_DOWN;
                comb_pready = 1'b1;
            end
            else begin
                NS = REQ_UP;
            end
        end

        REQ_DOWN: begin
            asynch_req = 1'b0;
            if (~ack_sync) begin
                NS = IDLE;
            end
            else begin
                NS = REQ_DOWN;
            end
        end

        default: begin
            NS = IDLE;
        end
        endcase // CS
    end

endmodule
`default_nettype wire
