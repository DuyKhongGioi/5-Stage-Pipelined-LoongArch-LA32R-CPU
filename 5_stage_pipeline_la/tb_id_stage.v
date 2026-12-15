`timescale 1ns/1ps
`include "mycpu.vh"

module tb_id_stage;
    reg clk, reset, es_allowin, fs_to_ds_valid;
    reg [`FS_TO_DS_BUS_WD-1:0] fs_to_ds_bus;
    reg [`WS_TO_RF_BUS_WD-1:0] ws_to_rf_bus;
    wire ds_allowin, ds_to_es_valid;
    wire [`DS_TO_ES_BUS_WD-1:0] ds_to_es_bus;
    wire [`BR_BUS_WD-1:0] br_bus;
    wire br_taken;
    wire [31:0] br_target;
    assign {br_taken, br_target} = br_bus;

    id_stage dut (
        .clk(clk), .reset(reset), .es_allowin(es_allowin),
        .ds_allowin(ds_allowin), .fs_to_ds_valid(fs_to_ds_valid),
        .fs_to_ds_bus(fs_to_ds_bus), .ds_to_es_valid(ds_to_es_valid),
        .ds_to_es_bus(ds_to_es_bus), .br_bus(br_bus),
        .ws_to_rf_bus(ws_to_rf_bus)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    localparam [31:0] PC = 32'h1c000100;
    localparam [31:0] A = 32'h00000100;
    localparam [31:0] B = 32'h00000200;
    localparam [31:0] S = 32'h12345678;
    localparam [31:0] DC = 32'hxxxxxxxx;
    // ctrl = {src1_is_pc, src2_is_imm, res_from_mem, gr_we, mem_we}
    localparam [4:0] REG_OP = 5'b00010, IMM_OP = 5'b01010,
                     LOAD_OP = 5'b01110, STORE_OP = 5'b01001,
                     LINK_OP = 5'b11010, BR_OP = 5'b00000;
    integer checks = 0, errors = 0;
    reg [149:0] old_expected, new_expected;

    // Instruction encoders, independent of the DUT decoders.
    function [31:0] enc3r;
        input [4:0] fn, rd, rj, rk;
        begin enc3r = {6'h00,4'h0,2'h1,fn,rk,rj,rd}; end
    endfunction
    function [31:0] encshift;
        input [4:0] fn, rd, rj, ui5;
        begin encshift = {6'h00,4'h1,2'h0,fn,ui5,rj,rd}; end
    endfunction
    function [31:0] enc12;
        input [9:0] op;
        input [11:0] si12;
        input [4:0] rd, rj;
        begin enc12 = {op,si12,rj,rd}; end
    endfunction
    function [31:0] enc16;
        input [5:0] op;
        input [15:0] offs;
        input [4:0] rd, rj;
        begin enc16 = {op,offs,rj,rd}; end
    endfunction
    function [31:0] enc26;
        input [5:0] op;
        input [25:0] offs;
        begin enc26 = {op,offs[15:0],offs[25:16]}; end
    endfunction
    function [149:0] expected_bus;
        input [11:0] alu;
        input [4:0] ctrl, dest;
        input [31:0] imm, va, vb;
        begin expected_bus = {alu,ctrl,dest,imm,va,vb,PC}; end
    endfunction

    task check_bit;
        input [8*64-1:0] label;
        input actual, expected;
        begin
            checks = checks + 1;
            if (actual !== expected) begin
                errors = errors + 1;
                $display("FAIL %0s: got=%b expected=%b @%0t",label,actual,expected,$time);
            end
        end
    endtask

    // X in the EXPECTED bus means don't-care only. X from DUT on
    // any checked bit is a failure (unlike casex).
    task check_bus;
        input [8*64-1:0] label;
        input [149:0] expected;
        integer i;
        reg mismatch;
        begin
            checks = checks + 1;
            mismatch = 0;
            for (i=0; i<150; i=i+1)
                if ((expected[i] !== 1'bx) &&
                    (ds_to_es_bus[i] !== expected[i])) mismatch = 1;
            if (mismatch) begin
                errors = errors + 1;
                $display("FAIL %0s: ID->EXE bus @%0t", label,$time);
                $display("  actual   = %h",ds_to_es_bus);
                $display("  expected = %h",expected);
                $display("  actual PC=%h expected PC=%h",ds_to_es_bus[31:0],expected[31:0]);
                $display("  actual ALU=%h expected ALU=%h",ds_to_es_bus[149:138],expected[149:138]);
            end
        end
    endtask

    task check_branch;
        input [8*64-1:0] label;
        input taken;
        input [31:0] target;
        begin
            check_bit(label,br_taken,taken);
            if (taken) begin
                checks = checks + 1;
                if (br_target !== target) begin
                    errors = errors + 1;
                    $display("FAIL %0s: branch target got=%h expected=%h @%0t",label,br_target,target,$time);
                end
            end
        end
    endtask

    task write_rf;
        input [4:0] addr;
        input [31:0] data;
        begin
            @(negedge clk); ws_to_rf_bus = {1'b1,addr,data};
            @(posedge clk); #1;
        end
    endtask

    task run_case;
        input [8*64-1:0] label;
        input [31:0] insn;
        input [149:0] expected;
        input taken;
        input [31:0] target;
        integer before_errors;
        begin
            before_errors = errors;
            @(negedge clk);
            es_allowin = 1;
            fs_to_ds_valid = 1;
            fs_to_ds_bus = {insn,PC};
            @(posedge clk); #1;
            check_bit(label,ds_to_es_valid,1'b1);
            check_bit(label,ds_allowin,1'b1);
            check_bus(label,expected);
            check_branch(label,taken,target);
            if (errors == before_errors) $display("PASS %0s",label);
        end
    endtask

    initial begin
        reset=1; es_allowin=1; fs_to_ds_valid=0;
        fs_to_ds_bus=0; ws_to_rf_bus=0;
        repeat (2) @(posedge clk);
        #1;
        check_bit("reset: valid",ds_to_es_valid,0);
        check_bit("reset: allowin",ds_allowin,1);
        check_bit("reset: no branch",br_taken,0);
        @(negedge clk); reset=0;

        // Initialize the registers through the WB port, not hierarchy.
        write_rf(5'd2,A); write_rf(5'd3,A);
        write_rf(5'd4,B); write_rf(5'd5,S);
        @(negedge clk); ws_to_rf_bus=0;

        // 8 register-register instructions: r5 <- op(r2,r4)
        run_case("add.w", enc3r(0,5,2,4), expected_bus(12'h001,REG_OP,5,DC,A,B),0,DC);
        run_case("sub.w", enc3r(2,5,2,4), expected_bus(12'h002,REG_OP,5,DC,A,B),0,DC);
        run_case("slt",   enc3r(4,5,2,4), expected_bus(12'h004,REG_OP,5,DC,A,B),0,DC);
        run_case("sltu",  enc3r(5,5,2,4), expected_bus(12'h008,REG_OP,5,DC,A,B),0,DC);
        run_case("and",   enc3r(9,5,2,4), expected_bus(12'h010,REG_OP,5,DC,A,B),0,DC);
        run_case("nor",   enc3r(8,5,2,4), expected_bus(12'h020,REG_OP,5,DC,A,B),0,DC);
        run_case("or",    enc3r(10,5,2,4),expected_bus(12'h040,REG_OP,5,DC,A,B),0,DC);
        run_case("xor",   enc3r(11,5,2,4),expected_bus(12'h080,REG_OP,5,DC,A,B),0,DC);

        // Shift immediate, sign-extended i12, and upper immediate.
        run_case("slli.w",encshift(1,5,2,31), expected_bus(12'h100,IMM_OP,5,32'd31,A,DC),0,DC);
        run_case("srli.w",encshift(9,5,2,7),  expected_bus(12'h200,IMM_OP,5,32'd7,A,DC),0,DC);
        run_case("srai.w",encshift(17,5,2,3), expected_bus(12'h400,IMM_OP,5,32'd3,A,DC),0,DC);
        run_case("addi.w",enc12(10'h00a,12'hff9,5,2),expected_bus(12'h001,IMM_OP,5,32'hfffffff9,A,DC),0,DC);
        run_case("lu12i.w",{6'h05,1'b0,20'habcde,5'd5},expected_bus(12'h800,IMM_OP,5,32'habcde000,DC,DC),0,DC);

        // Memory controls and store-data register rd.
        run_case("ld.w",enc12(10'h0a2,12'hffc,5,2),expected_bus(12'h001,LOAD_OP,5,32'hfffffffc,A,DC),0,DC);
        run_case("st.w",enc12(10'h0a6,12'h00c,5,2),expected_bus(12'h001,STORE_OP,5'bxxxxx,32'd12,A,S),0,DC);

        // Branch offsets are signed WORD offsets (shift left by 2).
        run_case("beq taken",enc16(6'h16,16'd3,3,2),expected_bus(12'h000,BR_OP,5'bxxxxx,DC,A,A),1,PC+32'd12);
        run_case("beq not taken",enc16(6'h16,16'd3,4,2),expected_bus(12'h000,BR_OP,5'bxxxxx,DC,A,B),0,DC);
        run_case("bne taken",enc16(6'h17,16'hfffe,4,2),expected_bus(12'h000,BR_OP,5'bxxxxx,DC,A,B),1,PC-32'd8);
        run_case("bne not taken",enc16(6'h17,16'd3,3,2),expected_bus(12'h000,BR_OP,5'bxxxxx,DC,A,A),0,DC);
        run_case("jirl",enc16(6'h13,16'hfffe,5,2),expected_bus(12'h001,LINK_OP,5,32'd4,A,DC),1,A-32'd8);
        run_case("b",enc26(6'h14,26'h3fefffd),expected_bus(12'h000,BR_OP,5'bxxxxx,DC,DC,DC),1,PC-32'h4000c);
        run_case("bl",enc26(6'h15,26'h0010003),expected_bus(12'h001,LINK_OP,1,32'd4,DC,DC),1,PC+32'h4000c);

        // Pipeline register: after ADD is accepted, IF offers SUB while
        // EXE stalls. ID must keep the ADD and its PC until released.
        old_expected = expected_bus(12'h001,REG_OP,5,DC,A,B);
        new_expected = expected_bus(12'h002,REG_OP,5,DC,A,B);
        new_expected[31:0] = PC + 32'd4;
        run_case("stall setup ADD",enc3r(0,5,2,4),old_expected,0,DC);
        @(negedge clk);
        es_allowin=0;
        fs_to_ds_bus={enc3r(2,5,2,4),(PC+32'd4)};
        #1;
        check_bit("stall allowin",ds_allowin,0);
        check_bit("stall valid",ds_to_es_valid,1);
        check_bus("stall before clock: hold ADD",old_expected);
        repeat (2) begin
            @(posedge clk); #1;
            check_bit("stall valid",ds_to_es_valid,1);
            check_bus("stall: hold ADD",old_expected);
        end
        @(negedge clk); es_allowin=1;
        @(posedge clk); #1;
        check_bus("resume: latch SUB",new_expected);

        // Bubble: invalid IF input must clear valid on next clock.
        @(negedge clk); fs_to_ds_valid=0;
        fs_to_ds_bus={enc26(6'h14,26'd1),PC};
        @(posedge clk); #1;
        check_bit("bubble valid",ds_to_es_valid,0);
        check_bit("bubble no branch",br_taken,0);
        @(negedge clk); es_allowin=0;
        #1; check_bit("empty ID accepts even if EXE stalls",ds_allowin,1);
        fs_to_ds_valid=1; fs_to_ds_bus={enc3r(0,5,2,4),PC};
        @(posedge clk); #1;
        check_bit("empty ID captured valid",ds_to_es_valid,1);
        check_bit("full ID blocks IF",ds_allowin,0);
        check_bus("empty ID captures ADD",old_expected);

        $display("--------------------------------------");
        $display("Checks=%0d Errors=%0d",checks,errors);
        if (errors==0) $display("ALL TESTS PASSED");
        else           $display("TEST FAILED");
        $finish;
    end
endmodule
