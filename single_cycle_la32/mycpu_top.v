// CPU LA32R mot chu ky, 20 lenh.
//
//   add.w sub.w slt sltu nor and or xor slli.w srli.w srai.w addi.w lu12i.w ld.w st.w beq bne b bl jirl
module mycpu_top (
    input  wire        clk,
    input  wire        resetn,
    // RAM lenh (doc bat dong bo)
    output wire [31:0] inst_sram_addr,
    input  wire [31:0] inst_sram_rdata,
    // RAM du lieu (doc bat dong bo, ghi o suon len)
    output wire        data_sram_en,
    output wire [3:0]  data_sram_we,
    output wire [31:0] data_sram_addr,
    output wire [31:0] data_sram_wdata,
    input  wire [31:0] data_sram_rdata,
    // giao dien go loi: lenh ghi lai o chu ky nay
    output wire [31:0] debug_wb_pc,
    output wire [3:0]  debug_wb_rf_we,
    output wire [4:0]  debug_wb_rf_wnum,
    output wire [31:0] debug_wb_rf_wdata
);
    reg reset;
    always @(posedge clk) reset <= ~resetn;

    // ---------------- PC ----------------
    reg  [31:0] pc;
    wire [31:0] seq_pc = pc + 32'd4;
    wire        br_taken;
    wire [31:0] br_target;
    wire [31:0] nextpc = br_taken ? br_target : seq_pc;
    always @(posedge clk) begin
        if (reset) pc <= 32'h1c000000;
        else       pc <= nextpc;
    end
    assign inst_sram_addr = pc;
    wire [31:0] inst = inst_sram_rdata;

    // ---------------- giai ma ----------------
    wire [5:0]  op_31_26 = inst[31:26];
    wire [3:0]  op_25_22 = inst[25:22];
    wire [1:0]  op_21_20 = inst[21:20];
    wire [4:0]  op_19_15 = inst[19:15];
    wire [4:0]  rd = inst[4:0];
    wire [4:0]  rj = inst[9:5];
    wire [4:0]  rk = inst[14:10];
    wire [11:0] i12 = inst[21:10];
    wire [19:0] i20 = inst[24:5];
    wire [15:0] i16 = inst[25:10];
    wire [25:0] i26 = {inst[9:0], inst[25:10]};

    wire [63:0] op_31_26_d;
    wire [15:0] op_25_22_d;
    wire [3:0]  op_21_20_d;
    wire [31:0] op_19_15_d;
    decoder_6_64 u_d1 (.in(op_31_26), .out(op_31_26_d));
    decoder_4_16 u_d2 (.in(op_25_22), .out(op_25_22_d));
    decoder_2_4  u_d3 (.in(op_21_20), .out(op_21_20_d));
    decoder_5_32 u_d4 (.in(op_19_15), .out(op_19_15_d));

    wire nhom_3r  = op_31_26_d[6'h00] & op_25_22_d[4'h0] & op_21_20_d[2'h1];   // 0x001xxxxx
    wire nhom_sh  = op_31_26_d[6'h00] & op_25_22_d[4'h1] & op_21_20_d[2'h0];   // 0x0040..0x004f
    wire inst_add_w   = nhom_3r & op_19_15_d[5'h00];
    wire inst_sub_w   = nhom_3r & op_19_15_d[5'h02];
    wire inst_slt     = nhom_3r & op_19_15_d[5'h04];
    wire inst_sltu    = nhom_3r & op_19_15_d[5'h05];
    wire inst_nor     = nhom_3r & op_19_15_d[5'h08];
    wire inst_and     = nhom_3r & op_19_15_d[5'h09];
    wire inst_or      = nhom_3r & op_19_15_d[5'h0a];
    wire inst_xor     = nhom_3r & op_19_15_d[5'h0b];
    wire inst_slli_w  = nhom_sh & op_19_15_d[5'h01];
    wire inst_srli_w  = nhom_sh & op_19_15_d[5'h09];
    wire inst_srai_w  = nhom_sh & op_19_15_d[5'h11];
    wire inst_addi_w  = op_31_26_d[6'h00] & op_25_22_d[4'ha];
    wire inst_ld_w    = op_31_26_d[6'h0a] & op_25_22_d[4'h2];
    wire inst_st_w    = op_31_26_d[6'h0a] & op_25_22_d[4'h6];
    wire inst_jirl    = op_31_26_d[6'h13];
    wire inst_b       = op_31_26_d[6'h14];
    wire inst_bl      = op_31_26_d[6'h15];
    wire inst_beq     = op_31_26_d[6'h16];
    wire inst_bne     = op_31_26_d[6'h17];
    wire inst_lu12i_w = op_31_26_d[6'h05] & ~inst[25];

    // ---------------- tin hieu dieu khien ----------------
    wire [11:0] alu_op;
    assign alu_op[0]  = inst_add_w | inst_addi_w | inst_ld_w | inst_st_w | inst_jirl | inst_bl;
    assign alu_op[1]  = inst_sub_w;
    assign alu_op[2]  = inst_slt;
    assign alu_op[3]  = inst_sltu;
    assign alu_op[4]  = inst_and;
    assign alu_op[5]  = inst_nor;
    assign alu_op[6]  = inst_or;
    assign alu_op[7]  = inst_xor;
    assign alu_op[8]  = inst_slli_w;
    assign alu_op[9]  = inst_srli_w;
    assign alu_op[10] = inst_srai_w;
    assign alu_op[11] = inst_lu12i_w;

    wire need_ui5   = inst_slli_w | inst_srli_w | inst_srai_w;
    wire need_si12  = inst_addi_w | inst_ld_w | inst_st_w;
    wire need_si20  = inst_lu12i_w;
    wire src1_is_pc = inst_jirl | inst_bl;
    wire src2_is_4  = inst_jirl | inst_bl;
    wire src2_is_imm = need_ui5 | need_si12 | need_si20 | src2_is_4;
    wire src_reg_is_rd = inst_beq | inst_bne | inst_st_w;
    wire res_from_mem  = inst_ld_w;
    wire dst_is_r1     = inst_bl;
    wire gr_we         = ~inst_st_w & ~inst_beq & ~inst_bne & ~inst_b;
    wire mem_we        = inst_st_w;

    wire [31:0] imm = src2_is_4 ? 32'd4 :
                      need_si20 ? {i20, 12'd0} :
                      need_ui5  ? {27'd0, rk} :
                                  {{20{i12[11]}},i12}; // sext

    // ---------------- tep thanh ghi ----------------
    wire [4:0]  rf_raddr1 = rj;
    wire [4:0]  rf_raddr2 = src_reg_is_rd ? rd : rk;
    wire [31:0] rf_rdata1, rf_rdata2;
    wire        rf_we;
    wire [4:0]  rf_waddr;
    wire [31:0] rf_wdata;
    regfile u_rf (.clk(clk), .raddr1(rf_raddr1), .rdata1(rf_rdata1), .raddr2(rf_raddr2), .rdata2(rf_rdata2),
                  .we(rf_we), .waddr(rf_waddr), .wdata(rf_wdata));
    wire [31:0] rj_value  = rf_rdata1;
    wire [31:0] rkd_value = rf_rdata2;

    // ---------------- nhay ----------------
    wire rj_eq_rd = (rj_value == rkd_value);
    assign br_taken = (inst_beq & rj_eq_rd) | (inst_bne & ~rj_eq_rd) | inst_jirl | inst_bl | inst_b;
    wire [31:0] br_offs   = (inst_b | inst_bl) ? {{4{i26[25]}}, i26, 2'b00} : {{14{i16[15]}}, i16, 2'b00};
    assign br_target = inst_jirl ? (rj_value + br_offs) : (pc + br_offs);

    // ---------------- ALU va bo nho ----------------
    wire [31:0] alu_src1 = src1_is_pc  ? pc  : rj_value;
    wire [31:0] alu_src2 = src2_is_imm ? imm : rkd_value;
    wire [31:0] alu_result;
    alu u_alu (.alu_op(alu_op), .alu_src1(alu_src1), .alu_src2(alu_src2), .alu_result(alu_result));

    assign data_sram_en    = res_from_mem | mem_we;
    assign data_sram_we    = {4{mem_we & ~reset}};
    assign data_sram_addr  = alu_result;
    assign data_sram_wdata = rkd_value;

    // ---------------- ghi lai ----------------
    wire [31:0] final_result = res_from_mem ? data_sram_rdata : alu_result;
    assign rf_we    = gr_we & ~reset;
    assign rf_waddr = dst_is_r1 ? 5'd1 : rd;
    assign rf_wdata = final_result;

    assign debug_wb_pc       = pc;
    assign debug_wb_rf_we    = {4{rf_we}};
    assign debug_wb_rf_wnum  = rf_waddr;
    assign debug_wb_rf_wdata = final_result;
endmodule