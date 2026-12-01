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
    brick b1 (
        .ball_x(ball_x+1);
    )

endmodule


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
module display(loc_x, loc_y, matrix_x, matrix_y, pad_loc, clk, reset, brick_loc, mode_loc, game_clk);
    input clk, reset, game_clk;
    input [2:0] loc_x, loc_y, pad_loc;
    input [47:0] brick_loc;
    input [23:0] mode_loc;
    output reg [7:0] matrix_x, matrix_y;

    reg [2:0] scan;
    wire [47:0] visible_bricks;

    assign visible_bricks = game_clk ? brick_loc : brick_loc & ~{24'b0, mode_loc}; // flashing bombs

    always @(posedge clk or negedge reset) begin
        if (!reset) scan <= 0;
        else scan <= scan + 1;
    end

    always @(*) begin
        matrix_y = 8'b10000000 >> scan;
        matrix_x = 8'b0;

        // bricks
        if (scan > 1)
            matrix_x = visible_bricks >> ((7 - scan) * 8);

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
module ball(loc_x, loc_y, paddle_loc, clk, reset, next_x, next_y, hit);

input clk, reset, hit;
input [2:0] paddle_loc;
output reg [2:0] loc_x, loc_y;
reg m_x, m_y;
output [2:0] next_x, next_y;

// without paddles or bricks
assign next_x = (loc_x == 7) ? 3'd6 : // bounce back from wall
                (loc_x == 0) ? 3'd1 :
                m_x ? loc_x + 1 : loc_x - 1;

assign next_y = (loc_y == 7) ? 3'd6 : // bounce back from ceiling
                (loc_y == 0) ? 3'd1 :
                m_y ? loc_y + 1 : loc_y - 1;

always @(posedge clk or negedge reset) begin

    // reset
    if (!reset) begin
        loc_x <= 0;
        loc_y <= 3'd4;
        m_x <= 1;
        m_y <= 0;
    end
    else begin
        m_x <= (next_x > loc_x);

        // collision
        if (hit || (next_y == 0 &&
                    next_x >= paddle_loc &&
                    next_x <= paddle_loc + 2)) begin
            m_y <= (next_y < loc_y);
        end
        else begin
            loc_x <= next_x;
            loc_y <= next_y;
            m_y <= (next_y > loc_y);
        end
    end
end
endmodule


// paddle control
// TODO: paddle collision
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

// LFSR for rand() implementation
module lfsr(out, reset, clk)

input reset, clk;
parameter [7:0] seed = 8'b00101010;
output reg [7:0] out;

always @(posedge clk or nededge reset) begin
    if (!reset) out <= seed;
    else begin
    out[0] <= out[7];
    out[1] <= out[0] ^ out[7];
    out[2] <= out[1];
    out[3] <= out[2];
    out[4] <= out[3] ^ out[7];
    out[5] <= out[4] ^ out[7];
    out[6] <= out[5] ^ out[7];
    out[7] <= out[6];
    end
end
endmodule

// brick module
module brick(mode_btn, clk, reset, brick_loc, mode_loc, ball_x, ball_y, empty);
    input mode_btn, clk, reset;
    input [2:0] ball_x, ball_y;

    reg prev_btn;
    reg [1:0] mode;
    output reg [47:0] brick_loc;
    output reg [23:0] mode_loc;
    parameter S0 = 2'b0, S1 = 2'b01, S2 = 2'b10;

    wire [5:0] index;
    assign index = (7 - ball_y) * 8 + ball_x; // where's the ball at?

    wire [7:0] random_bits;
    lfsr r1 (
        .clk(clk),
        .reset(reset),
        .out(random_bits)
    );

    output empty;
    assign empty = (brick_loc == 48'b0); // end condition

    always @(posedge clk or negedge reset) begin
        if(!reset) begin
            mode <= S0;
            prev_btn <= 0;
            brick_loc[23:0] <= {24{1'b1}};
            brick_loc[47:24] <= 0;
            mode_loc <= 0; // two modes, bombs and infection
        end

        else begin
            prev_btn <= mode_btn;
            if (mode_btn && !prev_btn) begin // mode manager
                if (mode == S2) mode <= S0;
                else mode <= mode + 1;

                brick_loc[23:0] <= {24{1'b1}};
                brick_loc[47:24] <= 0;

                if (mode == S0) // S1, just not updated yet
                    mode_loc <= (24'b1 << random_bits[2:0]) |
                                (24'b1 << (8 + random_bits[5:3])) |
                                (24'b1 << (16 + random_bits[7:5]));
                else mode_loc <= 0;
            end

            if (ball_y > 1 && brick_loc[index]) begin // classic shared behavior
                brick_loc[index] <= 0;

                if (mode == S1 && ball_y >= 5 && mode_loc[index]) begin: bomb
                    mode_loc[index] <= 0;
                    if (ball_y < 7) begin // top
                        brick_loc[index - 8] <= 0;
                        mode_loc[index - 8] <= 0;
                    end
                    if (ball_x < 7) begin // right
                        brick_loc[index + 1] <= 0;
                        mode_loc[index + 1] <= 0;
                    end
                    if (ball_x > 0) begin // left
                        brick_loc[index - 1] <= 0;
                        mode_loc[index - 1] <= 0;
                    end
                    if (ball_y > 2) begin // bottom
                        brick_loc[index + 8] <= 0;
                        if (ball_y > 5)
                            mode_loc[index + 8] <= 0;
                    end
                end
            end
            
            if (mode == S2) begin: infection
                integer row, lowest;
                reg [2:0] col;

                col = random_bits[2:0];
                lowest = -1;

                for (row = 0; row < 6; row = row + 1) begin // find lowest brick
                    if (brick_loc[row * 8 + col])
                        lowest = row * 8 + col;
                end

                if (lowest >= 0 && lowest < 40) begin
                    brick_loc[lowest + 8] <= 1; // downward
                    if (col > 0 && brick_loc[lowest - 1])
                        brick_loc[lowest + 7] <= 1; // downward left
                    if (col < 7 && brick_loc[lowest + 1])
                        brick_loc[lowest + 9] <= 1; // downward right
                end
            end
        end
    end

endmodule