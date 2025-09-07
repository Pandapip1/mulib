module mu_oddr (
    input wire clk,
    input wire ce,
    input wire dr,
    input wire df,
    output reg q
);

    reg tmp;

    always @(posedge clk) begin
        if (ce) begin
            q <= dr;
            tmp <= df;
        end
    end

    always @(negedge clk) begin
        if (ce)
            q <= tmp;
    end

endmodule
