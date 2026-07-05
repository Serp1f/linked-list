// 实际充当了arbiter和mux，给予仲裁并且将得到仲裁链表的请求送给next_ptr_ram和data_ram
// 采用round-robin仲裁
module link_arbiter #(
    parameter   LINK_NUM = 4,
    parameter   DEPTH =32,
    parameter   DWIDTH = 16
) (
    input   clk,
    input   rstn,

    input   entry_full,     // entry满了就不能写
    input   [LINK_NUM-1:0]  push_req,
    output  [LINK_NUM-1:0]  push_grant,
    input   [LINK_NUM*$clog2(DEPTH)-1:0]    push_addr,
    input   [LINK_NUM*DWIDTH-1:0]   push_data,

    output  [$clog2(DEPTH)-1:0] wr_addr,    // 访问next_ram和data_ram的地址
    output  [DWIDTH-1:0]    wr_data,    // 写入data_ram的数据

    input   [LINK_NUM-1:0]  link_empty,     // 链表空了就不能读，但是注意，empty是延后的，如果有rd_fw出现，empty的判定必须提前
    input   [LINK_NUM-1:0]  pop_req,
    output  [LINK_NUM-1:0]  pop_grant,
    input   [LINK_NUM*$clog2(DEPTH)-1:0]    pop_addr,
    output  [$clog2(DEPTH)-1:0] rd_addr

);

    wire [LINK_NUM-1:0] wr_req,rd_req;

    assign  wr_req  = push_req & {LINK_NUM{~entry_full}} ; // 如果entry全部被占用就不能写    
    assign  rd_req  = pop_req & ~link_empty;    // 如果某个链表空了就不能读

// 写请求仲裁逻辑

    arbiter_rr #(LINK_NUM) u_write_arb
    (
        .clk(clk),
        .rstn(rstn),
        .req(wr_req),
        .grant(push_grant)
    );

    mux_one_hot #(.N(LINK_NUM),.WIDTH($clog2(DEPTH))) u_waddr_mux
    (
        .mux_in(push_addr),
        .sel(push_grant),
        .mux_out(wr_addr)
    );

    mux_one_hot #(.N(LINK_NUM),.WIDTH(DWIDTH)) u_wdata_mux
    (
        .mux_in(push_data),
        .sel(push_grant),
        .mux_out(wr_data)
    );


// 读请求仲裁逻辑
    arbiter_rr #(LINK_NUM) u_read_arb
    (
        .clk(clk),
        .rstn(rstn),
        .req(rd_req),
        .grant(pop_grant)
    );

    mux_one_hot #(.N(LINK_NUM),.WIDTH($clog2(DEPTH))) u_raddr_mux
    (
        .mux_in(pop_addr),
        .sel(pop_grant),
        .mux_out(rd_addr)
    );

    
endmodule