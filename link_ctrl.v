module link_ctrl #(
    parameter DEPTH = 32
)(
    input   clk,
    input   rstn,

// 与上游交互
    input   head_update,
    input   tail_update,
    output  [$clog2(DEPTH)-1:0] wr_ptr,     // 实际上就是尾指针
    output  [$clog2(DEPTH)-1:0] rd_ptr,     // 实际上就是头指针
    input   [$clog2(DEPTH)-1:0] next_head_ptr,      // 下一个头指针
    input  [$clog2(DEPTH)-1:0] next_tail_ptr,       // 下一个尾指针
// 只更新link_len

    input   len_inc,
    input   len_dec,

    output  empty
);

    reg [$clog2(DEPTH)-1:0] head_ptr,tail_ptr;
    reg [$clog2(DEPTH):0]   link_len;   // link_len多保留一位，因为link_len最大是深度，如果深度刚好为2的幂次，则会溢出
// link_len在D1更新，head_ptr,tail_ptr在D2更新

    always @(posedge clk ) begin
        if(~rstn)
            head_ptr <= 0;
        else if(head_update)  // 在最后一个数据弹出时不更新头指针
            head_ptr <= next_head_ptr;
    end

    always @(posedge clk ) begin
        if(~rstn)
            tail_ptr <= 0;
        else if(tail_update)
            tail_ptr <= next_tail_ptr;
    end

    always @(posedge clk ) begin
        if(~rstn)
            link_len <= 0;
        else if(len_inc ^ len_dec)
            link_len <= len_inc ? link_len + 1'b1 : link_len - 1'b1;
    end

    assign rd_ptr = head_ptr;
    assign wr_ptr = tail_ptr;

    assign empty = ~|link_len;
    
endmodule