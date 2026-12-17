// mem_stage cua pipeline nam tang chua xu ly xung dot. Viet than module theo dac ta.
`include "mycpu.vh"
module mem_stage (
    input  wire                        clk,
    input  wire                        reset,
    input  wire                        ws_allowin, // hs: WB allowin
    output wire                        ms_allowin, // hs: MEM allowin
    input  wire                        es_to_ms_valid, // hs: EXE to MEM valid
    input  wire [`ES_TO_MS_BUS_WD-1:0] es_to_ms_bus, 
    output wire                        ms_to_ws_valid, // hs: MEM to WB valid
    output wire [`MS_TO_WS_BUS_WD-1:0] ms_to_ws_bus,
    output wire [`FWD_BUS_WD-1:0]      ms_fwd_bus,
    input  wire [31:0]                 data_sram_rdata
);
    // TODO: thanh ghi ms_valid, es_to_ms_bus_r (R5)
    // res_from_mem[70], gr_we[69], dest[68:64], alu_result[63:32], pc[31:0]
    wire ms_ready_go = 1'b1;
    reg ms_valid;
    reg [`ES_TO_MS_BUS_WD-1:0] es_to_ms_bus_r;
    assign ms_allowin = ~ms_valid || (ms_ready_go && ws_allowin);
    assign ms_to_ws_valid = ms_valid && ms_ready_go;
    always @(posedge clk) begin
        if (reset) begin 
            ms_valid <= 1'b0;
        end else if (ms_allowin) begin
            ms_valid <= es_to_ms_valid;
            if (es_to_ms_valid) begin 
                es_to_ms_bus_r <= es_to_ms_bus;
            end
        end
    end
    // TODO: final_result = res_from_mem ? data_sram_rdata : alu_result (R12)
    wire res_from_mem = es_to_ms_bus_r[70];
    wire [31:0] alu_result = es_to_ms_bus_r[63:32];
    wire [31:0] final_result =  res_from_mem ? data_sram_rdata : alu_result;
    // TODO: ms_to_ws_bus (R9)
    // gr_we[69], dest[68:64], final_result[63:32], pc[31:0]
    wire gr_we = es_to_ms_bus_r[69];
    wire [4:0] dest = es_to_ms_bus_r[68:64];
    wire [31:0] ms_pc = es_to_ms_bus_r[31:0];
    assign ms_to_ws_bus = {gr_we, dest, final_result, ms_pc};

    assign ms_fwd_bus = {ms_valid && gr_we, 1'b0, dest, final_result};
endmodule
