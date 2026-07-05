module entry_allocator #(
    parameter   DEPTH = 32
) (
    input   clk,
    input   rstn,

// 指针被用完，空间可以释放
    input   free,
    input   [$clog2(DEPTH)-1:0] entry_free,

// 分配空闲地址
    input   allocate,
    output  reg [$clog2(DEPTH)-1:0] entry_allocate,
    output  full    // 所有entry分配完毕,没有可以分配的entry,此时entry_allocate无效
);

    reg [DEPTH-1:0] entries;     //所有空闲表项，1表示空闲，0表示被占用
    wire [DEPTH-1:0] entries_MSB_all_one;   // 高位为0的全部填补为1,这样只有低位为0.
    wire [$clog2(DEPTH):0] entries_LSB_cnt;
    wire [DEPTH-1:0] entry_free_one_hot;
    wire [DEPTH-1:0] entry_allocate_one_hot;

// 解码成one_hot

    genvar i;
    generate
        for(i=0;i<DEPTH;i=i+1) begin: genblk_entry_free_decode
            assign entry_free_one_hot[i] = entry_free == i;
        end
    endgenerate

// 更新entries，当free清零

    always @(posedge clk) begin
        if(~rstn)
            entries <= {DEPTH{1'b1}};
        else if(free) begin
            if(allocate)
                entries <= (entries | entry_free_one_hot) & (~entry_allocate_one_hot);
            else
                entries <= entries | entry_free_one_hot;
        end
        else if(allocate)
            entries <= entries & (~entry_allocate_one_hot);
    end

// 找出entries的LSB
    integer j;
    always@(*) begin
        entry_allocate = 'd0;
        for(j=DEPTH-1;j>=0;j=j-1) begin
            if(entries[j] == 1'b1)
                entry_allocate = j;
        end
    end

    assign full = &entries;     // 说明entrise全部为0，没有空闲entry了

endmodule