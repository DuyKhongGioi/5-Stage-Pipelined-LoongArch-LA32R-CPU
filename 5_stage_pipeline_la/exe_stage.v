// exe_stage cua pipeline nam tang chua xu ly xung dot. Viet than module theo dac ta.
`include "mycpu.vh"
module exe_stage (
    input  wire                        clk,
    input  wire                        reset,
    input  wire                        ms_allowin, // hs
    output wire                        es_allowin, // hs
    input  wire                        ds_to_es_valid, // hs
    input  wire [`DS_TO_ES_BUS_WD-1:0] ds_to_es_bus,
    output wire                        es_to_ms_valid, // hs
    output wire [`ES_TO_MS_BUS_WD-1:0] es_to_ms_bus,
    output wire [`FWD_BUS_WD-1:0]      es_fwd_bus,
    output wire                        data_sram_en,
    output wire [3:0]                  data_sram_we,
    output wire [31:0]                 data_sram_addr,
    output wire [31:0]                 data_sram_wdata
);
    // TODO: thanh ghi es_valid, ds_to_es_bus_r (R5)
    reg es_valid;
    // TODO: dong goi ds_to_es_bus theo thu tu trong mycpu.vh (R9)
    // bus 150 bit: 
    // [149:138] alu_op
    // [137] src1_is_pc
    // [136] src2_is_imm
    // [135] res_from_mem
    // [134] gr_we
    // [133] mem_we
    // [132:128] dest reg
    // [127:96] imm
    // [95:64] rj_value
    // [63:32] rkd_value
    // [31:0] pc
    reg [`DS_TO_ES_BUS_WD-1:0] ds_to_es_bus_r;
    wire es_ready_go = 1'b1;
    assign es_allowin = ~es_valid || (es_ready_go && ms_allowin);
    assign es_to_ms_valid = es_valid && es_ready_go;
    always @(posedge clk) begin
        if (reset) begin 
            es_valid <= 1'b0;
        end else if (es_allowin) begin
            es_valid <= ds_to_es_valid;
            if (ds_to_es_valid) begin
                ds_to_es_bus_r <= ds_to_es_bus;
            end
        end
    end
    // TODO: ALU (R10)
    wire [11:0] alu_op = ds_to_es_bus_r[149:138];
    wire src1_is_pc = ds_to_es_bus_r[137];
    wire src2_is_imm = ds_to_es_bus_r[136];
    wire [31:0] imm = ds_to_es_bus_r[127:96];
    wire [31:0] rj_value = ds_to_es_bus_r[95:64];
    wire [31:0] rkd_value = ds_to_es_bus_r[63:32];
    wire [31:0] es_pc = ds_to_es_bus_r[31:0];
    wire [31:0] alu_src1 = src1_is_pc ? es_pc : rj_value;
    wire [31:0] alu_src2 = src2_is_imm ? imm : rkd_value;
    wire [31:0] alu_result;
    alu u_alu(
    .alu_op(alu_op),
    .alu_src1(alu_src1),
    .alu_src2(alu_src2),
    .alu_result(alu_result)
    );
    // TODO: yeu cau RAM du lieu: data_sram_en, data_sram_we, dia chi, du lieu ghi (R11)
    wire res_from_mem = ds_to_es_bus_r[135];
    wire gr_we = ds_to_es_bus_r[134];
    wire mem_we = ds_to_es_bus_r[133];
    assign data_sram_en = es_to_ms_valid && (res_from_mem || mem_we) && ms_allowin;
    assign data_sram_we = (es_to_ms_valid && mem_we) ? 4'hf : 4'b0000;
    assign data_sram_addr = alu_result;
    assign data_sram_wdata = rkd_value;
    // TODO: es_to_ms_bus (R9)
    wire [68:64] dest = ds_to_es_bus_r[132:128];
    assign es_pc = ds_to_es_bus_r[31:0];
    assign es_to_ms_bus = {res_from_mem, gr_we, dest, alu_result, es_pc};

    // [38] es_reg_wr, [37] load_use, [36:32] dest reg, [31:0] result_fwd
    assign es_fwd_bus = {es_valid && gr_we, res_from_mem, dest, alu_result};
endmodule
