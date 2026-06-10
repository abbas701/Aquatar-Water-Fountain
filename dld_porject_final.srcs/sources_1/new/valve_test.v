`timescale 1ns / 1ps
module switch_control (
    input wire [6:0] switches,    // 7 switches to control I/O ports
    output wire [6:0] io_ports,   // 7 I/O ports controlled by switches
    output wire motor             // Motor control, always on
);

    // Directly map switches to I/O ports
    assign io_ports = switches;

    // Motor is always on
    assign motor = 1'b1;

endmodule