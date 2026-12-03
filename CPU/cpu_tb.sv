`timescale 1ns/1ps
`include "cpu.sv"
`include "memory/memory.sv"


module cpu_tb;
    logic clk;
    logic reset;
    logic [31:0] imem_address;
    logic [31:0] imem_data_out;
    logic [2:0] funct3;
    logic dmem_wren;
    logic [31:0] dmem_address;
    logic [31:0] dmem_data_in;
    logic [31:0] dmem_data_out;

    cpu dut (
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

    memory mem (
        .clk(clk),
        .funct3(funct3),
        .dmem_wren(dmem_wren),
        .dmem_address(dmem_address),
        .dmem_data_in(dmem_data_in),
        .imem_address(imem_address),
        .imem_data_out(imem_data_out),
        .dmem_data_out(dmem_data_out)
    );

    always begin 
        clk = 0;
        #5;
        clk = 1;
        #5;
    end

    // load instructions into instruction memory
    task load_instruction(input [31:0] addr, input [31:0] data);
        begin
            mem.imem0.memory[addr[11:2]] = data[7:0];
            mem.imem1.memory[addr[11:2]] = data[15:8];
            mem.imem2.memory[addr[11:2]] = data[23:16];
            mem.imem3.memory[addr[11:2]] = data[31:24];
        end
    endtask

    // compare value with expected value and display result
    task check(input string test, input [31:0] value, input [31:0] expected);
        begin
            if (value === expected) begin
                $display("%s PASSED: got %h", test, value);
            end else begin
                $display("%s FAILED: got %h, expected %h", test, value, expected);
            end
        end
    endtask

    initial begin
        $dumpfile("cpu_tb.vcd");
        $dumpvars(0, cpu_tb);
        // initialize inputs
        reset = 1;
        #1;

        // load test program into instruction memory at address 0x1000
        load_instruction(32'h1000, 32'h00A00093); // addi x1, x0, 10 
        load_instruction(32'h1004, 32'h00500113); // addi x2, x0, 5
        load_instruction(32'h1008, 32'h002081B3); // add  x3, x1, x2
        load_instruction(32'h100C, 32'h40208233); // sub  x4, x1, x2
        load_instruction(32'h1010, 32'h10302023); // sw   x3, 256(x0)
        load_instruction(32'h1014, 32'h10002283); // lw   x5, 256(x0)
        load_instruction(32'h1018, 32'h00108463); // beq  x1, x1, +8   (skips next instruction)
        load_instruction(32'h101C, 32'h06300313); // addi x6, x0, 99   (should be skipped)
        load_instruction(32'h1020, 32'h008003EF); // jal  x7, +8       (skips next instruction)
        load_instruction(32'h1024, 32'h06300413); // addi x8, x0, 99   (should be skipped)
        load_instruction(32'h1028, 32'h123454B7); // lui  x9, 0x12345
        load_instruction(32'h102C, 32'h0000006F); // jal  x0, 0        (loop forever)

        #40;
        reset = 0; // release reset

        #1000; // wait for a few cycles to allow CPU to start executing

        check("Test 1: ADDI x1, x0, 10", dut.register_inst.registers[1], 32'd10); // check that x1 is 10 after executing the first instruction
        check("Test 2: ADDI x2, x0, 5", dut.register_inst.registers[2], 32'd5); // check that x2 is 5 after executing the second instruction
        check("Test 3: ADD x3, x1, x2", dut.register_inst.registers[3], 32'd15); // check that x3 is 15 after executing the third instruction
        check("Test 4: SUB x4, x1, x2", dut.register_inst.registers[4], 32'd5); // check that x4 is 5 after executing the fourth instruction
        check("Test 5: SW x3, 256(x0) (byte 0 in data memory)", mem.dmem0.memory[64], 32'h0F); // check that the first byte of data memory at address 256 is 15 (0x0F) after executing the store instruction
        check("Test 6: LW x5, 256(x0)", dut.register_inst.registers[5], 32'd15); // check that x5 is 15 after executing the load instruction
        check("Test 7: BEQ x1, x1, +8 (skips next instruction)", dut.register_inst.registers[6], 32'd0);   // check that x6 is still 0 after executing the branch instruction (the next instruction should be skipped)
        check("Test 8: JAL x7, +8 (link = address of next instruction)", dut.register_inst.registers[7], 32'h1024); // check that x7 is 0x1024 (the address of the instruction after the JAL) after executing the jump instruction
        check("Test 9: JAL skipped x8 update", dut.register_inst.registers[8], 32'd0); // check that x8 is still 0 after executing the jump instruction (the next instruction should be skipped)
        check("Test 10: LUI x9, 0x12345", dut.register_inst.registers[9], 32'h12345000); // check that x9 is 0x12345000 after executing the LUI instruction
        $display("All tests completed.");
        $finish;
    end
endmodule