`timescale 1ns / 1ps
`include "mycpu.vh"

module tb_if_stage;

    reg clk;
    reg reset;
    reg ds_allowin;
    reg [`BR_BUS_WD-1:0] br_bus;

    wire fs_to_ds_valid;
    wire [`FS_TO_DS_BUS_WD-1:0] fs_to_ds_bus;

    wire inst_sram_en;
    wire [3:0] inst_sram_we;
    wire [31:0] inst_sram_addr;
    wire [31:0] inst_sram_wdata;
    reg  [31:0] inst_sram_rdata;

    wire [31:0] fs_inst;
    wire [31:0] fs_pc;

    assign {fs_inst, fs_pc} = fs_to_ds_bus;

    // Instantiate DUT
    if_stage dut (
        .clk             (clk),
        .reset           (reset),
        .ds_allowin      (ds_allowin),
        .br_bus          (br_bus),
        .fs_to_ds_valid  (fs_to_ds_valid),
        .fs_to_ds_bus    (fs_to_ds_bus),
        .inst_sram_en    (inst_sram_en),
        .inst_sram_we    (inst_sram_we),
        .inst_sram_addr  (inst_sram_addr),
        .inst_sram_wdata (inst_sram_wdata),
        .inst_sram_rdata (inst_sram_rdata)
    );

    // Generate clock: 100 MHz
    initial clk = 0;
    always #5 clk = ~clk;

    // Simulate synchronous instruction RAM
    always @(posedge clk) begin
        if (inst_sram_en) begin
            case (inst_sram_addr)
                32'h1c000000: inst_sram_rdata <= 32'h00000001;
                32'h1c000004: inst_sram_rdata <= 32'h00000002;
                32'h1c000008: inst_sram_rdata <= 32'h00000003;
                32'h1c00000c: inst_sram_rdata <= 32'h00000004;
                32'h1c000010: inst_sram_rdata <= 32'h00000005;

                32'h1c000020: inst_sram_rdata <= 32'h00000006;
                32'h1c000024: inst_sram_rdata <= 32'h00000007;
                32'h1c000028: inst_sram_rdata <= 32'h00000008;

                default: inst_sram_rdata <= 32'h00000000;
            endcase
        end
    end

    // Test stimulus
    initial begin

        // Test 1: Reset
        reset = 1;
        ds_allowin = 1;
        br_bus = 33'd0;
        inst_sram_rdata = 32'd0;

        #20;
        reset = 0;

        // Test 2: Sequential instruction fetch
        #30;

        // Test 3: Stall IF stage
        ds_allowin = 0;

        #30;

        // Resume instruction fetch
        ds_allowin = 1;

        #20;

        // Test 4: Branch to 0x1c000020
        br_bus = {1'b1, 32'h1c000020};

        #10;

        // Disable branch
        br_bus = {1'b0, 32'd0};

        #30;

        $finish;
    end

    // Monitor output signals
    initial begin
        $monitor(
            "Time=%0t Reset=%b Allowin=%b Valid=%b PC=%h Inst=%h SRAM_EN=%b SRAM_ADDR=%h",
            $time,
            reset,
            ds_allowin,
            fs_to_ds_valid,
            fs_pc,
            fs_inst,
            inst_sram_en,
            inst_sram_addr
        );
    end

endmodule