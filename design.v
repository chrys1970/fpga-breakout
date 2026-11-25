module breakout(clk, reset, matrix_x, matrix_y, lbtn, rbtn);

    input clk, reset, lbtn, rbtn;
    output [7:0] matrix_x, matrix_y;
    wire [2:0] ball_x, ball_y;

    // instantiate
    ball b1 (
        .clk(clk),
        .reset(reset),
        .loc_x(ball_x),
        .loc_y(ball_y)
    );
    paddle p1 (
        .clk(clk),
        .lbtn(lbtn),
        .rbtn(rbtn),
        .loc(paddle_x)
    );
    display d1 (
        .loc_x(ball_x),
        .loc_y(ball_y),
        .paddle_x(paddle_x),
        .matrix_x(matrix_x),
        .matrix_y(matrix_y)
    );

endmodule

// NOTES
// should I make the board taller?

// takes location and paints onto matrix
module display(loc_x, loc_y, matrix_x, matrix_y, pad_loc);
    input [2:0] loc_x, loc_y;
    output reg [7:0] matrix_x, matrix_y;

    always @(*) begin

        // ball
        case (loc_x)
        3'd0: matrix_x = 8'b00000001;
        3'd1: matrix_x = 8'b00000010;
        3'd2: matrix_x = 8'b00000100;
        3'd3: matrix_x = 8'b00001000;
        3'd4: matrix_x = 8'b00010000;
        3'd5: matrix_x = 8'b00100000;
        3'd6: matrix_x = 8'b01000000;
        3'd7: matrix_x = 8'b10000000;
        default: matrix_x = 8'b00000000;
        endcase

        case (loc_y)
        3'd0: matrix_y = 8'b00000001;
        3'd1: matrix_y = 8'b00000010;
        3'd2: matrix_y = 8'b00000100;
        3'd3: matrix_y = 8'b00001000;
        3'd4: matrix_y = 8'b00010000;
        3'd5: matrix_y = 8'b00100000;
        3'd6: matrix_y = 8'b01000000;
        3'd7: matrix_y = 8'b10000000;
        default: matrix_y = 8'b00000000;
        endcase

        // paddle // hell but they're going to run into each other
        case (pad_loc)
        
    end

endmodule

// where is the ball?
module ball(m_x, m_y, loc_x, loc_y, clk, reset);

input clk;
output [2:0] loc_x, loc_y;
reg m_x, m_y;

always @(posedge clk) begin
    // reset TODO

    // collision
    if (loc_x + 1 == 3'd7) m_x <= ~m_x;
    if (loc_y + 1 == 3'd7) m_y <= ~m_y;

    // next location
    if (m_x) loc_x <= loc_x + 1;
    else loc_x <= loc_x - 1;
    if (m_y) loc_y <= loc_y + 1;
    else loc_y <= loc_y - 1;
end

endmodule

// paddle control
module paddle(lbtn, rbtn, loc, clk);

    input lbtn, rbtn, clk;
    output reg [2:0] loc;

    always @(posedge clk) begin
        if (lbtn && loc != 0) loc <= loc - 1;
        else if (rbtn && loc != 3'd7) loc <= loc + 1;
    end

endmodule