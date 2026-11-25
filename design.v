module breakout(clk, reset, matrix_x, matrix_y, lbtn, rbtn);

    input clk, reset, lbtn, rbtn;
    output [7:0] matrix_x, matrix_y;
    wire [2:0] ball_x, ball_y, paddle_x;
    wire game_clk;

    // instantiate
    clock_divider c1 (
        .clk(clk),
        .reset(reset),
        .clkout(game_clk)
    );
    ball b1 (
        .clk(game_clk),
        .reset(reset),
        .loc_x(ball_x),
        .loc_y(ball_y),
        .paddle_loc(paddle_x)
    );
    paddle p1 (
        .clk(game_clk),
        .reset(reset),
        .lbtn(lbtn),
        .rbtn(rbtn),
        .loc(paddle_x)
    );
    display d1 (
        .clk(clk),
        .reset(reset),
        .loc_x(ball_x),
        .loc_y(ball_y),
        .pad_loc(paddle_x),
        .matrix_x(matrix_x),
        .matrix_y(matrix_y)
    );

endmodule

// NOTES
// should I make the board taller? / map to 16x16

module game_clock(clk, clkout, reset);
    input clk reset;
    output reg clkout;

    reg [9:0] count;

    always @(posedge clk or negedge reset) begin
    if (!reset) begin
        count <= 0;
        clkout <= 0;
    end
    else if (count == 10'd999) begin
        count <= 0;
        clkout <= ~clkout;
    end
    else count <= count + 1;
    end

endmodule

// takes location and paints onto matrix w/ row scanning
module display(loc_x, loc_y, matrix_x, matrix_y, pad_loc, clk, reset);
    input clk, reset;
    input [2:0] loc_x, loc_y, pad_loc;
    output reg [7:0] matrix_x, matrix_y;

    reg [2:0] scan;

    always @(posedge clk or negedge reset) begin
        if (!reset) scan <= 0;
        else scan <= scan + 1;
    end

    always @(*) begin
        matrix_y = 8'b10000000 >> scan;
        matrix_x = 8'b0;

        // paddle at ground
        if (scan == 0)
            matrix_x = 8'b00000111 << pad_loc;

        // ball
        if (scan == loc_y)
            matrix_x = matrix_x | (8'b00000001 << loc_x); 
            // preserves any LED alr turned on
    end

endmodule

// where is the ball?
module ball(loc_x, loc_y, paddle_loc, clk, reset);

input clk, reset;
input [2:0] paddle_loc;
output reg [2:0] loc_x, loc_y;
reg m_x, m_y, contact_x, contact_y;

always @(posedge clk or negedge reset) begin

    contact_x = 0;
    contact_y = 0;

    // reset
    if (!reset) begin
        loc_x = 0;
        loc_y = 3'd5;
        m_x = 1;
        m_y = 0;
    end
    else begin
        // collision
        if ((m_x && loc_x == 3'd7) 
            || (!m_x && loc_x == 0)) 
                contact_x = 1;
        if ((m_y && loc_y == 3'd7) || 
            (!m_y && loc_y == 0) || 
            (!m_y && loc_y == paddle_loc)) 
                contact_y = 1;
        
        if (contact_x) m_x = ~m_x;
        if (contact_y) m_y = ~m_y;

        // next location
        if (m_x) loc_x <= loc_x + 1;
        else loc_x <= loc_x - 1;
        if (m_y) loc_y <= loc_y + 1;
        else loc_y <= loc_y - 1;
    end
end

endmodule

// paddle control
module paddle(lbtn, rbtn, loc, clk, reset);

    input lbtn, rbtn, clk, reset;
    output reg [2:0] loc;

    always @(posedge clk or negedge reset) begin
        if (!reset) loc = 0;
            else begin
            if (lbtn && loc != 0) loc <= loc - 1;
            else if (rbtn && loc != 3'd5) loc <= loc + 1;
        end
    end

endmodule
