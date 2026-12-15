// ALU cua CPU LA32R: 12 phep tinh, chon bang ma mot-nong alu_op.
//   bit: 0 add  1 sub  2 slt  3 sltu  4 and  5 nor  6 or  7 xor  8 sll  9 srl  10 sra  11 lui
module alu (
    input  wire [11:0] alu_op,
    input  wire [31:0] alu_src1,
    input  wire [31:0] alu_src2,
    output wire [31:0] alu_result
);
    wire op_add  = alu_op[0];
    wire op_sub  = alu_op[1];
    wire op_slt  = alu_op[2];
    wire op_sltu = alu_op[3];
    wire op_and  = alu_op[4];
    wire op_nor  = alu_op[5];
    wire op_or   = alu_op[6];
    wire op_xor  = alu_op[7];
    wire op_sll  = alu_op[8];
    wire op_srl  = alu_op[9];
    wire op_sra  = alu_op[10];
    wire op_lui  = alu_op[11];

    // mot bo cong 32 bit dung chung cho add, sub, slt, sltu: a - b = a + ~b + 1
    wire        do_sub         = op_sub | op_slt | op_sltu;
    wire [31:0] adder_b        = do_sub ? ~alu_src2 : alu_src2;
    wire        cin            = do_sub;
    wire [32:0] sum            = {1'b0, alu_src1} + {1'b0, adder_b} + {32'd0, cin};
    wire [31:0] add_sub_result = sum[31:0];
    wire        cout           = sum[32];

    // a < b (co dau): dau khac nhau thi a < b khi a am; cung dau thi xem dau cua a - b
    wire slt_result  = (alu_src1[31] & ~alu_src2[31])
                     | (~(alu_src1[31] ^ alu_src2[31]) & add_sub_result[31]);
    // a < b (khong dau): a - b co muon, tuc khong nho ra
    wire sltu_result = ~cout;

    wire [31:0] and_result = alu_src1 & alu_src2;
    wire [31:0] or_result  = alu_src1 | alu_src2;
    wire [31:0] nor_result = ~or_result;
    wire [31:0] xor_result = alu_src1 ^ alu_src2;

    wire [4:0]  sa         = alu_src2[4:0];
    wire [31:0] sll_result = alu_src1 << sa;
    wire [31:0] srl_result = alu_src1 >> sa;
    wire [31:0] sra_result = $signed(alu_src1) >>> sa;

    // mux one hot dang AND-OR
    assign alu_result = ({32{op_add | op_sub}} & add_sub_result)
                      | ({32{op_slt}}          & {31'd0, slt_result})
                      | ({32{op_sltu}}         & {31'd0, sltu_result})
                      | ({32{op_and}}          & and_result)
                      | ({32{op_nor}}          & nor_result)
                      | ({32{op_or}}           & or_result)
                      | ({32{op_xor}}          & xor_result)
                      | ({32{op_sll}}          & sll_result)
                      | ({32{op_srl}}          & srl_result)
                      | ({32{op_sra}}          & sra_result)
                      | ({32{op_lui}}          & alu_src2);
endmodule
