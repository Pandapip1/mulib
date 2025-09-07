module mu_oddr (
    input wire clk,
    input wire ce,
    input wire dr,
    input wire df,
    output reg q
);

    ODDR #(
        .DDR_CLK_EDGE("SAME_EDGE"),
        .INIT(1'b0),
        .SRTYPE("SYNC")
    ) oddr (
        .Q(q),
        .C(clk),
        .CE(ce),
        .D1(dr),
        .D2(df),
        .R(1'b0),
        .S(1'b0)
    );

endmodule
