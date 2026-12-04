`include "memory/memory.sv"
`include "CPU.sv"

module top (
    input logic clk, 
    output logic LED, 
    output logic RGB_R, 
    output logic RGB_G, 
    output logic RGB_B
);

    // power on reset logic
    logic [3:0] reset_counter = 4'b0; // counter to hold reset high for a few cycles
    logic reset; 

    always_ff @(posedge clk) 
        // hold reset high for a 15 cycles to allow memory to initialize
        if (reset_counter != 4'hF) 
            reset_counter <= reset_counter + 1; // increment counter until it reaches 15
    assign reset = (reset_counter != 4'hF); // reset is high until counter reaches 15
    
    logic [31:0] imem_address; // address to instruction memory
    logic [31:0] imem_data_out; // data from instruction memory
    logic [2:0] funct3; // funct3 field of instruction
    logic dmem_wren; // write enable for data memory
    logic [31:0] dmem_address; // address to data memory
    logic [31:0] dmem_data_in; // data to write to data memory
    logic [31:0] dmem_data_out; // data from data memory
    logic led; // led output from memory
    logic red; // red output from memory
    logic green; // green output from memory
    logic blue; // blue output from memory      

    cpu cpu_inst (
        .clk(clk), 
        .reset(reset), 
        .imem_address(imem_address), 
        .imem_data_out(imem_data_out), 
        .funct3(funct3), 
        .dmem_wren(dmem_wren), 
        .dmem_address(dmem_address), 
        .dmem_data_in(dmem_data_in), 
        .dmem_data_out(dmem_data_out)
    );
    
    memory #(
        .IMEM_INIT_FILE_PREFIX  ("CPU/memory/rv32i_test")
    ) u1 (
        .clk            (clk), 
        .funct3         (funct3), 
        .dmem_wren      (dmem_wren), 
        .dmem_address   (dmem_address), 
        .dmem_data_in   (dmem_data_in), 
        .imem_address   (imem_address), 
        .imem_data_out  (imem_data_out), 
        .dmem_data_out  (dmem_data_out), 
        .reset          (), // not used in memory module
        .led            (led), 
        .red            (red), 
        .green          (green), 
        .blue           (blue)
    );

    assign LED = ~led;
    assign RGB_R = ~red;
    assign RGB_G = ~green;
    assign RGB_B = ~blue;

endmodule
