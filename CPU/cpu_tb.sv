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
    int errors = 0;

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

    memory #(
        .IMEM_INIT_FILE_PREFIX("memory/rv32i_test")
    ) mem (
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

    task check(input string name, input [31:0] value, input [31:0] expected);
        if (value === expected)
            $display("PASS %s = %h", name, value);
        else begin
            $display("FAIL %s: got %h, expected %h", name, value, expected);
            errors++;
        end
    endtask

    // trace: one line per instruction, printed when it reaches DECODE
    always @(posedge clk)
        if (!reset && dut.control_inst.state == 3'd2)
            $display("  pc=%h instr=%h", dut.PC_out, dut.instruction);

    // watchdog in case the CPU gets stuck
    initial begin
        #200000;
        $display("TIMEOUT: PC stuck at %h", dut.PC_out);
        $finish;
    end

    initial begin
        reset = 1'b1;
        #42 reset = 1'b0;

        // the program ends at 0x108C (the first empty word)
        wait (dut.PC_out == 32'h0000108C);
        @(posedge clk); #1;

        check("x1  lui/addi",   dut.register_inst.registers[1],  32'hFEDCBA98);
        check("x2  srli",       dut.register_inst.registers[2],  32'h0FEDCBA9);
        check("x3  srai",       dut.register_inst.registers[3],  32'hFFEDCBA9);
        check("x4  xori -1",    dut.register_inst.registers[4],  32'h00123456);
        check("x5  addi",       dut.register_inst.registers[5],  32'h00000002);
        check("x6  add",        dut.register_inst.registers[6],  32'h00123458);
        check("x7  sub",        dut.register_inst.registers[7],  32'h00000002);
        check("x8  sll",        dut.register_inst.registers[8],  32'h0048D158);
        check("x9  ori",        dut.register_inst.registers[9],  32'h0048D15F);
        check("x10 auipc",      dut.register_inst.registers[10], 32'h12346028);
        check("x11 slt",        dut.register_inst.registers[11], 32'h00000001);
        check("x12 sltu",       dut.register_inst.registers[12], 32'h00000000);
        check("x13 jal link",   dut.register_inst.registers[13], 32'h00001038);
        check("x14 jalr link",  dut.register_inst.registers[14], 32'h00001060);
        check("x15 loop count", dut.register_inst.registers[15], 32'h00000000);
        check("x16 jal link",   dut.register_inst.registers[16], 32'h00001048);
        check("x17 addi",       dut.register_inst.registers[17], 32'h000000C0);
        check("x18 lw",         dut.register_inst.registers[18], 32'hC0C0C0C0);
        // x19 is the microsecond timer, so it varies and isn't checked
        check("x20 lh",         dut.register_inst.registers[20], 32'hFFFFC0C0);
        check("x21 lhu",        dut.register_inst.registers[21], 32'h0000C0C0);
        check("x22 lb",         dut.register_inst.registers[22], 32'hFFFFFFC0);
        check("x23 lbu",        dut.register_inst.registers[23], 32'h000000C0);

        if (errors == 0) $display("ALL CHECKS PASSED");
        else             $display("%0d CHECKS FAILED", errors);
        $finish;
    end
endmodule