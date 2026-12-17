// Do rong cac bus giua cac tang pipeline
`define BR_BUS_WD       33      // {br_taken, br_target}
`define FS_TO_DS_BUS_WD 64      // {fs_inst, fs_pc}
`define DS_TO_ES_BUS_WD 150     // {alu_op, src1_is_pc, src2_is_imm, res_from_mem, gr_we, mem_we, dest, imm, rj_value, rkd_value, pc}
`define ES_TO_MS_BUS_WD 71      // {res_from_mem, gr_we, dest, alu_result, pc}
`define MS_TO_WS_BUS_WD 70      // {gr_we, dest, final_result, pc}
`define WS_TO_RF_BUS_WD 38      // {rf_we, rf_waddr, rf_wdata}
`define FWD_BUS_WD      39       // {valid ^ gr_we, dest}