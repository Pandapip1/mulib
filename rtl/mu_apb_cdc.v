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
// Create Date:    01/01/2019                                                 //
// Design Name:    APB CDC                                                    //
// Module Name:    apb_cdc                                                    //
// Project Name:   NONE                                                       //
// Language:       SystemVerilog                                              //
//                                                                            //
// Description:    This Block is a simple APB clocl domain crossin that       //
//                 uses a 4 phases approach. Should not be used if the        //
//                 performance are main concern. Is composed by master        //
//                 and slave part, than can be used separately to be placed   //
//                 in different clock/power domains, then route the asynch    //
//                 signals olver them                                         //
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
module mu_apb_cdc #(
    parameter DW = 32,
    parameter AW = 32,
    parameter TIMEOUT = 0
) (
    input  wire             src_clk,
    input  wire             src_rst_n,

    input  wire [AW-1:0]    src_paddr,
    input  wire [DW-1:0]    src_pwdata,
    input  wire             src_pwrite,
    input  wire             src_psel,
    input  wire             src_penable,
    output wire [DW-1:0]    src_prdata,
    output wire             src_pready,

    input wire              dest_clk,
    input wire              dest_rst_n,

    output wire [AW-1:0]    dest_paddr,
    output wire [DW-1:0]    dest_pwdata,
    output wire             dest_pwrite,
    output wire             dest_psel,
    output wire             dest_penable,
    input  wire [DW-1:0]    dest_prdata,
    input  wire             dest_pready
);

    wire            asynch_req;
    wire            asynch_ack;
    wire [AW-1:0]   async_paddr;
    wire [DW-1:0]   async_pwdata;
    wire            async_pwrite;
    wire            async_psel;
    wire [DW-1:0]   async_prdata;


    mu_apb_master_asynch #(
        .DW(DW),
        .AW(AW),
        .TIMEOUT(TIMEOUT)
    ) i_apb_master_asynch (
        .clk(src_clk),
        .rst_n(src_rst_n),

        // SLAVE SYNCH PORT
        .paddr(src_paddr),
        .pwdata(src_pwdata),
        .pwrite(src_pwrite),
        .psel(src_psel),
        .penable(src_penable),
        .prdata(src_prdata),
        .pready(src_pready),

        // MASTER ASYNCH PORT
        .asynch_req(asynch_req),
        .asynch_ack(asynch_ack),
        .async_paddr(async_paddr),
        .async_pwdata(async_pwdata),
        .async_pwrite(async_pwrite),
        .async_psel(async_psel),
        .async_prdata(async_prdata)
    );

    mu_apb_slave_asynch #(
        .DW(DW),
        .AW(AW)
    ) i_apb_slave_asynch (
        .clk(dest_clk),
        .rst_n(dest_rst_n),

        .paddr(dest_paddr),
        .pwdata(dest_pwdata),
        .pwrite(dest_pwrite),
        .psel(dest_psel),
        .penable(dest_penable),
        .prdata(dest_prdata),
        .pready(dest_pready),

        .asynch_req(asynch_req),
        .asynch_ack(asynch_ack),
        .async_paddr(async_paddr),
        .async_pwdata(async_pwdata),
        .async_pwrite(async_pwrite),
        .async_psel(async_psel),
        .async_prdata(async_prdata)
    );

endmodule // apb_cdc
`default_nettype wire
