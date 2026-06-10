module bin2bcd (
    input wire [19:0] bin,  // Binary input (distance_cm)
    output reg [3:0] thousands, hundreds, tens, ones  // BCD digits
);
    reg [19:0] temp;
    reg [15:0] bcd;
    integer i;

    always @(*) begin
        bcd = 16'b0;  // Initialize BCD to 0
        temp = bin;   // Input binary value

        // Double-dabble algorithm
        for (i = 0; i < 20; i = i + 1) begin
            // Add 3 to any BCD digit >= 5
            if (bcd[3:0] >= 5)   bcd[3:0]   = bcd[3:0] + 3;
            if (bcd[7:4] >= 5)   bcd[7:4]   = bcd[7:4] + 3;
            if (bcd[11:8] >= 5)  bcd[11:8]  = bcd[11:8] + 3;
            if (bcd[15:12] >= 5) bcd[15:12] = bcd[15:12] + 3;

            // Shift left by 1
            bcd = {bcd[14:0], temp[19]};
            temp = temp << 1;
        end

        // Assign BCD digits
        thousands = bcd[15:12];
        hundreds  = bcd[11:8];
        tens      = bcd[7:4];
        ones      = bcd[3:0];
    end
endmodule