module tb_link_stuct;

    parameter   LINK_NUM = 2;
    parameter   RAM_DEPTH = 32;
    parameter   DWIDTH = 16;

    logic [DWIDTH-1:0] link_queue[LINK_NUM][$];    // 用于检验数据是否正确
    reg clk,rstn;

    reg [LINK_NUM-1:0] pop_req;
    wire [LINK_NUM-1:0] pop_ack;
    reg [LINK_NUM-1:0]  push_req;
    wire [LINK_NUM-1:0] push_ack;
    reg [LINK_NUM*DWIDTH-1:0] wdata;

    wire [LINK_NUM-1:0] valid;
    wire [LINK_NUM*DWIDTH-1:0] rdata;

    always begin
    #5  clk = ~clk; // 时钟周期10ns
    end

    initial begin
        clk = 0;
        rstn = 0;
        pop_req = 0;
        push_req = 0;
        wdata = 0;
    #1;
    #20 rstn = 1'b1;
    end

    int i = 0;
    int wr_timeout_cnt[LINK_NUM];
    int rd_timeout_cnt[LINK_NUM];
    parameter timeout_th = 10;

    initial begin
    #50
    @(posedge clk) #1;
        push_req = 2'b11;
        wdata = {16'd17,16'd16};
    #160;
    @(posedge clk) #1;
        pop_req = 2'b11;
    #160;
    #1;
        push_req = 2'b00;
        wait(~|pop_ack);
    #10 
        $stop();
        pop_req = 2'b00;
    #50;
    @(posedge clk) #1;
        push_req = 2'b11;
        wdata = {16'd17,16'd16};
    #160;
    @(posedge clk) #1;
        pop_req = 2'b11;
    #160;
    #1;
        push_req = 2'b00;
        wait(~|pop_ack);
    #10 
        $stop();
    end

    // initial begin
    // #50;
    // @(posedge clk) #1;
    //     for(i=0;i<32;i=i+1) begin
    //         push(0,i);
    //     end
    // #10;
    // $stop();     
    // end

    // initial begin
    // #50;
    // @(posedge clk) #2;
    //     for(i=0;i<32;i=i+1) begin
    //         push(1,i+16);
    //     end
    // end


    link_struct #(  .LINK_NUM(LINK_NUM),
                    .RAM_DEPTH(RAM_DEPTH),
                    .DWIDTH(DWIDTH)
    ) u_link_struct (
        .clk(clk),
        .rstn(rstn),

        .pop_req(pop_req),
        .pop_ack(pop_ack),
        .push_req(push_req),
        .push_ack(push_ack),
        .wdata(wdata),
        .valid(valid),
        .rdata(rdata)
    );

// 冒烟case，只有link0访问
    task push;
        input   [$clog2(LINK_NUM)-1:0] index;
        input   [DWIDTH-1:0]    value;

        begin
            wr_timeout_cnt[index] = 0;
            link_queue[index].push_back(value);
            push_req[index] = 1'b1;
            wdata[index*DWIDTH+:DWIDTH] = value;
            wait((push_ack[index] == 1) || (wr_timeout_cnt[index] > timeout_th));
            @(posedge clk);
            push_req[index] = 1'b0;
            wdata[index*DWIDTH+:DWIDTH]=0;
        end
    endtask

    task pop;

        input   [$clog2(LINK_NUM)-1:0] index;

        begin
            rd_timeout_cnt[index] = 0;
            pop_req[index] = 1'b1;
            @(posedge clk) #0.1;
            while (~(pop_req[index] && pop_ack[index])) begin   // 没有握手成功就一直等待
                @(posedge clk) #0.1;
                rd_timeout_cnt[index] = rd_timeout_cnt[index] + 1;
                if(rd_timeout_cnt[index] > timeout_th)  // 如果超过阈值，大概率说明链表已空，取消请求
                    break;
            end
            pop_req[index] = 1'b0;
        end
    endtask

// link的检验模块

    genvar k;
    generate
        for(k=0;k<LINK_NUM;k=k+1) begin
            always @(posedge clk ) begin
                if(push_req[i])
                    wr_timeout_cnt[i] <= (push_ack[i]) ? 0 : wr_timeout_cnt[i] + 1; 
                else
                    wr_timeout_cnt[i] <= 0;
            end
        end
    endgenerate

    generate
        for(k=0;k<LINK_NUM;k=k+1) begin
            always @(posedge clk ) begin
                if(pop_req[i])
                    rd_timeout_cnt[i] <= (pop_ack[i]) ? 0 : rd_timeout_cnt[i] + 1; 
                else
                    rd_timeout_cnt[i] <= 0;
            end
        end
    endgenerate

    logic [DWIDTH-1:0] link_value[LINK_NUM];
    generate

        for(k=0;k<LINK_NUM;k=k+1) begin
        always @(posedge clk ) begin
            if(valid[k]) begin
                link_value[k] = link_queue[k].pop_front();
                if(link_value[k] != rdata[k*DWIDTH+:DWIDTH])
                    $display("wrong value for link %d",k);
            end            
        end
    end
    endgenerate

    
    task wr_rd_with_interval; 
    begin
        #50 @(posedge clk) #0.1;
        for(i=0;i<10;i=i+1) begin
            push(0,i);
            @(posedge clk) #0.1;    //  先间隔一拍
        end
    #50 @(posedge clk) #0.1;
        for(i=0;i<10;i=i+1) begin
            pop(0);
            @(posedge clk) #0.1;
        end
    #20 $stop();    
    end
    endtask

    task wr_rd_without_interval;
        begin
    #50 @(posedge clk) #0.1;
        for(i=0;i<10;i=i+1) begin
            push(0,i);
        end
    #50 @(posedge clk) #0.1;
        for(i=0;i<10;i=i+1) begin
            pop(0);
        end
    #20 $stop();             
        end
    endtask

    task wr_rd_continue;
    #50 @(posedge clk) #0.1;
        i = 0;
        wr_timeout_cnt[0] = 0;
        while (wr_timeout_cnt[0] <= timeout_th) begin
            push(0,i);
            i = i + 1;
        end
    #50 @(posedge clk) #0.1;
        i = 0;
        rd_timeout_cnt[0] = 0;
        while (rd_timeout_cnt[0] <= timeout_th) begin
            pop(0);
            i = i + 1;
        end
    #20 $stop();     
    endtask

    task  wr_continue;

        input   [$clog2(LINK_NUM)-1:0]  index;
        input   [DWIDTH-1:0] value;

    begin
        @(posedge clk) #0.1;
        wr_timeout_cnt[index] = 0;
        while (wr_timeout_cnt[index] <= timeout_th) begin
            push(index,value);
        end
    end

    endtask

    task  rd_continue;

        input   [$clog2(LINK_NUM)-1:0]  index;

    begin
        @(posedge clk) #0.1;
        rd_timeout_cnt[index] = 0;
        while (rd_timeout_cnt[index] <= timeout_th) begin
            pop(index);
        end
    end
    
    endtask

endmodule