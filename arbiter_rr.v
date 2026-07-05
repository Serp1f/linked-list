// round-robin仲裁器
module arbiter_rr #(
    parameter  WIDTH = 4    // 请求的个数
) (
    input   clk,
    input   rstn,

    input   [WIDTH-1:0] req,
    output  [WIDTH-1:0] grant
);

    reg [WIDTH-1:0] token;  // one_hot信号，某位为1代表此位有优先权。
    wire [2*WIDTH-1:0] double_req;
    wire [2*WIDTH-1:0] double_req_tmp;
    wire [2*WIDTH-1:0] double_grant;
    wire ga;    // 有请求并且有仲裁给予

// arbiter的实现方式
// 仲裁实际上是从左往右寻找最靠近token的1（可以循环，即在token右边的1）
// 那么用req - token即得最近的1，左边保持不变，右边变为01..1。0即是最近的1.
// double_req则是为了完成循环的操作
    assign  double_req = {req,req};
    assign  double_req_tmp = double_req - token;
    assign  double_grant = double_req & ~double_req_tmp;
    assign  grant = double_grant[WIDTH-1:0] | double_grant[2*WIDTH-1:WIDTH];
    assign  ga = |grant;

// token更新
    always @(posedge clk ) begin
        if(~rstn)
            token <= {{(WIDTH-1){1'b0}},1'b1};
        else if(ga)
            token <= {token[WIDTH-2:0],token[WIDTH-1]};     // round-robin就是每次优先权移位一次
    end

endmodule