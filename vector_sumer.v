// 采用递归实现的加法器数,将个数为NUM,每个数宽度为WIDTH的以vec拼接送入的数相加,得到结果.
module vector_sumer #(
    parameter   NUM = 4,
    parameter   WIDTH = 8
) (
    input   [NUM*WIDTH-1:0]     vec,
    output  [WIDTH+$clog2(NUM)-1:0] sum
);




    generate
        // 边界为1,2
        if(NUM == 1) begin: genblk_n_eq_1
            assign sum = vec;
        end
        else if(NUM == 2) begin: genblk_n_eq_2
            assign sum = vec[WIDTH-1:0] + vec[2*WIDTH-1:WIDTH];
        end
        // 递归开始
        else begin: genblk_n_gt_2
            localparam M = NUM / 2; 
            wire [WIDTH+$clog2(M)-1:0]  sum0;
            wire [WIDTH+$clog2(NUM-M)-1:0]  sum1;

            vector_sumer #(M,WIDTH) u_sumer0
            (
                .vec(vec[M*WIDTH-1:0]),
                .sum(sum0)
            );

            vector_sumer #(NUM-M,WIDTH) u_sumer1
            (
                .vec(vec[NUM*WIDTH-1:M*WIDTH]),
                .sum(sum1)
            );
            assign sum = sum0 + sum1;
        end

    endgenerate
    
endmodule