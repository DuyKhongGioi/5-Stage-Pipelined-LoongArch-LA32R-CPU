
module dpd_detector(
    input  wire reg_wr, 
    input  wire [4:0] dpd_dest,
    input  wire [4:0] ds_dest,
    output wire is_dpd
);
    assign is_dpd = reg_wr && (dpd_dest != 5'd0) && (dpd_dest == ds_dest);

endmodule