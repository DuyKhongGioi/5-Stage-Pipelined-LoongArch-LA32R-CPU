// id_stage cua pipeline nam tang chua xu ly xung dot. Viet than module theo dac ta.
`include "mycpu.vh"
module id_stage (
    input  wire                        clk,
    input  wire                        reset,
    input  wire                        es_allowin, // EXE allowin
    output wire                        ds_allowin, // ID allowin
    input  wire                        fs_to_ds_valid, // IF to ID valid
    input  wire [`FS_TO_DS_BUS_WD-1:0] fs_to_ds_bus, // IF to ID bus
    output wire                        ds_to_es_valid, // ID to EX valid
    output wire [`DS_TO_ES_BUS_WD-1:0] ds_to_es_bus, // ID to EXE bus
    output wire [`BR_BUS_WD-1:0]       br_bus, // branch bus
    input  wire [`WS_TO_RF_BUS_WD-1:0] ws_to_rf_bus, // regfile bus from WB
    input  wire [`FWD_BUS_WD-1:0]      es_fwd_bus,
    input  wire [`FWD_BUS_WD-1:0]      ms_fwd_bus,
    input  wire [`FWD_BUS_WD-1:0]      ws_fwd_bus 
);
    // TODO: thanh ghi ds_valid va fs_to_ds_bus_r theo khuon valid/allowin/ready_go (R5)
    // PIPELINE REGISTER
    // Handshake signals
    reg ds_valid;
    reg [`FS_TO_DS_BUS_WD-1:0] fs_to_ds_bus_r;
    wire ds_ready_go;
    assign ds_allowin = ~ds_valid || (ds_ready_go && es_allowin);
    assign ds_to_es_valid = ds_ready_go && ds_valid;
    always @(posedge clk) begin 
        if (reset) begin
            ds_valid <= 1'b0;
        end else if (ds_allowin) begin
            ds_valid <= fs_to_ds_valid;
            if (fs_to_ds_valid) begin 
                fs_to_ds_bus_r <= fs_to_ds_bus;
            end
        end
    end
    // TODO: giai ma 20 lenh nhu CPU mot chu ky (R6)
    // fields partition
    wire [31:0] inst, ds_pc;
    assign {inst, ds_pc} = fs_to_ds_bus_r;
    wire [5:0] op_31_26 = inst[31:26];
    wire [3:0] op_25_22 = inst[25:22];
    wire [1:0] op_21_20 = inst[21:20];
    wire [4:0] op_19_15 = inst[19:15];
    wire [4:0] rd = inst[4:0];
    wire [4:0] rj = inst[9:5];
    wire [4:0] rk = inst[14:10];
    wire [11:0] i12 = inst[21:10];
    wire [19:0] i20 = inst[24:5];
    wire [15:0] i16 = inst[25:10];
    wire [25:0] i26 = {inst[9:0], inst[25:10]};

    wire [63:0] op_31_26_d;
    wire [15:0] op_25_22_d;
    wire [3:0] op_21_20_d;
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

    wire need_ui5 = inst_slli_w | inst_srli_w | inst_srai_w;
    wire need_si12 = inst_addi_w | inst_ld_w | inst_st_w;
    wire need_si20 = inst_lu12i_w;
    wire src1_is_pc = inst_jirl | inst_bl;
    wire src2_is_4 = inst_jirl | inst_bl;
    wire src2_is_imm = need_ui5 | need_si12 | need_si20 | src2_is_4;
    wire src_reg_is_rd = inst_beq | inst_bne | inst_st_w;
    wire res_from_mem  = inst_ld_w;
    wire dst_is_r1     = inst_bl;
    wire gr_we         = ~inst_st_w & ~inst_beq & ~inst_bne & ~inst_b;
    wire mem_we        = inst_st_w;

    wire [31:0] imm = src2_is_4 ? 32'd4 :
                      need_si20 ? {i20, 12'd0} :
                      need_ui5  ? {27'd0, rk} :
                                  {{20{i12[11]}},i12};                          

    // TODO: tep thanh ghi, ghi tu ws_to_rf_bus (R7)
    // rf_we[37], rf_waddr[36:32], rf_wdata[31:0]
    wire rf_we;
    wire [4:0] rf_waddr;
    wire [31:0] rf_wdata;
    assign {rf_we, rf_waddr, rf_wdata} = ws_to_rf_bus;
    wire [4:0] rf_raddr1 = rj;
    wire [4:0] rf_raddr2 = src_reg_is_rd ? rd : rk;
    wire [31:0] rf_rdata1, rf_rdata2;
    wire [31:0] rj_value, rkd_value;
    regfile u_rf(
    .clk(clk),
    .raddr1(rf_raddr1),
    .rdata1(rf_rdata1),
    .raddr2(rf_raddr2),
    .rdata2(rf_rdata2),
    .we(rf_we),
    .waddr(rf_waddr),
    .wdata(rf_wdata)
    );
    // TODO: dieu kien va dich nhay, br_bus (R8)
    wire rj_eq_rkd = (rj_value == rkd_value);
    wire br_taken = ((rj_eq_rkd && inst_beq) || (~rj_eq_rkd && inst_bne)
                    || inst_jirl || inst_bl || inst_b) && ds_valid && ds_ready_go; // add ds_ready_go to stall branch inst
    wire [31:0] br_offs = (inst_jirl || inst_beq || inst_bne) ? 
                          {{14{i16[15]}}, i16, 2'b00} : {{4{i26[25]}}, i26, 2'b00};
    wire [31:0] br_target = inst_jirl ? (rj_value + br_offs) : (ds_pc + br_offs);
    assign br_bus = {br_taken, br_target};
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
    assign ds_to_es_bus[149:138] = alu_op;
    assign ds_to_es_bus[137] = src1_is_pc;
    assign ds_to_es_bus[136] = src2_is_imm;
    assign ds_to_es_bus[135] = res_from_mem;
    assign ds_to_es_bus[134] = gr_we;
    assign ds_to_es_bus[133] = mem_we;
    assign ds_to_es_bus[132:128] = dst_is_r1 ? 5'd1 : rd;
    assign ds_to_es_bus[127:96] = imm;
    assign ds_to_es_bus[95:64] = rj_value;
    assign ds_to_es_bus[63:32] = rkd_value;
    assign ds_to_es_bus[31:0] = ds_pc;

    // TODO: forwarding and cancel instructions logic 
    wire use_rj = ~(inst_lu12i_w || inst_b || inst_bl);
    wire use_rkd = inst_add_w || inst_sub_w || inst_slt || inst_sltu ||
                   inst_nor || inst_and || inst_or || inst_xor ||
                   inst_st_w || inst_beq || inst_bne;
    
    wire es_wr, ms_wr, ws_wr;
    wire es_load, ms_load, ws_load;
    wire [4:0] es_dest, ms_dest, ws_dest;
    wire [31:0] es_val, ms_val, ws_val;
    assign {es_wr, es_load, es_dest, es_val} = es_fwd_bus;
    assign {ms_wr, ms_load, ms_dest, ms_val} = ms_fwd_bus;
    assign {ws_wr, ws_load, ws_dest, ws_val} = ws_fwd_bus;
    wire rj_es_dpd, rj_ms_dpd, rj_ws_dpd;
    wire rkd_es_dpd, rkd_ms_dpd, rkd_ws_dpd;
    dpd_detector es_rj_dpd  (.reg_wr(es_wr), .dpd_dest(es_dest), .ds_dest(rf_raddr1), .is_dpd(rj_es_dpd));
    dpd_detector ms_rj_dpd  (.reg_wr(ms_wr), .dpd_dest(ms_dest), .ds_dest(rf_raddr1), .is_dpd(rj_ms_dpd));
    dpd_detector ws_rj_dpd  (.reg_wr(ws_wr), .dpd_dest(ws_dest), .ds_dest(rf_raddr1), .is_dpd(rj_ws_dpd));
    dpd_detector es_rkd_dpd (.reg_wr(es_wr), .dpd_dest(es_dest), .ds_dest(rf_raddr2), .is_dpd(rkd_es_dpd));
    dpd_detector ms_rkd_dpd (.reg_wr(ms_wr), .dpd_dest(ms_dest), .ds_dest(rf_raddr2), .is_dpd(rkd_ms_dpd));
    dpd_detector ws_rkd_dpd (.reg_wr(ws_wr), .dpd_dest(ws_dest), .ds_dest(rf_raddr2), .is_dpd(rkd_ws_dpd));

    assign rj_value = rj_es_dpd ? es_val :
                      rj_ms_dpd ? ms_val :
                      rj_ws_dpd ? ws_val :
                      rf_rdata1;
    assign rkd_value = rkd_es_dpd ? es_val :
                       rkd_ms_dpd ? ms_val :
                       rkd_ws_dpd ? ws_val :
                       rf_rdata2;
    wire load_use = es_load && ((use_rj && rj_es_dpd) || 
                                (use_rkd && rkd_es_dpd));
    assign ds_ready_go = ~load_use;

endmodule
