// control fsm

module control_unit (
    input logic clk,
    input logic reset,
    input logic [31:0] instruction,
    input logic branch_taken, // branch_taken signal from ALU ( if rs1  and rs2 satisfy branch condition, then branch_taken = 1/ jump to target,  otherwise 0/ continue)
    output logic PC_write_enable, // write enable for program counter
    output logic IR_write_enable, // write enable for instruction register
    output logic alu_force_add, // force ALU to add for PC update
    output logic pc_sel, // select PC input
    output logic Sel_op1, // select ALU input 1 and 2
    output logic Sel_op2, // select ALU input 1 and 2
    output logic [1:0]rd_sel, // select destination register
    output logic we, // write enable
    output logic dmem_wren // write enable for data memory

);

// enum gives assigns states to numbers (FETCH1 is assigned to 0), state is stored in 3 bits which fits the 7 states we have. 
// state is a register that hold current step of program 
typedef enum logic [2:0] { 
    FETCH1, // program counter is used to get instruction from memory
    FETCH2, // instruction is stored in instruction register 
    DECODE, // decodes instruction 
    EXECUTE, // ALU computes output 
    MEM,     // saved ALU output is used as memory address
    WB,     //  output is written to destination register
    BRANCH // branch target is know so PC updates the data
} state_t;

state_t state = FETCH1; // step we are on right now, starting at FETCH1

logic [6:0] opcode; // last 7 bits of instruction are opcode 
assign opcode = instruction[6:0]; // set 7 bits of instruction as opcode

//opcodes
localparam [6:0] op_Rtype = 7'b0110011; // add, sub, and, or, xor
localparam [6:0] op_Itype = 7'b0010011; // addi, andi, ori, xori
localparam [6:0] op_load = 7'b0000011; // itype L (load)
localparam [6:0] op_store = 7'b0100011; // stype (store)
localparam [6:0] op_branch = 7'b1100011; // btype (branch)
localparam [6:0] op_jal = 7'b1101111; // jal (jump and link)
localparam [6:0] op_jalr = 7'b1100111; // jalr (jump and link register)
localparam [6:0] op_lui = 7'b0110111; // load upper immediate
localparam [6:0] op_auipc = 7'b0010111; // add upper immediate

always_ff @(posedge clk) begin
    if(reset)
        state <= FETCH1; // reset state to FETCH1 when reset signal is high
    else begin
        case (state) 
            FETCH1 : state <= FETCH2; // instruction is fetched from memory 
            FETCH2 : state <= DECODE; // instruction is stored in instruction register and decoded
            DECODE : begin
                if (opcode == op_lui) // if in decode state, and load upper immediate instruction is detected, write the immediate value to the destination register and go to write back state
                    state <= WB;
                else 
                    state <= EXECUTE; // for all other instructions, go to execute state
            end
            EXECUTE : begin
                if (opcode == op_load || opcode == op_store) // if in execute state, and load or store instruction is detected, go to memory state
                    state <= MEM;
                else if (opcode == op_branch) // if in execute state, and branch instruction is detected, go to branch state
                    state <= BRANCH;
                else  // for all other instructions, go to write back state
                    state <= WB;
            end
            MEM : begin
                if (opcode == op_load) // if in memory state, and load instruction is detected, go to write back state 
                    state <= WB; // loaded data arrives in next cycle
                else 
                    state <= FETCH1; // for store instruction, go back to fetch state to get next instruction
            end
            WB : state <= FETCH1; // after write back, go back to fetch state to get next instruction
            BRANCH : state <= FETCH1; // after branch, go back to fetch state to get next instruction
            default: state <= FETCH1; // default case, go back to fetch state to get next instruction
        endcase
    end
end

always_comb begin
    // default control signals to 0
    Sel_op1 = 1'b0;
    Sel_op2 = 1'b0;
    alu_force_add = 1'b0;

    case(opcode)
        op_Rtype: ; // dont change control signlas for r-type
        op_Itype: Sel_op2 = 1'b1; // swap rs2 with immediate value for I-type instructions
        op_load, op_store, op_jalr: begin
            Sel_op2 = 1'b1;  // swap rs2 with immediate value for load, store, and jalr instructions
            alu_force_add = 1'b1; // force ALU to add for PC update
        end
        op_branch, op_jal, op_auipc: begin
            Sel_op1 = 1'b1; // swap rs1 with PC for branch, jal, and auipc instructions
            Sel_op2 = 1'b1; // swap rs2 with immediate value
            alu_force_add = 1'b1; // force ALU to add for PC update
        end
        default: ; // dont change control signals for all other instructions
    endcase
end

always_comb begin
    // default everything to 0
    IR_write_enable = 1'b0; 
    PC_write_enable = 1'b0;
    pc_sel = 1'b0;
    rd_sel = 2'b00;
    we = 1'b0;  
    dmem_wren = 1'b0; 

    case (state)
        FETCH2: IR_write_enable = 1'b1; 
        
        MEM: begin
            if (opcode == op_store) begin
                dmem_wren = 1'b1;
                PC_write_enable = 1'b1;
            end
        end

        WB: begin
            we = 1'b1;
            PC_write_enable = 1'b1;
            case(opcode)
                op_load: rd_sel = 2'b01; // select data from memory for load instruction
                op_lui: rd_sel = 2'b11; // select immediate value for load
                op_jal, op_jalr: begin
                    rd_sel = 2'b10; // PC + 4
                    pc_sel = 1'b1; // jump target addrress
                end
                default: rd_sel = 2'b00; // select ALU output for all other instructions
            endcase
        end
        BRANCH: begin
                PC_write_enable = 1'b1;
                pc_sel = branch_taken; // if branch is taken, jump to target address, else continue to next instruction
        end
        default: ; 
    endcase
end
endmodule

module alu_control (
    input logic [6:0] opcode, // opcode from instruction
    input logic [2:0] funct3, // funct3 from instruction
    input logic [6:0] funct7, // funct7 from instruction
    input logic alu_force_add, // force ALU to add for PC update
    output logic [3:0] alu_operation // operation to be performed by ALU
);

localparam [6:0] op_Rtype = 7'b0110011; // add, sub, and, or, xor
localparam [6:0] op_Itype = 7'b0010011; // addi, andi, ori, xori

always_comb begin
    alu_operation = 4'b0000; // default to add 

    if (!alu_force_add && (opcode == op_Rtype || opcode == op_Itype)) begin // if not forcing add and instruction is R-type or I-type, determine ALU operation based on funct3 and funct7
        case (funct3)
            3'b000: alu_operation = (opcode == op_Rtype && funct7[5]) ? 4'b0001 : 4'b0000; // sub for R-type with funct7[5] = 1, add otherwise
            3'b001: alu_operation = 4'b0101; // sll shift left 
            3'b010: alu_operation = 4'b1000; // slt shift less than
            3'b011: alu_operation = 4'b1001; // sltu unsigned shift less than
            3'b100: alu_operation = 4'b0100; // xor  
            3'b101: alu_operation = funct7[5] ? 4'b0111 : 4'b0110; // sra shift right
            3'b110: alu_operation = 4'b0011; // or
            3'b111: alu_operation = 4'b0010; // and 
        endcase
    end
end

endmodule
