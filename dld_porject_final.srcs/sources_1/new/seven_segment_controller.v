module seven_segment_controller(
    input wire clk,              // 100MHz system clock
    input wire reset,            // System reset
    input wire [3:0] thousands,  // BCD digit for thousands
    input wire [3:0] hundreds,   // BCD digit for hundreds
    input wire [3:0] tens,       // BCD digit for tens
    input wire [3:0] ones,       // BCD digit for ones
    output wire [6:0] seg,       // Seven-segment display segments (a-g, active-low)
    output wire [3:0] an         // Seven-segment display anodes (digit select, active-low)
);

    // Clock divider to create ~1kHz refresh rate (100MHz / 2^16 ? 1.526kHz)
    reg [15:0] refresh_counter;
    wire refresh_tick;
    always @(posedge clk or posedge reset) begin
        if (reset)
            refresh_counter <= 0;
        else
            refresh_counter <= refresh_counter + 1;
    end
    assign refresh_tick = (refresh_counter == 0);

    // Digit selection counter (0 to 3 for 4 digits)
    reg [1:0] digit_select;
    always @(posedge clk or posedge reset) begin
        if (reset)
            digit_select <= 0;
        else if (refresh_tick)
            digit_select <= digit_select + 1;
    end

    // Select current digit to display
    reg [3:0] current_digit;
    always @(*) begin
        case (digit_select)
            2'b00: current_digit = ones;
            2'b01: current_digit = tens;
            2'b10: current_digit = hundreds;
            2'b11: current_digit = thousands;
            default: current_digit = 4'hF; // Off
        endcase
    end

    // Instantiate seven-segment decoder
    wire [6:0] segments;
    seven_segment_decoder decoder (
        .digit(current_digit),
        .segments(segments)
    );

    // Anode control (active-low)
    reg [3:0] an_reg;
    always @(*) begin
        case (digit_select)
            2'b00: an_reg = 4'b1110; // Ones digit
            2'b01: an_reg = 4'b1101; // Tens digit
            2'b10: an_reg = 4'b1011; // Hundreds digit
            2'b11: an_reg = 4'b0111; // Thousands digit
            default: an_reg = 4'b1111; // All off
        endcase
    end

    // Output assignments
    assign seg = segments;
    assign an = an_reg;

endmodule