`timescale 1ns / 1ps

module control_buffer (
    input wire clk,
    input wire [8:0] addr,
    input wire [3:0] dist_thousands, dist_hundreds, dist_tens, dist_ones,
    input wire [3:0] x_tens, x_ones,
    input wire [3:0] y_tens, y_ones,
    input wire [1:0] mode_sw,
    input wire [3:0] audio_select,
    input wire [7:0] last_rx_data,  // Last received Bluetooth command
    input wire error_flag,          // Error flag from top_level
    output reg [6:0] data
);

    // Define mode states
    localparam IDLE = 2'b00;
    localparam ULTRASONIC = 2'b01;
    localparam JOYSTICK = 2'b10;
    localparam MUSIC = 2'b11;

    reg [6:0] mem [0:511];  // 32x16 character buffer

    integer i;
    always @(posedge clk) begin
        // Clear buffer with spaces
        for (i = 0; i < 512; i = i + 1)
            mem[i] <= 7'h20;

        // Row 0: Display "DIST: XXX.X CM"
        mem[0*32 + 0] <= 7'h44;  // 'D'
        mem[0*32 + 1] <= 7'h49;  // 'I'
        mem[0*32 + 2] <= 7'h53;  // 'S'
        mem[0*32 + 3] <= 7'h54;  // 'T'
        mem[0*32 + 4] <= 7'h3A;  // ':'
        mem[0*32 + 5] <= 7'h20;  // ' '
        mem[0*32 + 6] <= (dist_thousands == 0) ? 7'h20 : {3'b000, dist_thousands} + 7'h30;
        mem[0*32 + 7] <= (dist_thousands == 0 && dist_hundreds == 0) ? 7'h20 : {3'b000, dist_hundreds} + 7'h30;
        mem[0*32 + 8] <= {3'b000, dist_tens} + 7'h30;
        mem[0*32 + 9] <= 7'h2E;  // '.'
        mem[0*32 + 10] <= {3'b000, dist_ones} + 7'h30;
        mem[0*32 + 11] <= 7'h20;  // ' '
        mem[0*32 + 12] <= 7'h43;  // 'C'
        mem[0*32 + 13] <= 7'h4D;  // 'M'

        // Row 1: Display "AUDIO: X"
        mem[1*32 + 0] <= 7'h41;  // 'A'
        mem[1*32 + 1] <= 7'h55;  // 'U'
        mem[1*32 + 2] <= 7'h44;  // 'D'
        mem[1*32 + 3] <= 7'h49;  // 'I'
        mem[1*32 + 4] <= 7'h4F;  // 'O'
        mem[1*32 + 5] <= 7'h3A;  // ':'
        mem[1*32 + 6] <= 7'h20;  // ' '
        mem[1*32 + 7] <= {3'b000, audio_select} + 7'h30;  // Audio select (0-9)

        // Row 2: Display "JOY: X: XX Y: XX"
        mem[2*32 + 0] <= 7'h4A;   // 'J'
        mem[2*32 + 1] <= 7'h4F;   // 'O'
        mem[2*32 + 2] <= 7'h59;   // 'Y'
        mem[2*32 + 3] <= 7'h3A;   // ':'
        mem[2*32 + 4] <= 7'h20;   // ' '
        mem[2*32 + 5] <= 7'h58;   // 'X'
        mem[2*32 + 6] <= 7'h3A;   // ':'
        mem[2*32 + 7] <= 7'h20;   // ' '
        mem[2*32 + 8] <= {3'b000, x_tens} + 7'h30;
        mem[2*32 + 9] <= {3'b000, x_ones} + 7'h30;
        mem[2*32 + 10] <= 7'h20;  // ' '
        mem[2*32 + 11] <= 7'h59;  // 'Y'
        mem[2*32 + 12] <= 7'h3A;  // ':'
        mem[2*32 + 13] <= 7'h20;  // ' '
        mem[2*32 + 14] <= {3'b000, y_tens} + 7'h30;
        mem[2*32 + 15] <= {3'b000, y_ones} + 7'h30;

        // Row 3: Display "MODE: IDLE/ULTRA/JOY/MUSIC"
        mem[3*32 + 0] <= 7'h4D;  // 'M'
        mem[3*32 + 1] <= 7'h4F;  // 'O'
        mem[3*32 + 2] <= 7'h44;  // 'D'
        mem[3*32 + 3] <= 7'h45;  // 'E'
        mem[3*32 + 4] <= 7'h3A;  // ':'
        mem[3*32 + 5] <= 7'h20;  // ' '
        if (mode_sw == IDLE) begin
            mem[3*32 + 6] <= 7'h49;  // 'I'
            mem[3*32 + 7] <= 7'h44;  // 'D'
            mem[3*32 + 8] <= 7'h4C;  // 'L'
            mem[3*32 + 9] <= 7'h45;  // 'E'
        end else if (mode_sw == ULTRASONIC) begin
            mem[3*32 + 6] <= 7'h55;  // 'U'
            mem[3*32 + 7] <= 7'h4C;  // 'L'
            mem[3*32 + 8] <= 7'h54;  // 'T'
            mem[3*32 + 9] <= 7'h52;  // 'R'
            mem[3*32 + 10] <= 7'h41; // 'A'
        end else if (mode_sw == JOYSTICK) begin
            mem[3*32 + 6] <= 7'h4A;  // 'J'
            mem[3*32 + 7] <= 7'h4F;  // 'O'
            mem[3*32 + 8] <= 7'h59;  // 'Y'
        end else begin  // MUSIC
            mem[3*32 + 6] <= 7'h4D;  // 'M'
            mem[3*32 + 7] <= 7'h55;  // 'U'
            mem[3*32 + 8] <= 7'h53;  // 'S'
            mem[3*32 + 9] <= 7'h49;  // 'I'
            mem[3*32 + 10] <= 7'h43; // 'C'
        end

        // Row 4: Display last received Bluetooth command
        mem[4*32 + 0] <= 7'h52;  // 'R'
        mem[4*32 + 1] <= 7'h58;  // 'X'
        mem[4*32 + 2] <= 7'h3A;  // ':'
        mem[4*32 + 3] <= 7'h20;  // ' '
        mem[4*32 + 4] <= last_rx_data;  // Display ASCII of last received byte

        // Row 5: Display error message if applicable
        if (error_flag) begin
            mem[5*32 + 0] <= 7'h45;  // 'E'
            mem[5*32 + 1] <= 7'h52;  // 'R'
            mem[5*32 + 2] <= 7'h52;  // 'R'
            mem[5*32 + 3] <= 7'h4F;  // 'O'
            mem[5*32 + 4] <= 7'h52;  // 'R'
            mem[5*32 + 5] <= 7'h3A;  // ':'
            mem[5*32 + 6] <= 7'h20;  // ' '
            mem[5*32 + 7] <= 7'h49;  // 'I'
            mem[5*32 + 8] <= 7'h4E;  // 'N'
            mem[5*32 + 9] <= 7'h56;  // 'V'
            mem[5*32 + 10] <= 7'h41; // 'A'
            mem[5*32 + 11] <= 7'h4C; // 'L'
            mem[5*32 + 12] <= 7'h49; // 'I'
            mem[5*32 + 13] <= 7'h44; // 'D'
        end

        // Output the character at the requested address
        data <= mem[addr];
    end

endmodule