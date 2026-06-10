`timescale 1ns / 1ps

module uart_tx #(
    parameter CLOCKS_PER_BIT = 10416  // Updated for 9600 baud (100M / 9600)
) (
    input wire clk,          // 100 MHz clock
    input wire rst,          // Reset
    input wire tx_start,     // Start transmission signal
    input wire [7:0] tx_data,// Data to transmit (8 bits)
    output reg tx_serial,    // Serial output (to pin A18)
    output reg tx_done       // Transmission done signal
);

    // State machine definitions
    localparam IDLE = 3'd0, START = 3'd1, DATA = 3'd2, STOP = 3'd3;

    reg [2:0] state = IDLE;
    reg [15:0] clk_counter = 0;
    reg [2:0] bit_index = 0;
    reg [7:0] data_reg = 0;
    reg tx_active = 0;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= IDLE;
            clk_counter <= 0;
            bit_index <= 0;
            tx_serial <= 1;  // Idle state is high
            tx_active <= 0;
            tx_done <= 0;
        end else begin
            tx_done <= 0;  // Default to 0, pulse only on completion
            case (state)
                IDLE: begin
                    tx_serial <= 1;
                    clk_counter <= 0;
                    bit_index <= 0;
                    if (tx_start && !tx_active) begin
                        data_reg <= tx_data;
                        state <= START;
                        tx_active <= 1;
                    end
                end
                START: begin
                    tx_serial <= 0;  // Start bit (low)
                    if (clk_counter < CLOCKS_PER_BIT - 1) begin
                        clk_counter <= clk_counter + 1;
                    end else begin
                        clk_counter <= 0;
                        state <= DATA;
                    end
                end
                DATA: begin
                    tx_serial <= data_reg[bit_index];
                    if (clk_counter < CLOCKS_PER_BIT - 1) begin
                        clk_counter <= clk_counter + 1;
                    end else begin
                        clk_counter <= 0;
                        if (bit_index < 7) begin
                            bit_index <= bit_index + 1;
                        end else begin
                            bit_index <= 0;
                            state <= STOP;
                        end
                    end
                end
                STOP: begin
                    tx_serial <= 1;  // Stop bit (high)
                    if (clk_counter < CLOCKS_PER_BIT - 1) begin
                        clk_counter <= clk_counter + 1;
                    end else begin
                        clk_counter <= 0;
                        state <= IDLE;
                        tx_active <= 0;
                        tx_done <= 1;  // Signal transmission done
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule