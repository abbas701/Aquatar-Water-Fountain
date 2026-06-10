`timescale 1ns / 1ps

module uart_rx #(
    parameter CLOCKS_PER_BIT = 10416  // Updated for 9600 baud (100MHz / 9600)
) (
    input wire clk,
    input wire reset,
    input wire rx_serial,
    output reg [7:0] rx_data,
    output reg rx_done
);
    localparam IDLE = 0, START = 1, DATA = 2, STOP = 3;
    reg [1:0] state = IDLE;
    reg [13:0] baud_counter = 0;
    reg [3:0] bit_count = 0;
    reg [7:0] rx_buffer = 0;
    reg rx_serial_d = 1;  // Synchronized input

    // Synchronize rx_serial to avoid metastability
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            rx_serial_d <= 1;
        end else begin
            rx_serial_d <= rx_serial;
        end
    end

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= IDLE;
            rx_done <= 0;
            baud_counter <= 0;
            bit_count <= 0;
            rx_data <= 0;
            rx_buffer <= 0;
        end else begin
            rx_done <= 0;  // Default to 0
            case (state)
                IDLE: begin
                    if (rx_serial_d == 0 && rx_serial == 0) begin  // Confirm start bit
                        baud_counter <= 0;
                        state <= START;
                    end
                end
                START: begin
                    if (baud_counter == (CLOCKS_PER_BIT - 1) / 2) begin  // Mid-point of start bit
                        if (rx_serial_d == 0) begin
                            baud_counter <= 0;
                            state <= DATA;
                        end else begin
                            state <= IDLE;
                        end
                    end else begin
                        baud_counter <= baud_counter + 1;
                    end
                end
                DATA: begin
                    if (baud_counter == CLOCKS_PER_BIT - 1) begin
                        baud_counter <= 0;
                        rx_buffer[bit_count] <= rx_serial_d;
                        if (bit_count == 7) begin
                            state <= STOP;
                        end else begin
                            bit_count <= bit_count + 1;
                        end
                    end else begin
                        baud_counter <= baud_counter + 1;
                    end
                end
                STOP: begin
                    if (baud_counter == CLOCKS_PER_BIT - 1) begin
                        rx_data <= rx_buffer;
                        rx_done <= 1;
                        state <= IDLE;
                        bit_count <= 0;
                    end else begin
                        baud_counter <= baud_counter + 1;
                    end
                end
            endcase
        end
    end
endmodule