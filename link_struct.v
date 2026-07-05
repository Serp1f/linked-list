// 链表的顶层模块
module link_struct #(
    parameter   LINK_NUM = 4,
    parameter   RAM_DEPTH = 32,
    parameter   DWIDTH = 16
) (
    input   clk,
    input   rstn,

    input   [LINK_NUM-1:0]  pop_req,
    output  [LINK_NUM-1:0]  pop_ack,
    input   [LINK_NUM-1:0]  push_req,
    output  [LINK_NUM-1:0]  push_ack,
    input   [LINK_NUM*DWIDTH-1:0]   wdata,

// 这里简单处理，不考虑后续反压的情况，等整体验证完再考虑
    output  [LINK_NUM-1:0]  valid,      // 数据输出有效
    output  [LINK_NUM*DWIDTH-1:0]  rdata
);

    genvar i;
// arb:link_arbiter
// enal:entry_allocator
// pipe:link_pipeline
// lc:link_ctrl
// nm:next_ram
// dm:data_ram
    wire enal_arb_full;
    wire [LINK_NUM*$clog2(RAM_DEPTH)-1:0]   lc_arb_tail_ptr,lc_arb_head_ptr;
    wire [$clog2(RAM_DEPTH)-1:0]    arb_pipe_waddr,arb_pipe_raddr;
    wire [DWIDTH-1:0] arb_pipe_wdata;
    wire [LINK_NUM-1:0] lc_arb_empty;

    wire [LINK_NUM-1:0] pipe_lc_head_update,pipe_lc_tail_update;
    wire [LINK_NUM*$clog2(RAM_DEPTH)-1:0]   pipe_lc_next_head_ptr,pipe_lc_next_tail_ptr;

    wire pipe_nm_wen,pipe_nm_ren;
    wire [$clog2(RAM_DEPTH)-1:0] pipe_nm_waddr,pipe_nm_raddr;
    wire [$clog2(RAM_DEPTH)-1:0] pipe_nm_wdata;
    wire [$clog2(RAM_DEPTH)-1:0] nm_pipe_rdata;

    wire pipe_dm_wen,pipe_dm_ren;
    wire [$clog2(RAM_DEPTH)-1:0] pipe_dm_waddr,pipe_dm_raddr;
    wire [DWIDTH-1:0] pipe_dm_wdata;
    wire [DWIDTH-1:0] dm_pipe_rdata;

    wire pipe_enal_free;
    wire [$clog2(RAM_DEPTH)-1:0] pipe_enal_entry_free;
    wire pipe_enal_allocate;
    wire [$clog2(RAM_DEPTH)-1:0] pipe_enal_entry_allocate;

//------------------ link arbiter -----------------//


    link_arbiter #(.LINK_NUM(LINK_NUM),.DEPTH(RAM_DEPTH),.DWIDTH(DWIDTH)) u_link_arbiter
    (
        .clk(clk),
        .rstn(rstn),

        .entry_full(enal_arb_full),
        .push_req(push_req),
        .push_grant(push_ack),
        .push_addr(lc_arb_tail_ptr),
        .push_data(wdata),
// 仲裁后的結果
        .wr_addr(arb_pipe_waddr),
        .wr_data(arb_pipe_wdata),
        
        .link_empty(lc_arb_empty),
        .pop_req(pop_req),
        .pop_grant(pop_ack),
        .pop_addr(lc_arb_head_ptr),
// 仲裁后的結果
        .rd_addr(arb_pipe_raddr)
    );


//------------------ link ctrl -----------------//

    generate
        for(i=0;i<LINK_NUM;i=i+1) begin
            link_ctrl #(.DEPTH(RAM_DEPTH)) u_link_ctrl
            (
                .clk(clk),
                .rstn(rstn),

                .head_update(pipe_lc_head_update[i]),
                .tail_update(pipe_lc_tail_update[i]),
                .wr_ptr(lc_arb_tail_ptr[i*$clog2(RAM_DEPTH)+:$clog2(RAM_DEPTH)]),
                .rd_ptr(lc_arb_head_ptr[i*$clog2(RAM_DEPTH)+:$clog2(RAM_DEPTH)]),
                .next_head_ptr(pipe_lc_next_head_ptr[i*$clog2(RAM_DEPTH)+:$clog2(RAM_DEPTH)]),
                .next_tail_ptr(pipe_lc_next_tail_ptr[i*$clog2(RAM_DEPTH)+:$clog2(RAM_DEPTH)]),

                .len_inc(push_ack[i]),
                .len_dec(pop_ack[i]),
                .empty(lc_arb_empty[i])
            );
        end
    endgenerate

//------------------ link pipeline -----------------//

    link_pipelinke #(.LINK_NUM(LINK_NUM),.DEPTH(RAM_DEPTH),.DWIDTH(DWIDTH)) u_link_pipeline
    (
        .clk(clk),
        .rstn(rstn),
        
        .push_grant(push_ack),
        .push_addr(arb_pipe_waddr),
        .push_data(arb_pipe_wdata),
        
        .pop_grant(pop_ack),
        .pop_addr(arb_pipe_raddr),
        
        .next_ram_wen(pipe_nm_wen),
        .next_ram_waddr(pipe_nm_waddr),
        .next_ram_wdata(pipe_nm_wdata),

        .next_ram_ren(pipe_nm_ren),
        .next_ram_raddr(pipe_nm_raddr),
        .next_ram_rdata(nm_pipe_rdata),

        .data_ram_wen(pipe_dm_wen),
        .data_ram_waddr(pipe_dm_waddr),
        .data_ram_wdata(pipe_dm_wdata),

        .data_ram_ren(pipe_dm_ren),
        .data_ram_raddr(pipe_dm_raddr),
        .data_ram_rdata(dm_pipe_rdata),

        .head_update(pipe_lc_head_update),
        .tail_update(pipe_lc_tail_update),
        .next_head_ptr(pipe_lc_next_head_ptr),
        .next_tail_ptr(pipe_lc_next_tail_ptr),
        .empty(lc_arb_empty),

        .free(pipe_enal_free),
        .entry_free(pipe_enal_entry_free),

        .allocate(pipe_enal_allocate),
        .entry_allocate(pipe_enal_entry_allocate),

        .o_valid(valid),
        .o_data(rdata)
    );

//------------------ entry allocator -----------------//    

    entry_allocator #(.DEPTH(RAM_DEPTH)) u_entry_allocator
    (
        .clk(clk),
        .rstn(rstn),

        .free(pipe_enal_free),
        .entry_free(pipe_enal_entry_free),

        .allocate(pipe_enal_allocate),
        .entry_allocate(pipe_enal_entry_allocate),

        .full(enal_arb_full)
    );

//------------------ data ram -----------------//    

    ram_2p #(.DEPTH(RAM_DEPTH),.WIDTH(DWIDTH)) u_data_ram
    (
        .clk(clk),
        
        .wen(pipe_dm_wen),
        .waddr(pipe_dm_waddr),
        .wdata(pipe_dm_wdata),

        .ren(pipe_dm_ren),
        .raddr(pipe_dm_raddr),
        .rdata(dm_pipe_rdata)
    );

//------------------ next ram -----------------//    

    ram_2p #(.DEPTH(RAM_DEPTH),.WIDTH($clog2(RAM_DEPTH))) u_next_ram
    (
        .clk(clk),
        
        .wen(pipe_nm_wen),
        .waddr(pipe_nm_waddr),
        .wdata(pipe_nm_wdata),

        .ren(pipe_nm_ren),
        .raddr(pipe_nm_raddr),
        .rdata(nm_pipe_rdata)
    );

endmodule