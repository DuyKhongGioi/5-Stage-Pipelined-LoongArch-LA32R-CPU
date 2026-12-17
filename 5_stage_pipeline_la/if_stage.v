// if_stage cua pipeline nam tang chua xu ly xung dot. Viet than module theo dac ta.
`include "mycpu.vh"
module if_stage (
    input  wire                        clk,
    input  wire                        reset,
    input  wire                        ds_allowin, // IF allows input
    input  wire [`BR_BUS_WD-1:0]       br_bus,
    output wire                        fs_to_ds_valid, // IF to ID valid
    output wire [`FS_TO_DS_BUS_WD-1:0] fs_to_ds_bus, // fs_inst[63:32], fs_pc[31:0]
    output wire                        inst_sram_en,
    output wire [3:0]                  inst_sram_we,
    output wire [31:0]                 inst_sram_addr,
    output wire [31:0]                 inst_sram_wdata,
    input  wire [31:0]                 inst_sram_rdata
);
    wire to_fs_valid = ~reset;
    reg fs_valid;
    wire br_taken;
    // handshake signals
    wire fs_ready_go = 1'b1;
    wire fs_allowin = ~fs_valid || (fs_ready_go && ds_allowin);
    assign fs_to_ds_valid = fs_valid  && fs_ready_go && ~br_taken;

    // TODO: tang tien IF: nextpc = br_taken ? br_target : fs_pc + 4 (R1)
    reg [31:0] fs_pc;
    wire [31:0] br_target;
    assign {br_taken, br_target} = br_bus;
    wire [31:0] nextpc;
    assign nextpc = br_taken ? br_target : fs_pc + 32'd4;
    // TODO: thanh ghi fs_valid, fs_pc; reset dat fs_pc = 0x1bfffffc (R2) 
    always @(posedge clk) begin 
        if (reset) begin 
            fs_valid <= 1'b0;
            fs_pc <= 32'h1bfffffc;
        end else if (fs_allowin) begin
            fs_valid <= to_fs_valid;
            if (to_fs_valid) begin 
                fs_pc <= nextpc;
            end
        end
    end
    // TODO: giao dien RAM lenh: inst_sram_en, inst_sram_addr = nextpc (R3)
    assign inst_sram_en = to_fs_valid && fs_allowin;
    assign inst_sram_addr = nextpc;
    assign inst_sram_we = 4'b0; // instruction ram is not written
    assign inst_sram_wdata = 32'd0;
    // TODO: fs_to_ds_bus = {inst_sram_rdata, fs_pc} (R4)
    assign fs_to_ds_bus = {inst_sram_rdata, fs_pc};
endmodule

