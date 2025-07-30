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
// Module Name:    apb_slave_asynch                                           //
// Project Name:   NONE                                                       //
// Language:       SystemVerilog                                              //
//                                                                            //
// Description:    The slave part of the apb cdc: the asynch apb transaction  //
//                 comes and this is converted in a synch apb transaction     //
//                 using the destination clock                                //
//                 req --> ack --> !req --> !ack                      //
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
module mu_apb_slave_asynch #(
   parameter DW = 32,
   parameter AW = 32
) (
   input wire           clk,
   input wire           rst_n,

   // MASTER PORT
   output wire [AW-1:0] paddr,
   output wire [DW-1:0] pwdata,
   output wire          pwrite,
   output wire          psel,
   output reg           penable,
   input  wire [DW-1:0] prdata,
   input  wire          pready,

   // Slave ASYNCH PORT
   input  wire          asynch_req,
   output reg           asynch_ack,

   input  wire [AW-1:0] async_paddr,
   input  wire [DW-1:0] async_pwdata,
   input  wire          async_pwrite,
   input  wire          async_psel,
   output wire [DW-1:0] async_prdata
);

    localparam IDLE = 2'd0;
    localparam WAIT_PREADY = 2'd1;
    localparam ACK_UP = 2'd2;

    reg [1:0] NS, CS;
    reg sample_req, sample_resp;
    (* ASYNC_REG = "TRUE" *) reg req_sync0, req_sync;
    (* ASYNC_REG = "TRUE" *) reg [AW-1:0] sync_paddr;
    (* ASYNC_REG = "TRUE" *) reg [DW-1:0] sync_pwdata;
    (* ASYNC_REG = "TRUE" *) reg sync_pwrite;
    (* ASYNC_REG = "TRUE" *) reg sync_psel;
    (* ASYNC_REG = "TRUE" *) reg [DW-1:0] sync_prdata;

    always @(posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            req_sync0    <= 1'b0;
            req_sync     <= 1'b0;
            CS           <= IDLE;
            sync_paddr   <= 'd0;
            sync_pwdata  <= 'd0;
            sync_pwrite  <= 'd0;
            sync_psel    <= 'd0;
            sync_prdata  <= 'd0;
        end
        else begin
            req_sync0  <= asynch_req;
            req_sync   <= req_sync0;
            CS         <= NS;

            if (sample_req) begin
                sync_paddr  <= async_paddr;
                sync_pwdata <= async_pwdata;
                sync_pwrite <= async_pwrite;
                sync_psel   <= async_psel;
            end

            if (sample_resp) begin
                sync_prdata <= prdata;
            end
        end
    end

    always @(*) begin
        sample_req = 1'b0;
        sample_resp = 1'b0;
        penable = 1'b0;
        asynch_ack = 'd0;
        NS = CS;

        case (CS)
        IDLE: begin
            sample_req = req_sync;
            if (req_sync) begin
                NS = WAIT_PREADY;
            end
            else begin
                NS = IDLE;
            end
        end

        WAIT_PREADY: begin
            penable = 1'b1;
            sample_resp = pready; 
            if (pready) begin
                NS = ACK_UP;
            end
            else begin
                NS = WAIT_PREADY;
            end
        end

        ACK_UP: begin
            asynch_ack = 1'b1;
            if (~req_sync) begin
                NS = IDLE;
            end
            else begin
                NS = ACK_UP;
            end
        end

        default: begin
            NS = IDLE;
        end
        endcase // CS
    end

    assign paddr = sync_paddr;
    assign pwdata = sync_pwdata;
    assign pwrite = sync_pwrite;
    assign psel = sync_psel;
    assign async_prdata = sync_prdata;

endmodule // apb_slave_asynch
`default_nettype wire
