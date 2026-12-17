// Bai 4.1: wb_stage cua pipeline nam tang chua xu ly xung dot. Viet than module theo dac ta.
`include "mycpu.vh"
module wb_stage (
    input  wire                        clk,
    input  wire                        reset,
    output wire                        ws_allowin, // hs: wb allowin
    input  wire                        ms_to_ws_valid, // hs: MEM to WB valid
    input  wire [`MS_TO_WS_BUS_WD-1:0] ms_to_ws_bus,
    output wire [`WS_TO_RF_BUS_WD-1:0] ws_to_rf_bus,
    output wire [`FWD_BUS_WD-1:0]      ws_fwd_bus,
    output wire [31:0]                 debug_wb_pc,
    output wire [3:0]                  debug_wb_rf_we,
    output wire [4:0]                  debug_wb_rf_wnum,
    output wire [31:0]                 debug_wb_rf_wdata
);
    // TODO: thanh ghi ws_valid, ms_to_ws_bus_r; ws_allowin (R5)
    wire ws_ready_go = 1'b1;
    reg ws_valid;
    reg [`MS_TO_WS_BUS_WD-1:0] ms_to_ws_bus_r;
    assign ws_allowin = ~ws_valid || (ws_ready_go);
    always @(posedge clk) begin
        if (reset) begin
            ws_valid <= 1'b0;
        end else if (ws_allowin) begin
            ws_valid <= ms_to_ws_valid;
            if (ms_to_ws_valid) begin 
                 ms_to_ws_bus_r <= ms_to_ws_bus;
            end
        end
    end
    // TODO: ws_to_rf_bus = {rf_we, dest, final_result}, rf_we = gr_we && ws_valid (R13)
    // gr_we[69], dest[68:64], final_result[63:32], pc[31:0]
    wire gr_we = ms_to_ws_bus_r[69];
    // rf_we[37], rf_waddr[36:32], rf_wdata[31:0]
    wire rf_we = gr_we && ws_valid;
    wire [4:0] rf_waddr = ms_to_ws_bus_r[68:64];
    wire [31:0] rf_wdata = ms_to_ws_bus_r[63:32];
    wire [31:0] ws_pc = ms_to_ws_bus_r[31:0];
    assign ws_to_rf_bus = {rf_we, rf_waddr, rf_wdata};
    // TODO: giao dien go loi (R14)
    assign debug_wb_pc = ws_pc;
    assign debug_wb_rf_wdata = rf_wdata;
    assign debug_wb_rf_we = {4{rf_we}};
    assign debug_wb_rf_wnum = rf_waddr;

    assign ws_fwd_bus = {ws_valid && gr_we, 1'b0, rf_waddr, rf_wdata};
endmodule
