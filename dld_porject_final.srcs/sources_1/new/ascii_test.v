`timescale 1ns / 1ps

module ascii_test(
    input wire clk,
    input wire video_on,
    input wire [9:0] x, y,
    input wire [3:0] dist_thousands, dist_hundreds, dist_tens, dist_ones,  // Distance BCD digits
    input wire [3:0] x_tens, x_ones,                                        // X-axis BCD digits
    input wire [3:0] y_tens, y_ones,                                        // Y-axis BCD digits
    input wire [3:0] joystick_x, joystick_y,                                // Raw joystick values
    input wire [19:0] distance_cm,                                          // Ultrasonic distance
    input wire [1:0] mode_sw,                                               // Mode switches
    input wire [6:0] relay_control,                                         // Relay control for Music Mode
    input wire [3:0] audio_select,                                          // Selected audio (0-3)
    input wire [7:0] last_rx_data,                                          // Last received Bluetooth command
    input wire error_flag,                                                  // Error flag for invalid commands
    output reg [3:0] red,           // Red component (4 bits)
    output reg [3:0] green,         // Green component (4 bits)
    output reg [3:0] blue           // Blue component (4 bits)
);

    // Define mode states
    localparam IDLE = 2'b00;
    localparam ULTRASONIC = 2'b01;
    localparam JOYSTICK = 2'b10;
    localparam MUSIC = 2'b11;

    // Text screen resolution: 32 columns x 16 rows (default)
    wire [4:0] col_default = x[7:3];  // 32 columns (8 pixels wide)
    wire [3:0] row_default = y[6:4];  // 16 rows (16 pixels tall)
    wire [8:0] char_index_default = {row_default, col_default};

    // Title area with doubled font size (30 characters, 16 pixels wide each)
    wire [4:0] col_title = (x - 80) / 16;  // Map 80-559 to 0-29 columns (480 pixels / 16)
    wire [3:0] row_title = (y < 32) ? (y >> 1) : 4'h0;  // 0-15 mapped to 0-31 pixels, single row
    wire [8:0] char_index_title = {1'b0, col_title[4:0]};  // 1 row x 30 columns

    wire [6:0] ascii_char_title, ascii_char_control, ascii_char_freq;
    wire [3:0] char_row_default = y[3:0];  // 0-15 for 16 pixels height
    wire [2:0] bit_addr_default = x[2:0];  // 0-7 for 8 pixels width
    wire [3:0] char_row_title = y[4:1];    // 0-15 for 16 pixels height
    wire [2:0] bit_addr_title = x[4:2];    // 0-7 for 16 pixels width
    wire [7:0] rom_data;
    wire ascii_bit, ascii_bit_on_title, ascii_bit_on_control, ascii_bit_on_freq;
    wire in_title_area, in_control_area, in_bars_area, in_freq_area;

    // Instantiate ASCII character ROM
    ascii_rom rom(
        .clk(clk),
        .addr({ascii_char, in_title_area ? char_row_title : char_row_default}),
        .data(rom_data)
    );

    // Instantiate text buffer for title
    title_buffer tb_title (
        .clk(clk),
        .addr(in_title_area ? char_index_title : char_index_default),
        .data(ascii_char_title)
    );

    // Instantiate text buffer for control panel
    control_buffer tb_control (
        .clk(clk),
        .addr(char_index_default),
        .dist_thousands(dist_thousands),
        .dist_hundreds(dist_hundreds),
        .dist_tens(dist_tens),
        .dist_ones(dist_ones),
        .x_tens(x_tens),
        .x_ones(x_ones),
        .y_tens(y_tens),
        .y_ones(y_ones),
        .mode_sw(mode_sw),
        .audio_select(audio_select),
        .last_rx_data(last_rx_data),
        .error_flag(error_flag),
        .data(ascii_char_control)
    );

    // Instantiate text buffer for frequency display
    freq_buffer tb_freq (
        .clk(clk),
        .addr(char_index_default),
        .distance_cm(distance_cm),
        .joystick_x(joystick_x),
        .mode_sw(mode_sw),
        .data(ascii_char_freq)
    );

    // Select bit address based on area (remove inversion for correct display)
    assign ascii_bit = rom_data[in_title_area ? bit_addr_title : bit_addr_default];

    // Define the display areas
    assign in_title_area = (x >= 80 && x < 560) && (y >= 0 && y < 32);      // 480 pixels (30 chars * 16 pixels)
    assign in_control_area = (x >= 500 && x < 640) && (y >= 120 && y < 240); // Control Panel
    assign in_bars_area = (x >= 20 && x < 500) && (y >= 70 && y < 320);      // Dancing Bars
    assign in_freq_area = (x >= 20 && x < 500) && (y >= 320 && y < 368);     // Frequency Display (rows 12-13)

    // Text display for each area
    wire [6:0] ascii_char = in_title_area ? ascii_char_title :
                           in_control_area ? ascii_char_control :
                           in_freq_area ? ascii_char_freq : 7'h20;

    assign ascii_bit_on_title = in_title_area ? ascii_bit : 1'b0;
    assign ascii_bit_on_control = in_control_area ? ascii_bit : 1'b0;
    assign ascii_bit_on_freq = in_freq_area ? ascii_bit : 1'b0;

    // --- Bars Area Logic ---
    wire [2:0] bar_index = (x - 100) / 60;  // 40 pixels wide + 20 pixels gap
    wire [9:0] bar_start_x = 100 + (bar_index * 60);
    wire in_bar = in_bars_area && (bar_index <= 6) && (x >= bar_start_x && x < bar_start_x + 40);

    // Bar height and frequency synchronization
    wire [19:0] effective_dist = (distance_cm < 30) ? 0 : (distance_cm > 1300) ? 1300 : (distance_cm - 30);
    wire [3:0] x_deviation = (joystick_x > 8) ? (joystick_x - 8) : (8 - joystick_x);
    wire [31:0] freq_val = (mode_sw == ULTRASONIC) ?
                           ((distance_cm < 30) ? 0 : (distance_cm > 1300) ? 0 : (1270 - effective_dist) * 25 / 1270) :
                           ((joystick_x == 8) ? 25 : (7 - x_deviation) * 25 / 7);

    // Bar heights for each mode
    wire [31:0] base_height = (mode_sw == ULTRASONIC) ? (effective_dist * 100 / 1270) : (freq_val * 250) / 25;
    wire [31:0] bar_height_0_6 = (mode_sw == IDLE) ? (relay_control[0] || relay_control[6] ? 150 : 0) :
                                (mode_sw == ULTRASONIC) ? base_height :
                                (mode_sw == MUSIC) ? (relay_control[0] || relay_control[6] ? 150 : 0) :
                                (freq_val * 250) / 25;
    wire [31:0] bar_height_1_5 = (mode_sw == IDLE) ? (relay_control[1] || relay_control[5] ? 150 : 0) :
                                (mode_sw == ULTRASONIC) ? base_height + 50 :
                                (mode_sw == MUSIC) ? (relay_control[1] || relay_control[5] ? 150 : 0) :
                                (freq_val * 250) / 25;
    wire [31:0] bar_height_2_4 = (mode_sw == IDLE) ? (relay_control[2] || relay_control[4] ? 150 : 0) :
                                (mode_sw == ULTRASONIC) ? base_height + 100 :
                                (mode_sw == MUSIC) ? (relay_control[2] || relay_control[4] ? 150 : 0) :
                                (freq_val * 250) / 25;
    wire [31:0] bar_height_3 = (mode_sw == IDLE) ? (relay_control[3] ? 150 : 0) :
                              (mode_sw == ULTRASONIC) ? base_height + 150 :
                              (mode_sw == MUSIC) ? (relay_control[3] ? 150 : 0) :
                              (freq_val * 250) / 25;

    wire [31:0] bar_height = (bar_index == 0 || bar_index == 6) ? bar_height_0_6 :
                            (bar_index == 1 || bar_index == 5) ? bar_height_1_5 :
                            (bar_index == 2 || bar_index == 4) ? bar_height_2_4 : bar_height_3;

    wire [9:0] bar_top_y = 320 - bar_height;
    wire in_bar_height = in_bar && (y >= bar_top_y && y < 320);

    // Bar color based on frequency (or mode)
    wire [31:0] red_value_base = (mode_sw == MUSIC) ? 15 : (25 - freq_val) * 15 / 25;  // Red in Music Mode
    wire [31:0] green_value_base = (mode_sw == MUSIC) ? 0 : (freq_val * 15) / 25;     // Green in other modes
    wire [31:0] blue_value_base = (mode_sw == MUSIC) ? 15 : 0;                        // Blue in Music Mode
    wire [3:0] red_bar = (red_value_base > 15) ? 4'hF : red_value_base[3:0];
    wire [3:0] green_bar = (green_value_base > 15) ? 4'hF : green_value_base[3:0];
    wire [3:0] blue_bar = (blue_value_base > 15) ? 4'hF : blue_value_base[3:0];

    // Ripple effect
    wire [31:0] ripple_offset = (clk) ? 5 : -5;
    wire [9:0] ripple_y = bar_top_y + ripple_offset;
    wire in_ripple = in_bar && (y >= bar_top_y && y < bar_top_y + 10);
    wire [3:0] red_ripple = (red_bar < 4'hD) ? red_bar + 2 : 4'hF;
    wire [3:0] green_ripple = (green_bar < 4'hD) ? green_bar + 2 : 4'hF;
    wire [3:0] blue_ripple = (blue_bar < 4'hD) ? blue_bar + 2 : 4'hF;

    // RGB Output
    always @(*) begin
        if (~video_on) begin
            red = 4'h0;
            green = 4'h0;
            blue = 4'h0;
        end
        else if (ascii_bit_on_title) begin
            red = 4'h0;
            green = 4'h0;
            blue = 4'hF;
        end
        else if (in_title_area) begin
            red = 4'h8;
            green = 4'hC;
            blue = 4'hE;
        end
        else if (ascii_bit_on_control) begin
            red = 4'h0;
            green = 4'h0;
            blue = 4'hF;
        end
        else if (in_control_area) begin
            red = 4'h8;
            green = 4'h8;
            blue = 4'h8;
        end
        else if (ascii_bit_on_freq) begin
            red = 4'h0;
            green = 4'h0;
            blue = 4'hF;
        end
        else if (in_freq_area) begin
            red = 4'h4;
            green = 4'hD;
            blue = 4'hC;
        end
        else if (in_bar_height) begin
            if (in_ripple) begin
                red = red_ripple;
                green = green_ripple;
                blue = blue_ripple;
            end else begin
                red = red_bar;
                green = green_bar;
                blue = blue_bar;
            end
        end
        else if (in_bars_area) begin
            red = 4'h0;
            green = 4'h0;
            blue = 4'h2;
        end
        else begin
            red = 4'h0;
            green = 4'h0;
            blue = 4'h0;
        end
    end

endmodule