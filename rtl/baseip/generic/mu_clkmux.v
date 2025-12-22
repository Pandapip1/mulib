`timescale 1ns / 1ps
`default_nettype none
module mu_clkmux (
    input wire clk0,
    input wire clk1,
    input wire sel,
    output wire clkout
);

    assign clkout = sel ? clk1 : clk0;

endmodule
`default_nettype wire
