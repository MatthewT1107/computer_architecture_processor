// top level cpu module

module cpu (
    input logic clk,

    output logic [31:0] imem_address,
    input logic [31:0] imem_data_out,

    output logic [2:0] funct3,
    output logic [31:0] dmem_wren,
    output logic [31:0] dmem_address,
    output logic [31:0] dmem_data_in,
    output logic [31:0] dmem_data_out

);
// Internal signals
logic IR_write_enable;
logic [31:0] instruction;
logic [31:0] immediate;

// ALU signals
logic [31:0] alu_a;
logic [31:0] alu_b;
logic [3:0] alu_operation;
logic [31:0] alu_result;    

// Register signals
logic register_we;
logic [4:0] register_dest; 
logic [31:0] write_data;
logic [4:0] read_source_1;
logic [4:0] read_source_2;
logic [31:0] read_data_1;
logic [31:0] read_data_2;

// Assigning register signals to instruction bits
assign register_dest = instruction[11:7];  // rd
assign read_source_1 = instruction[19:15]; // rs1
assign read_source_2 = instruction[24:20]; // rs2
// 
assign funct3 = instruction[14:12];

Instruction_Register ir (
    .clk(clk),
    .reset(1'b0),
    .IR_write_enable(IR_write_enable),
    .instruction_in(imem_data_out),
    .instruction_out(instruction)
);

Immediate_Generator immgen (
    .instruction(instruction),
    .imm_out(immediate)
);

ALU alu_inst (
    .a(alu_a),
    .b(alu_b),
    .alu_operation(alu_operation),
    .result(alu_result)
);

Register register_inst (
    .clk(clk),
    .we(register_we),
    .rd(register_dest),
    .wd(write_data),
    .rs1(read_source_1),
    .rs2(read_source_2),
    .rd1(read_data_1),
    .rd2(read_data_2)

);
endmodule