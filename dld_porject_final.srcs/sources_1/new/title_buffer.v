`timescale 1ns / 1ps

module title_buffer (
    input wire clk,
    input wire [8:0] addr,
    output reg [6:0] data
);

    reg [6:0] mem [0:511];  // 32x16 character buffer

    integer i;
    always @(posedge clk) begin
        // Clear buffer with spaces
        for (i = 0; i < 512; i = i + 1)
            mem[i] <= 7'h20;

        // Row 0: Display "AQUATAR - THE LAST WATER BENDER"
        // 30 characters, centered in 32 columns (start at column 1)
        mem[0*32 + 1]  <= 7'h41;  // 'A'
        mem[0*32 + 2]  <= 7'h51;  // 'Q'
        mem[0*32 + 3]  <= 7'h55;  // 'U'
        mem[0*32 + 4]  <= 7'h41;  // 'A'
        mem[0*32 + 5]  <= 7'h54;  // 'T'
        mem[0*32 + 6]  <= 7'h41;  // 'A'
        mem[0*32 + 7]  <= 7'h52;  // 'R'
        mem[0*32 + 8]  <= 7'h20;  // ' '
        mem[0*32 + 9]  <= 7'h2D;  // '-'
        mem[0*32 + 10] <= 7'h20;  // ' '
        mem[0*32 + 11] <= 7'h54;  // 'T'
        mem[0*32 + 12] <= 7'h48;  // 'H'
        mem[0*32 + 13] <= 7'h45;  // 'E'
        mem[0*32 + 14] <= 7'h20;  // ' '
        mem[0*32 + 15] <= 7'h4C;  // 'L'
        mem[0*32 + 16] <= 7'h41;  // 'A'
        mem[0*32 + 17] <= 7'h53;  // 'S'
        mem[0*32 + 18] <= 7'h54;  // 'T'
        mem[0*32 + 19] <= 7'h20;  // ' '
        mem[0*32 + 20] <= 7'h57;  // 'W'
        mem[0*32 + 21] <= 7'h41;  // 'A'
        mem[0*32 + 22] <= 7'h54;  // 'T'
        mem[0*32 + 23] <= 7'h45;  // 'E'
        mem[0*32 + 24] <= 7'h52;  // 'R'
        mem[0*32 + 25] <= 7'h20;  // ' '
        mem[0*32 + 26] <= 7'h42;  // 'B'
        mem[0*32 + 27] <= 7'h45;  // 'E'
        mem[0*32 + 28] <= 7'h4E;  // 'N'
        mem[0*32 + 29] <= 7'h44;  // 'D'
        mem[0*32 + 30] <= 7'h45;  // 'E'
        mem[0*32 + 31] <= 7'h52;  // 'R'

        // Output the character at the requested address
        data <= mem[addr];
    end

endmodule