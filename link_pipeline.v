// link_struct的指令流水线，包含数据前移功能
module link_pipelinke #(
    parameter   LINK_NUM = 4,
    parameter   DEPTH = 32,
    parameter   DWIDTH = 16
) (
    input   clk,
    input   rstn,

// 从仲裁器来
// 写请求
    input  [LINK_NUM-1:0]  push_grant,
    input  [$clog2(DEPTH)-1:0] push_addr, 
    input  [DWIDTH-1:0]    push_data, 
// 读请求
    input  [LINK_NUM-1:0]  pop_grant,
    input  [$clog2(DEPTH)-1:0] pop_addr,

// 访问next ram
// 写端口
    output   next_ram_wen,
    output   [$clog2(DEPTH)-1:0] next_ram_waddr,
    output   [$clog2(DEPTH)-1:0] next_ram_wdata,

// 读端口
    input   next_ram_ren,
    input   [$clog2(DEPTH)-1:0] next_ram_raddr,
    output  [$clog2(DEPTH)-1:0] next_ram_rdata,

// 访问data ram
// 写端口
    output   data_ram_wen,
    output   [$clog2(DEPTH)-1:0] data_ram_waddr,
    output   [DWIDTH-1:0] data_ram_wdata,

// 读端口
    input   data_ram_ren,
    input   [$clog2(DEPTH)-1:0] data_ram_raddr,
    output  [DWIDTH-1:0] data_ram_rdata,

// 与link_ctrl
    output   [LINK_NUM-1:0]  head_update,
    output   [LINK_NUM-1:0]  tail_update,
    output   [LINK_NUM*$clog2(DEPTH)-1:0] next_head_ptr,      // 下一个头指针
    output   [LINK_NUM*$clog2(DEPTH)-1:0] next_tail_ptr,       // 下一个尾指针
    input    [LINK_NUM-1:0]     empty,  

//  与entry_allocator
// 释放
    output      free,
    output      [$clog2(DEPTH)-1:0] entry_free,

// 分配空闲地址
    output      allocate,
    input       [$clog2(DEPTH)-1:0] entry_allocate,
    // input       full
// 给链表读请求回复数据
    output      [LINK_NUM-1:0]  o_valid,
    output      [LINK_NUM*DWIDTH-1:0]    o_data

);

    reg [LINK_NUM-1:0] push_grant_d1,pop_grant_d1;
    reg [$clog2(DEPTH)-1:0] entry_allocate_d1;
    wire [$clog2(DEPTH)-1:0] af_fw_push_addr,af_fw_pop_addr;
    wire wr_fw,rd_fw;     // 写数据需要数据前移
    reg [LINK_NUM-1:0]  empty_d1;

//  第三级输出
    reg [LINK_NUM-1:0]  pop_grant_d2;
    reg [LINK_NUM*DWIDTH-1:0]  data_ram_rdata_d2;
    genvar i;

//--------------------- D1 -------------------//
//处理数据前移逻辑
// 当前拍拿到请求的link和前一拍的一样
    assign  wr_fw = |(push_grant & push_grant_d1);
    assign  rd_fw = |(pop_grant & pop_grant_d1);

    // assign  af_fw_push_addr = wr_bypass ? entry_allocate_d1 : push_addr;
    assign  af_fw_push_addr = entry_allocate_d1 & {$clog2(DEPTH){wr_fw}} | (push_addr & {$clog2(DEPTH){~wr_fw}});
    assign  af_fw_pop_addr = next_ram_rdata & {$clog2(DEPTH){rd_fw}} | (pop_addr & {$clog2(DEPTH){~rd_fw}});

// 处理写入逻辑，会按照wr_ptr的地址向data_ram写入数据，向next_ram写入新分配的指针

    assign  data_ram_wen = |push_grant;
    assign  data_ram_waddr = entry_allocate;     // data_ram的写永远以entry_allocate为地址
    assign  data_ram_wdata = push_data;     // 已经在link_arbiter中mux完毕

    assign  next_ram_wen = |(push_grant & ~empty);     // 在链表为空的时候，第一个写请求不必写next_ram
    // assign  next_ram_wen = |push_grant;     // 但是因为empty更新有延迟，所以还是需要加上
    assign  next_ram_waddr = af_fw_push_addr;
    assign  next_ram_wdata = entry_allocate;

    always @(posedge clk ) begin
        if(~rstn)
            push_grant_d1 <= {LINK_NUM{1'b0}};
        else
            push_grant_d1 <= push_grant;
    end

    always @(posedge clk ) begin
        if(~rstn)
            pop_grant_d1 <= {LINK_NUM{1'b0}};
        else
            pop_grant_d1 <= pop_grant;
    end

    always @(posedge clk ) begin
        if(~rstn)
            empty_d1 <= {LINK_NUM{1'b1}};
        else
            empty_d1 <= empty;
    end

// 处理entry_allocate的打拍以及更新占用
    assign  allocate = |push_grant;
    always @(posedge clk ) begin
        if(~rstn)
            entry_allocate_d1 <= 'd0;
        if(|push_grant)
            entry_allocate_d1 <= entry_allocate;
    end
// 处理entry_free释放空闲entry
    assign  free = |pop_grant;
    assign  entry_free = pop_addr;

// 处理读出逻辑，会按照rd_ptr的地址从data_ram读出，从next_ram读出下一个指针

    assign  data_ram_ren = |pop_grant;
    assign  data_ram_raddr = af_fw_pop_addr;
   
    assign  next_ram_ren = |pop_grant;
    assign  next_ram_raddr = af_fw_pop_addr;

//--------------------- D2 -------------------//

// 解码逻辑，next_ram读出的数据作为下一个head_ptr,entry_allocate_d1作为下一个tail_ptr
    assign  head_update = pop_grant_d1 | (empty_d1 & push_grant_d1);  // 第一个请求也需要更新head
    assign  tail_update = push_grant_d1;
    generate
        for(i=0;i<LINK_NUM;i=i+1) begin
            assign  next_tail_ptr[i*$clog2(DEPTH)+:$clog2(DEPTH)] = {$clog2(DEPTH){push_grant_d1[i]}} & entry_allocate_d1;
            assign  next_head_ptr[i*$clog2(DEPTH)+:$clog2(DEPTH)] = {$clog2(DEPTH){pop_grant_d1[i]}} & next_ram_rdata | ({$clog2(DEPTH){empty_d1[i] & push_grant_d1[i]}} & entry_allocate_d1);
        end
    endgenerate

// 链表读请求的返回通路
    always @(posedge clk ) begin
        if(~rstn)
            pop_grant_d2 <= 1'b0;
        else
            pop_grant_d2 <= pop_grant_d1;
    end

    always @(posedge clk ) begin
        if(~rstn)
            data_ram_rdata_d2 <= 'd0;
        else if(|pop_grant_d1)
            data_ram_rdata_d2 <= data_ram_rdata;
    end

//--------------------- D3 -------------------//
// 向下游输出
    assign  o_valid = pop_grant_d2;
    assign  o_data  = data_ram_rdata_d2;

    
endmodule