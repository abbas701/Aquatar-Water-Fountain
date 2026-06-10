`timescale 1ns / 1ps

module pwm_test (
    input wire clk_100MHz,    // 100 MHz system clock
    input wire reset,         // Reset button
    input wire [4:0] sw,      // 5 switches (SW0-SW4)
    output reg pwm_out,        // PWM output to LD0
    output wire motor_enable
);

    // Parameters
    localparam CLK_DIV = 2000000;  // Divide 100 MHz by 2M to get ~50 Hz PWM frequency
    localparam DUTY_20 = (CLK_DIV * 20) / 100;  // 20% duty cycle
    localparam DUTY_40 = (CLK_DIV * 40) / 100;  // 40% duty cycle
    localparam DUTY_60 = (CLK_DIV * 60) / 100;  // 60% duty cycle
    localparam DUTY_80 = (CLK_DIV * 80) / 100;  // 80% duty cycle
    localparam DUTY_100 = CLK_DIV;              // 100% duty cycle

    // Registers
    reg [25:0] counter = 0;  // Counter for PWM period
    reg [25:0] duty_cycle = 0;  // Duty cycle value based on switch input
    
    
    assign motor_enable=1'b1;
    // PWM logic
    always @(posedge clk_100MHz or posedge reset) begin
    
        if (reset) begin
            counter <= 0;
            pwm_out <= 0;
            duty_cycle <= 0;
        end else begin
            // Increment counter
            if (counter < CLK_DIV - 1) begin
                counter <= counter + 1;
            end else begin
                counter <= 0;  // Reset counter for next period
            end

            // Select duty cycle based on which switch is on (only one switch active at a time)
            case (1'b1)
                sw[0]: duty_cycle <= DUTY_20;  // SW0: 20% duty
                sw[1]: duty_cycle <= DUTY_40;  // SW1: 40% duty
                sw[2]: duty_cycle <= DUTY_60;  // SW2: 60% duty
                sw[3]: duty_cycle <= DUTY_80;  // SW3: 80% duty
                sw[4]: duty_cycle <= DUTY_100; // SW4: 100% duty
                default: duty_cycle <= 0;      // No switch on: 0% duty
            endcase

            // Generate PWM output
            if (counter < duty_cycle) begin
                pwm_out <= 1;  // High during duty cycle
            end else begin
                pwm_out <= 0;  // Low for the rest of the period
            end
        end
    end

endmodule