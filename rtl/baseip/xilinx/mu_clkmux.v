module mu_clkmux (
    input wire clk0,
    input wire clk1,
    input wire sel,
    output wire clkout
);

    BUFGMUX_CTRL bufgmux_inst (
        .O(clkout),
        .I0(clk0),
        .I1(clk1),
        .S(sel)
    );

endmodule
