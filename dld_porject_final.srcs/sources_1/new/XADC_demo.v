`timescale 1ns / 1ps
module XADCdemo(
   input CLK100MHZ,
   input vauxp6,      // X-axis (channel 6)
   input vauxn6,
   input vauxp14,     // Y-axis (channel 14)
   input vauxn14,
   output wire [3:0] Vrx,  // X-axis joystick value (0?15)
   output wire [3:0] Vry   // Y-axis joystick value (0?15)
);

   wire enable;  
   wire ready;
   wire [15:0] data;   
   reg [6:0] Address_in;     
   reg [3:0] vrx_reg, vry_reg;  // Internal registers for X and Y
   reg sw, next_sw;
   reg [32:0] delay;

   // XADC instantiation
   xadc_wiz_0 XLXI_7 (
       .daddr_in(Address_in),
       .dclk_in(CLK100MHZ), 
       .den_in(enable), 
       .di_in(16'h0000), 
       .dwe_in(1'b0), 
       .busy_out(),                    
       .vauxp6(vauxp6),    // X-axis
       .vauxn6(vauxn6),
       .vauxp7(1'b0),      // Not used
       .vauxn7(1'b0),
       .vauxp14(vauxp14),  // Y-axis
       .vauxn14(vauxn14),
       .vauxp15(1'b0),     // Not used
       .vauxn15(1'b0),
       .vn_in(1'b0), 
       .vp_in(1'b0), 
       .alarm_out(), 
       .do_out(data), 
       .eoc_out(enable),
       .channel_out(),
       .drdy_out(ready)
   );
                     
   initial begin
      sw = 0;
      next_sw = 0;
      Address_in = 7'h16;  // Start with X-axis channel (channel 6)
      vrx_reg = 0;
      vry_reg = 0;
      delay = 0;
   end
      
   // Delay counter to toggle between X and Y channels
   always @(posedge CLK100MHZ) begin
       if (delay == 5000000) begin  // 50ms at 100MHz
           delay <= 0;
       end
       else begin
           delay <= delay + 1;
       end
   end

   // Toggle sw when ready and delay expires
   always @(posedge CLK100MHZ) begin
       if (delay == 5000000 && ready) begin
           sw <= ~sw;
       end
   end

   // Update Address_in based on sw
   always @(posedge CLK100MHZ) begin
       if (sw == 0)
           Address_in <= 7'h16; // VAUXP6/VAUXN6 (X-axis, channel 6)
       else
           Address_in <= 7'h1e; // VAUXP14/VAUXN14 (Y-axis, channel 14)
   end

   // Update Vrx and Vry when data is ready
   always @(posedge CLK100MHZ) begin
       if (ready) begin
           if (sw == 0) begin
               vrx_reg <= data[15:12];  // Update X-axis value
           end
           else begin
               vry_reg <= data[15:12];  // Update Y-axis value
           end
       end
   end

   // Output raw X and Y values
   assign Vrx = vrx_reg;
   assign Vry = vry_reg;

endmodule