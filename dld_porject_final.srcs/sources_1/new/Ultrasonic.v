`timescale 1ns / 1ps
module ultrasonic_display(
    input wire clk,              // 100MHz system clock
    input wire reset,            // System reset
    output wire trigger,         // Ultrasonic sensor trigger signal
    input wire echo,             // Ultrasonic sensor echo signal
    output wire [19:0] distance_cm // Distance output
);

    // Parameters
    parameter CLK_FREQ = 100_000_000;    // 100 MHz clock
    parameter TRIG_PULSE_US = 10;        // 10 us trigger pulse
    parameter SOUND_SPEED = 34300;       // Speed of sound: 343 m/s = 34300 cm/s
    parameter TIMEOUT = CLK_FREQ / 10;   // Timeout after 100ms (safety)

    // Internal signals
    reg [19:0] distance_cm_reg;  // Distance in cm (multiplied by 10 for one decimal place)
    reg [31:0] counter;          // General counter
    reg [31:0] echo_duration;    // Echo pulse duration in clock cycles
    reg echo_start;              // Flag to mark start of echo pulse
    
    // State machine states
    localparam IDLE = 2'b00;
    localparam TRIG = 2'b01;
    localparam WAIT_ECHO = 2'b10;
    localparam COMPUTE = 2'b11;
    
    reg [1:0] state;

    // Generate trigger pulse and measure echo duration
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= IDLE;
            counter <= 0;
            echo_duration <= 0;
            distance_cm_reg <= 0;
            echo_start <= 0;
        end else begin
            case (state)
                IDLE: begin
                    counter <= counter + 1;
                    // Wait for 60ms between measurements (CLK_FREQ / 16 ~ 6.25ms, adjust if needed)
                    if (counter >= CLK_FREQ / 16) begin
                        counter <= 0;
                        state <= TRIG;
                    end
                end
                
                TRIG: begin
                    counter <= counter + 1;
                    // Generate 10us trigger pulse
                    if (counter >= CLK_FREQ / 1_000_000 * TRIG_PULSE_US) begin
                        counter <= 0;
                        state <= WAIT_ECHO;
                    end
                end
                
                WAIT_ECHO: begin
                    counter <= counter + 1;
                    if (echo && !echo_start) begin
                        // Echo starts, set flag and reset counter
                        echo_start <= 1;
                        counter <= 0;
                    end else if (echo && echo_start) begin
                        // Count duration while echo is high
                        if (counter >= TIMEOUT) begin
                            // Timeout if echo lasts too long
                            state <= IDLE;
                            echo_start <= 0;
                            counter <= 0;
                            echo_duration <= 0;
                        end
                    end else if (!echo && echo_start) begin
                        // Echo ends, capture duration
                        echo_duration <= counter;
                        echo_start <= 0;
                        state <= COMPUTE;
                    end else if (counter >= TIMEOUT) begin
                        // No echo received within timeout
                        state <= IDLE;
                        echo_start <= 0;
                        counter <= 0;
                        echo_duration <= 0;
                    end
                end
                
                COMPUTE: begin
                    // Calculate distance = (echo_duration * speed of sound) / (2 * clock_freq)
                    // distance_cm = (echo_duration * 3430) / (2 * 1,000,000)
                    if (echo_duration > 0) begin
                        distance_cm_reg <= (echo_duration * 3430) / (2 * 1_000_000);
                    end else begin
                        distance_cm_reg <= 0; // Default to 0 if no valid echo
                    end
                    state <= IDLE;
                end
            endcase
        end
    end

    // Assign distance output
    assign distance_cm = distance_cm_reg;

    // Assign trigger signal based on state
    assign trigger = (state == TRIG) ? 1'b1 : 1'b0;

endmodule