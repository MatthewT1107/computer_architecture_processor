// top level cpu module
include "alu.sv"
include "control.sv"
include "immgen.sv"
include "instruction_register.sv"
include "programcounter.sv"
include "register.sv"

module cpu (
    input logic clk,
    input logic reset,

    output logic [31:0] imem_address,
    input logic [31:0] imem_data_out,

    output logic [2:0] funct3,
    output logic dmem_wren,
    output logic [31:0] dmem_address,
    output logic [31:0] dmem_data_in,
    input logic [31:0] dmem_data_out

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

// Program Counter signals
logic [31:0] PC_in;
logic [31:0] PC_out;
logic [31:0] Next_to_PC;
logic [31:0] pc_target_address;

// Control signals
logic branch_taken;
logic alu_force_add;
logic PC_write_enable;  
logic pc_sel;
logic Sel_op1;
logic Sel_op2;
logic [1:0] rd_sel;

Instruction_Register ir (
    .clk(clk),
    .reset(reset),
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

Program_Counter pc_inst (
    .clk(clk),
    .reset(reset),
    .PC_write_enable(PC_write_enable),
    .PC_in(PC_in),
    .PC_out(PC_out)
);

PC_Adder pc_adder (
    .from_PC(PC_out),
    .Next_to_PC(Next_to_PC)
);

assign imem_address = PC_out; // instruction memory address is the current program counter value

control_unit control_inst (
    .clk(clk),
    .reset(reset),
    .instruction(instruction),
    .branch_taken(branch_taken),
    .PC_write_enable(PC_write_enable),
    .IR_write_enable(IR_write_enable),
    .alu_force_add(alu_force_add),
    .pc_sel(pc_sel),
    .Sel_op1(Sel_op1),
    .Sel_op2(Sel_op2),
    .rd_sel(rd_sel),
    .we(register_we),
    .dmem_wren(dmem_wren)
);

alu_control alu_control_inst (
    .opcode(instruction[6:0]),
    .funct3(instruction[14:12]),
    .funct7(instruction[31:25]),
    .alu_force_add(alu_force_add),
    .alu_operation(alu_operation)
);


// Assigning pc
assign pc_target_address = {alu_result[31:1], 1'b0}; // target address is the alu output with the last bit set to 0
assign PC_in = pc_sel ? pc_target_address : Next_to_PC; // if pc_sel is true, use target address else use next pc

// Assigning register signals to instruction bits
assign register_dest = instruction[11:7];  // rd
assign read_source_1 = instruction[19:15]; // rs1
assign read_source_2 = instruction[24:20]; // rs2
// For funct3's output to memory
assign funct3 = instruction[14:12];


// ALU Input Wiring
// Sel_op[x] is a mux indicated by ?
// Following ? Are the mux's 1 and 0 input
assign alu_a = Sel_op1 ? PC_out : read_data_1; // read_data_1 = rs1v
assign alu_b = Sel_op2 ? immediate : read_data_2; // read_data_2 = rs2v
// Alu result
assign dmem_address = alu_result;
// rd_sel mux into write_data (rdv)
always_comb begin
    case (rd_sel)
        2'b00: write_data = alu_result; 
        2'b01: write_data = dmem_data_out;
        2'b10: write_data = Next_to_PC;
        2'b11: write_data = immediate;
        default: write_data = 32'd0;
    endcase
end

assign dmem_data_in = read_data_2;

// Branch logic
assign pc_in = pc_sel ? pc_target_address : Next_to_PC; // if pc_sel is true, use target address else use next pc

always_comb begin
    case (instruction[14:12]) // funct3 used to determine branch type
        3'b000: branch_taken  = (read_data_1 == read_data_2); //  gives 1 for beq branch if equal
        3'b001: branch_taken = (read_data_1 != read_data_2); // bne branch if not equal
        3'b100: branch_taken = ($signed(read_data_1) < $signed(read_data_2)); // blt branch if less than ($signed tells System Verilog to treat the 32 bits as a two's complement number, so most significant bit is the sign bit)
        3'b101: branch_taken = ($signed(read_data_1) >= $signed(read_data_2)); // bge branch if greater than or equal to 
        3'b110: branch_taken = (read_data_1 < read_data_2); // bltu branch if less than 
        3'b111: branch_taken = (read_data_1 >= read_data_2); // bgeu branch if greater than or equal to
        default: branch_taken = 1'b0; // for all other instructions, branch_taken is 0

    endcase
end

endmodule