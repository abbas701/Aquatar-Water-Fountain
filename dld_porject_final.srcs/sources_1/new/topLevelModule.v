`timescale 1ns / 1ps

module top_level (
    input wire clk_100MHz,    // 100MHz system clock
    input wire reset,         // System reset
    input wire [6:0] switches,// 7 slider switches for valve control in IDLE mode (sw[15:9] on Basys 3)
    output reg [1:0] mode_led,// Mode LEDs (00: IDLE, 01: Ultrasonic, 10: Joystick, 11: Music) - LSB on P1, MSB on L1
    output wire trigger,      // Ultrasonic sensor trigger
    input wire echo,          // Ultrasonic sensor echo
    input wire vauxp6,        // Joystick X-axis (PMOD JA1)
    input wire vauxn6,        // Joystick X-axis (PMOD JA7)
    input wire vauxp14,       // Joystick Y-axis (PMOD JA2)
    input wire vauxn14,       // Joystick Y-axis (PMOD JA8)
    output wire hsync,        // VGA horizontal sync
    output wire vsync,        // VGA vertical sync
    output wire [3:0] red,    // VGA red output (4 bits)
    output wire [3:0] green,  // VGA green output (4 bits)
    output wire [3:0] blue,   // VGA blue output (4 bits)
    output wire [6:0] seg,    // Seven-segment display segments (a-g, active-low)
    output wire [3:0] an,     // Seven-segment display anodes (digit select, active-low)
    output reg [6:0] relay_control,  // 7-bit relay control register (Relay 0 to Relay 6)
    output reg motor_enable,  // Motor enable signal (1 = on, 0 = off)
    output wire tx,           // UART transmit pin (to A18 for audio)
    input wire rx             // UART receive pin (from JDY-31 Bluetooth)
);

    // Parameters
    parameter CLK_FREQ = 100000000;  // 100 MHz clock
    parameter BAUD_RATE = 9600;      // Baud rate for Bluetooth
    parameter CLOCKS_PER_BIT = CLK_FREQ / BAUD_RATE;  // ~10,416 clocks per bit
    parameter TIMEOUT_THRESHOLD = 500000000;  // 5 seconds at 100MHz (500M cycles)

    // Mode states
    localparam IDLE = 2'b00;
    localparam ULTRASONIC = 2'b01;
    localparam JOYSTICK = 2'b10;
    localparam MUSIC = 2'b11;

    // Signals for ultrasonic sensor
    wire [19:0] distance_cm;  // Distance from ultrasonic sensor
    reg [19:0] prev_distance_cm = 0;  // Previous distance value for safety check
    wire [19:0] effective_dist;  // Effective distance for ultrasonic mode
    wire [31:0] duty_ratio;      // Duty cycle ratio for ultrasonic mode

    // Signals for joystick
    wire [3:0] joystick_x, joystick_y;  // Raw X and Y values (0-15)
    wire [31:0] duty_ratio_joy;  // Duty cycle ratio for joystick mode
    wire [25:0] duty_on_limit;   // Duty on limit for joystick mode PWM

    // Signals for VGA
    wire video_on;
    wire p_tick;
    wire [9:0] x, y;

    // Audio signals
    wire [3:0] audio_select;    // Internal wire for audio_select
    reg [3:0] audio_select_reg; // Internal register for audio_select
    assign audio_select = audio_select_reg;  // Connect reg to wire

    // Audio finish detection (proxy: stable audio_select for a short period)
    reg [19:0] audio_stable_counter = 0;  // Counter to detect audio finish
    localparam AUDIO_STABLE_THRESHOLD = 1000000;  // Approx 10ms at 100MHz
    reg audio_finished = 0;

    // Audio data from ROM
    wire [6:0] audio_data;  // 7-bit wire to match relay_control

    // UART signals (for audio and Bluetooth)
    reg tx_start = 0;
    reg [7:0] tx_data;
    reg [3:0] prev_audio_select = 0;
    reg tx_done = 0;  // Flag to prevent repeated UART transmissions

    // Bluetooth receive signals
    wire [7:0] rx_data;
    wire rx_done;
    reg [7:0] last_rx_data = 0;  // Store last received command
    reg error_flag = 0;          // Flag for invalid commands

    // Bluetooth timeout detection
    reg [31:0] bt_timeout_counter = 0;
    reg use_bluetooth = 1;  // Flag to indicate if Bluetooth is active
    reg bluetooth_mode_set = 0;  // Flag to indicate if a mode has been set via Bluetooth

    // Bluetooth timeout counter
    always @(posedge clk_100MHz or posedge reset) begin
        if (reset) begin
            bt_timeout_counter <= 0;
            use_bluetooth <= 1;  // Start with Bluetooth as primary
            bluetooth_mode_set <= 0;
        end else begin
            if (rx_done) begin
                bt_timeout_counter <= 0;  // Reset counter on new Bluetooth command
                use_bluetooth <= 1;       // Use Bluetooth control
                // Set flag if a mode command is received
                if (rx_data == 8'h41 || rx_data == 8'h42 || rx_data == 8'h43 || rx_data == 8'h44) begin
                    bluetooth_mode_set <= 1;
                end
            end else if (bt_timeout_counter < TIMEOUT_THRESHOLD) begin
                bt_timeout_counter <= bt_timeout_counter + 1;
            end else begin
                use_bluetooth <= 0;  // Switch to inactive if no commands received
            end
        end
    end

    // Combined mode and audio selection logic
    always @(posedge clk_100MHz or posedge reset) begin
        if (reset) begin
            mode_led <= 2'b00;
            relay_control <= 7'b0;
            motor_enable <= 0;
            audio_select_reg <= 0;
            last_rx_data <= 0;
            error_flag <= 0;
            toggle_counter <= 0;
            toggle <= 0;
            duty_counter <= 0;
            prev_distance_cm <= 0;
        end else begin
            // Update mode_led based on Bluetooth commands only
            if (rx_done) begin
                last_rx_data <= rx_data;  // Store the received command
                error_flag <= 0;  // Reset error flag
                case (rx_data)
                    8'h41: mode_led <= IDLE;    // 'A' -> IDLE
                    8'h42: mode_led <= ULTRASONIC;  // 'B' -> ULTRASONIC
                    8'h43: mode_led <= JOYSTICK;    // 'C' -> JOYSTICK
                    8'h44: mode_led <= MUSIC;       // 'D' -> MUSIC
                    8'h30: if (mode_led == MUSIC) audio_select_reg <= 0; else if (mode_led == IDLE) relay_control[0] <= ~relay_control[0];
                    8'h31: if (mode_led == MUSIC) audio_select_reg <= 1; else if (mode_led == IDLE) relay_control[1] <= ~relay_control[1];
                    8'h32: if (mode_led == MUSIC) audio_select_reg <= 2; else if (mode_led == IDLE) relay_control[2] <= ~relay_control[2];
                    8'h33: if (mode_led == MUSIC) audio_select_reg <= 3; else if (mode_led == IDLE) relay_control[3] <= ~relay_control[3];
                    8'h34: if (mode_led == MUSIC) audio_select_reg <= 4; else if (mode_led == IDLE) relay_control[4] <= ~relay_control[4];
                    8'h35: if (mode_led == MUSIC) audio_select_reg <= 5; else if (mode_led == IDLE) relay_control[5] <= ~relay_control[5];
                    8'h36: if (mode_led == MUSIC) audio_select_reg <= 6; else if (mode_led == IDLE) relay_control[6] <= ~relay_control[6];
                    8'h37: if (mode_led == MUSIC) audio_select_reg <= 7;
                    8'h38: if (mode_led == MUSIC) audio_select_reg <= 8;
                    8'h39: if (mode_led == MUSIC) audio_select_reg <= 9;
                    8'h23: begin  // '#' -> Toggle play/pause in MUSIC mode
                        if (mode_led == MUSIC) motor_enable <= ~motor_enable;
                        else error_flag <= 1;
                    end
                    default: error_flag <= 1;  // Invalid command
                endcase
            end

            // Update counters and relay control
            if (distance_cm > 0) begin
                prev_distance_cm <= distance_cm;
            end

            if (mode_led == ULTRASONIC) begin
                if (toggle_counter >= counter_limit_0) begin
                    toggle_counter <= 0;
                    toggle <= ~toggle;
                end else begin
                    toggle_counter <= toggle_counter + 1;
                end
                if (effective_dist < 670) begin
                    relay_control[4] <= (duty_counter < (counter_limit_0 * duty_ratio) / 100) && toggle;
                    relay_control[5] <= (duty_counter < (counter_limit_0 * duty_ratio) / 100) && toggle;
                    relay_control[6] <= (duty_counter < (counter_limit_0 * duty_ratio) / 100) && toggle;
                    relay_control[0] <= 0;
                    relay_control[1] <= 0;
                    relay_control[2] <= 0;
                    relay_control[3] <= 0;
                end else begin
                    relay_control[0] <= (duty_counter < (counter_limit_0 * duty_ratio) / 100) && toggle;
                    relay_control[1] <= (duty_counter < (counter_limit_0 * duty_ratio) / 100) && toggle;
                    relay_control[2] <= (duty_counter < (counter_limit_0 * duty_ratio) / 100) && toggle;
                    relay_control[3] <= (duty_counter < (counter_limit_0 * duty_ratio) / 100) && toggle;
                    relay_control[4] <= 0;
                    relay_control[5] <= 0;
                    relay_control[6] <= 0;
                end
                if (distance_cm == 0 && prev_distance_cm > 30) begin
                    motor_enable <= 1;
                end else begin
                    motor_enable <= (distance_cm < 30) ? 0 : 1;
                end
            end else if (mode_led == JOYSTICK) begin
                if (toggle_counter >= counter_limit_joy_0) begin
                    toggle_counter <= 0;
                    toggle <= ~toggle;
                end else begin
                    toggle_counter <= toggle_counter + 1;
                end
                relay_control <= 7'b0000000;
                if (joystick_x == 8) begin
                    relay_control[3] <= (duty_counter < duty_on_limit) && toggle;
                end else if (joystick_x == 9 || joystick_x == 10) begin
                    relay_control[4] <= (duty_counter < duty_on_limit) && toggle;
                end else if (joystick_x == 11 || joystick_x == 12) begin
                    relay_control[5] <= (duty_counter < duty_on_limit) && toggle;
                end else if (joystick_x >= 13 && joystick_x <= 15) begin
                    relay_control[6] <= (duty_counter < duty_on_limit) && toggle;
                end else if (joystick_x >= 5 && joystick_x <= 7) begin
                    relay_control[2] <= (duty_counter < duty_on_limit) && toggle;
                end else if (joystick_x >= 3 && joystick_x <= 4) begin
                    relay_control[1] <= (duty_counter < duty_on_limit) && toggle;
                end else if (joystick_x >= 0 && joystick_x <= 2) begin
                    relay_control[0] <= (duty_counter < duty_on_limit) && toggle;
                end
                motor_enable <= 1;
            end else if (mode_led == MUSIC) begin
                relay_control <= audio_data;
                motor_enable <= audio_finished ? 0 : motor_enable;
            end else begin  // IDLE
                // relay_control updated via Bluetooth commands
                motor_enable <= (relay_control == 7'b0) ? 0 : 1;
                toggle_counter <= 0;
                toggle <= 0;
            end

            if (toggle_counter == 0) begin
                duty_counter <= 0;
            end else if (duty_counter < (mode_led == ULTRASONIC ? counter_limit_0 : 26'd4000000)) begin
                duty_counter <= duty_counter + 1;
            end

            // Trigger UART transmission when audio_select_reg changes
            if (audio_select_reg != prev_audio_select && !tx_done) begin
                tx_data <= {4'b0000, audio_select_reg};  // Pad audio_select to 8 bits
                tx_start <= 1;
                prev_audio_select <= audio_select_reg;
                tx_done <= 1;
            end else if (audio_finished && tx_done) begin
                tx_done <= 0;  // Reset tx_done after audio finishes
            end else begin
                tx_start <= 0;  // Default state
            end
        end
    end

    // Instantiate UART transmitter (for audio)
    uart_tx uart_transmitter (
        .clk(clk_100MHz),
        .rst(reset),
        .tx_start(tx_start),
        .tx_data(tx_data),
        .tx_serial(tx)
    );

    // Instantiate UART receiver (for Bluetooth)
    uart_rx uart_receiver (
        .clk(clk_100MHz),
        .reset(reset),
        .rx_serial(rx),
        .rx_data(rx_data),
        .rx_done(rx_done)
    );

    // Instantiate BitstreamROM
    BitstreamROM audio_rom (
        .clk(clk_100MHz),
        .rst(reset),
        .audio_select(audio_select),
        .data_out(audio_data)
    );

    // Ultrasonic sensor module
    ultrasonic_display ultrasonic (
        .clk(clk_100MHz),
        .reset(reset),
        .trigger(trigger),
        .echo(echo),
        .distance_cm(distance_cm)
    );

    // Joystick module (XADCdemo)
    XADCdemo joystick (
        .CLK100MHZ(clk_100MHz),
        .vauxp6(vauxp6),
        .vauxn6(vauxn6),
        .vauxp14(vauxp14),
        .vauxn14(vauxn14),
        .Vrx(joystick_x),
        .Vry(joystick_y)
    );

    // VGA controller
    vga_controller vga (
        .clk_100MHz(clk_100MHz),
        .reset(reset),
        .video_on(video_on),
        .hsync(hsync),
        .vsync(vsync),
        .p_tick(p_tick),
        .x(x),
        .y(y)
    );

    // Convert distance to BCD
    wire [19:0] clamped_dist = (distance_cm > 1500) ? 1500 : distance_cm;
    wire [3:0] dist_thousands, dist_hundreds, dist_tens, dist_ones;
    bin2bcd dist_bcd (
        .bin(clamped_dist),
        .thousands(dist_thousands),
        .hundreds(dist_hundreds),
        .tens(dist_tens),
        .ones(dist_ones)
    );

    // Convert joystick X and Y to BCD
    wire [3:0] x_tens, x_ones, y_tens, y_ones;
    bin2bcd x_bcd (
        .bin({12'b0, joystick_x}),
        .thousands(),
        .hundreds(),
        .tens(x_tens),
        .ones(x_ones)
    );

    bin2bcd y_bcd (
        .bin({12'b0, joystick_y}),
        .thousands(),
        .hundreds(),
        .tens(y_tens),
        .ones(y_ones)
    );

    // ASCII display module
    ascii_test display (
        .clk(clk_100MHz),
        .video_on(video_on),
        .x(x),
        .y(y),
        .dist_thousands(dist_thousands),
        .dist_hundreds(dist_hundreds),
        .dist_tens(dist_tens),
        .dist_ones(dist_ones),
        .x_tens(x_tens),
        .x_ones(x_ones),
        .y_tens(y_tens),
        .y_ones(y_ones),
        .joystick_x(joystick_x),
        .joystick_y(joystick_y),
        .distance_cm(distance_cm),
        .mode_sw(mode_led),  // Use mode_led (controlled by Bluetooth)
        .relay_control(relay_control),
        .audio_select(audio_select),
        .last_rx_data(last_rx_data),
        .error_flag(error_flag),
        .red(red),
        .green(green),
        .blue(blue)
    );

    // Seven-segment display controller
    seven_segment_controller sseg (
        .clk(clk_100MHz),
        .reset(reset),
        .thousands(dist_thousands),
        .hundreds(dist_hundreds),
        .tens(dist_tens),
        .ones(dist_ones),
        .seg(seg),
        .an(an)
    );

    // Assign effective_dist and duty_ratio for ULTRASONIC mode
    assign effective_dist = (distance_cm < 30) ? 0 : (distance_cm > 1300) ? 1270 : (distance_cm - 30);
    assign duty_ratio = (effective_dist < 670) ? (effective_dist * 100) / 670 : ((effective_dist - 670) * 100) / 600;

    // Assign duty_ratio_joy and duty_on_limit for JOYSTICK mode
    assign duty_ratio_joy = (joystick_y <= 8) ? (joystick_y * 50) / 8 : 100;
    assign duty_on_limit = (26'd4000000 * duty_ratio_joy) / 100;

    // Counter limits
    wire [31:0] freq_scaling = (1270 - effective_dist) * 26'd4000000 / 1270;
    wire [25:0] base_limit_0_6 = 26'd0;
    wire [25:0] base_limit_1_5 = 26'd500000;
    wire [25:0] base_limit_2_4 = 26'd1000000;
    wire [25:0] base_limit_3   = 26'd1500000;

    wire [25:0] counter_limit_0 = (distance_cm < 30) ? 26'd0 : (distance_cm > 1300) ? 26'd1 : base_limit_0_6 + freq_scaling;
    wire [25:0] counter_limit_1 = (distance_cm < 30) ? 26'd0 : (distance_cm > 1300) ? 26'd1 : base_limit_1_5 + freq_scaling;
    wire [25:0] counter_limit_2 = (distance_cm < 30) ? 26'd0 : (distance_cm > 1300) ? 26'd1 : base_limit_2_4 + freq_scaling;
    wire [25:0] counter_limit_3 = (distance_cm < 30) ? 26'd0 : (distance_cm > 1300) ? 26'd1 : base_limit_3 + freq_scaling;
    wire [25:0] counter_limit_4 = (distance_cm < 30) ? 26'd0 : (distance_cm > 1300) ? 26'd1 : base_limit_2_4 + freq_scaling;
    wire [25:0] counter_limit_5 = (distance_cm < 30) ? 26'd0 : (distance_cm > 1300) ? 26'd1 : base_limit_1_5 + freq_scaling;
    wire [25:0] counter_limit_6 = (distance_cm < 30) ? 26'd0 : (distance_cm > 1300) ? 26'd1 : base_limit_0_6 + freq_scaling;

    wire [25:0] counter_limit_joy_0 = 26'd4000000;
    wire [25:0] counter_limit_joy_1 = 26'd4000000;
    wire [25:0] counter_limit_joy_2 = 26'd4000000;
    wire [25:0] counter_limit_joy_3 = 26'd4000000;
    wire [25:0] counter_limit_joy_4 = 26'd4000000;
    wire [25:0] counter_limit_joy_5 = 26'd4000000;
    wire [25:0] counter_limit_joy_6 = 26'd4000000;

    // Internal registers for counters
    reg [25:0] toggle_counter;
    reg toggle;
    reg [25:0] duty_counter;

endmodule