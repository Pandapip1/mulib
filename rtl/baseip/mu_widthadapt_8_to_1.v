`timescale 1ns / 1ps
`default_nettype none
//
// mu_widthadapt_8_to_1.v: Width adapter 8:1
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
module mu_widthadapt_8_to_1 #(
    parameter IW = 128,
    parameter OW = IW / 8,
    parameter REVERSE = 1'b0
) (
    input  wire             clk,
    input  wire             rst,
    // Incoming port
    input  wire [IW-1:0]    wr_data,
    input  wire             wr_valid,
    output wire             wr_ready,
    // Outgoing port
    output wire [OW-1:0]    rd_data,
    output wire             rd_valid,
    input  wire             rd_ready
);

    reg [IW-1:0] fifo;
    reg [3:0] fifo_level;
    wire fifo_almost_empty = (fifo_level == 1);
    wire fifo_empty = (fifo_level == 0);

    always @(posedge clk) begin
        if (rst) begin
            fifo_level <= 0;
        end
        else if (fifo_empty) begin
            if (wr_valid) begin
                fifo <= wr_data;
                fifo_level <= 8;
            end
        end
        else if (fifo_almost_empty) begin
            if (rd_ready && wr_valid) begin
                fifo <= wr_data;
                fifo_level <= 8;
            end
            else if (rd_ready) begin
                fifo_level <= 0;
            end
        end
        else if (rd_ready) begin
            fifo_level <= fifo_level - 1;
        end
    end

    assign wr_ready = fifo_empty || (fifo_almost_empty && rd_ready);
    assign rd_valid = !fifo_empty;
    generate
    if (!REVERSE) begin : gen_forward
        assign rd_data =
                (fifo_level == 8) ? fifo[OW*7+:OW] :
                (fifo_level == 7) ? fifo[OW*6+:OW] :
                (fifo_level == 6) ? fifo[OW*5+:OW] :
                (fifo_level == 5) ? fifo[OW*4+:OW] :
                (fifo_level == 4) ? fifo[OW*3+:OW] :
                (fifo_level == 3) ? fifo[OW*2+:OW] :
                (fifo_level == 2) ? fifo[OW+:OW] :
                (fifo_level == 1) ? fifo[0+:OW] : {OW{1'bx}};
    end
    else begin : gen_reverse
        assign rd_data =
                (fifo_level == 8) ? fifo[0+:OW] :
                (fifo_level == 7) ? fifo[OW+:OW] :
                (fifo_level == 6) ? fifo[OW*2+:OW] :
                (fifo_level == 5) ? fifo[OW*3+:OW] :
                (fifo_level == 4) ? fifo[OW*4+:OW] :
                (fifo_level == 3) ? fifo[OW*5+:OW] :
                (fifo_level == 2) ? fifo[OW*6+:OW] :
                (fifo_level == 1) ? fifo[OW*7+:OW] : {OW{1'bx}};
    end
    endgenerate

endmodule

`default_nettype wire
