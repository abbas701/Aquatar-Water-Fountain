module freq_buffer (
    input wire clk,
    input wire [8:0] addr,
    input wire [19:0] distance_cm,
    input wire [3:0] joystick_x,
    input wire [1:0] mode_sw,
    output reg [6:0] data
);

    // Define mode states
    localparam IDLE = 2'b00;
    localparam ULTRASONIC = 2'b01;
    localparam JOYSTICK = 2'b10;
    localparam MUSIC = 2'b11;

    reg [6:0] mem [0:511];  // 32x16 character buffer
    wire [19:0] effective_dist = (distance_cm < 30) ? 0 : (distance_cm > 1300) ? 1300 : (distance_cm - 30);
    wire [3:0] x_deviation = (joystick_x > 8) ? (joystick_x - 8) : (8 - joystick_x);
    wire [31:0] freq_val = (mode_sw == ULTRASONIC) ?
                           ((distance_cm < 30) ? 0 : (distance_cm > 1300) ? 0 : (1270 - effective_dist) * 25 / 1270) :
                           ((joystick_x == 8) ? 25 : (7 - x_deviation) * 25 / 7);

    integer i;
    always @(posedge clk) begin
        // Clear buffer with spaces
        for (i = 0; i < 512; i = i + 1)
            mem[i] <= 7'h20;

        // Display frequencies beneath bars (row 12 for bar 0-3, row 13 for bar 4-6)
        if (mode_sw == ULTRASONIC || mode_sw == JOYSTICK) begin
            // Bar 0 (x=100-140, col 12-17)
            mem[12*32 + 14] <= (freq_val / 10) + 7'h30;  // Tens
            mem[12*32 + 15] <= (freq_val % 10) + 7'h30;  // Ones

            // Bar 1 (x=160-200, col 20-25)
            mem[12*32 + 22] <= (freq_val / 10) + 7'h30;
            mem[12*32 + 23] <= (freq_val % 10) + 7'h30;

            // Bar 2 (x=220-260, col 27-31)
            mem[12*32 + 29] <= (freq_val / 10) + 7'h30;
            mem[12*32 + 30] <= (freq_val % 10) + 7'h30;

            // Bar 3 (x=280-320, col 35-40 -> row 13, col 3-8)
            mem[13*32 + 5] <= (freq_val / 10) + 7'h30;
            mem[13*32 + 6] <= (freq_val % 10) + 7'h30;

            // Bar 4 (x=340-380, col 42-47 -> row 13, col 10-15)
            mem[13*32 + 12] <= (freq_val / 10) + 7'h30;
            mem[13*32 + 13] <= (freq_val % 10) + 7'h30;

            // Bar 5 (x=400-440, col 50-55 -> row 13, col 18-23)
            mem[13*32 + 20] <= (freq_val / 10) + 7'h30;
            mem[13*32 + 21] <= (freq_val % 10) + 7'h30;

            // Bar 6 (x=460-500, col 57-62 -> row 13, col 25-30)
            mem[13*32 + 27] <= (freq_val / 10) + 7'h30;
            mem[13*32 + 28] <= (freq_val % 10) + 7'h30;
        end

        // Output the character at the requested address
        data <= mem[addr];
    end

endmodule