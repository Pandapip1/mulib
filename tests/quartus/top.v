module top (
    input  wire       ic,
    input  wire       oc,
    input  wire [1:0] a,
    output wire [1:0] y
);

    mu_dbsync #(
        .W(2)
    ) sync (
        .iclk(ic),
        .oclk(oc),
        .in(a),
        .out(y)
    );

endmodule
