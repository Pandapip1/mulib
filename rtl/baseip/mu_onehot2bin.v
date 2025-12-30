module mu_onehot2bin #(
    parameter ONEHOT_WIDTH = 8,
    parameter BINARY_WIDTH = $clog2(ONEHOT_WIDTH)
) (
    input  wire [ONEHOT_WIDTH-1:0] onehot_in,
    output wire [BINARY_WIDTH-1:0] binary_out,
    output wire                     valid
);

    genvar i, j;
    
    // Generate OR tree for each bit position
    generate
        for (j = 0; j < BINARY_WIDTH; j = j + 1) begin : bit_gen
            wire [ONEHOT_WIDTH-1:0] masked;
            
            for (i = 0; i < ONEHOT_WIDTH; i = i + 1) begin : mask_gen
                assign masked[i] = onehot_in[i] & i[j];
            end
            
            assign binary_out[j] = |masked;
        end
    endgenerate
    
    // Validate one-hot encoding
    assign valid = (onehot_in != 0) && ((onehot_in & (onehot_in - 1)) == 0);

endmodule
