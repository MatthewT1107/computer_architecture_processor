`timescale 1ns/1ps
`include "top.sv"
module tb_top;
    logic clk = 0;
    wire LED, RGB_R, RGB_B, RGB_G;
    logic reset;

    top dut (
        .clk(clk),
        .LED(LED),
        .RGB_R(RGB_R),
        .RGB_G(RGB_G),
        .RGB_B(RGB_B)
    );

    always begin
        #5;
        clk = ~clk;
    end

    initial begin
        $dumpfile("top.vcd");
        $dumpvars(0, tb_top);
        #100000
        $finish;
    end


endmodule