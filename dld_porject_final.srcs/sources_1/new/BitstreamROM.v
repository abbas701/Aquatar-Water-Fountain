module BitstreamROM (
    input wire clk,
    input wire rst,
    input wire [3:0] audio_select,  // Input to select audio file (0-9)
    output reg [6:0] data_out
);

    // Memory arrays for each audio file (now ~6000 lines due to skipping)
    reg [6:0] rom_0 [0:5999];  // audio0.coe
    reg [6:0] rom_1 [0:5999];  // audio1.coe
    reg [6:0] rom_2 [0:5999];  // audio2.coe
    reg [6:0] rom_3 [0:5999];  // audio3.coe
    reg [6:0] rom_4 [0:5999];  // audio4.coe
    reg [6:0] rom_5 [0:5999];  // audio5.coe
    reg [6:0] rom_6 [0:5999];  // audio6.coe
    reg [6:0] rom_7 [0:5999];  // audio7.coe
    reg [6:0] rom_8 [0:5999];  // audio8.coe
    reg [6:0] rom_9 [0:5999];  // audio9.coe

    reg [12:0] addr = 0;       // 13-bit address for 0-5999 (2^13 = 8192 > 6000)
    reg [21:0] tick_counter = 0;  // 22 bits to handle 4M
    wire tick = (tick_counter == 3999999);  // 40ms at 100MHz (100M * 0.04s = 4M cycles)

    // Load all .coe files at synthesis time
    initial begin
        $readmemb("audio0.coe", rom_0);
        $readmemb("audio1.coe", rom_1);
        $readmemb("audio2.coe", rom_2);
        $readmemb("audio3.coe", rom_3);
        $readmemb("audio4.coe", rom_4);
        $readmemb("audio5.coe", rom_5);
        $readmemb("audio6.coe", rom_6);
        $readmemb("audio7.coe", rom_7);
        $readmemb("audio8.coe", rom_8);
        $readmemb("audio9.coe", rom_9);
    end

    // Address counter
    always @(posedge clk) begin
        if (rst) begin
            addr <= 0;
            tick_counter <= 0;
        end else begin
            if (tick) begin
                if (addr < 5999)  // Stop at the last entry
                    addr <= addr + 1;
                tick_counter <= 0;
            end else begin
                tick_counter <= tick_counter + 1;
            end
        end
    end

    // Select the appropriate memory array based on audio_select
    always @(posedge clk) begin
        case (audio_select)
            4'd0: data_out <= rom_0[addr];
            4'd1: data_out <= rom_1[addr];
            4'd2: data_out <= rom_2[addr];
            4'd3: data_out <= rom_3[addr];
            4'd4: data_out <= rom_4[addr];
            4'd5: data_out <= rom_5[addr];
            4'd6: data_out <= rom_6[addr];
            4'd7: data_out <= rom_7[addr];
            4'd8: data_out <= rom_8[addr];
            4'd9: data_out <= rom_9[addr];
            default: data_out <= rom_0[addr];  // Default to audio0
        endcase
    end

endmodule