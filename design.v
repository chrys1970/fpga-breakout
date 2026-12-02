module breakout(clk, reset, matrix_x, matrix_y, lbtn, rbtn, mode_btn, pause_btn,
                win, game_over, classic,
                bomb, infection);

    input clk, reset, lbtn, rbtn, mode_btn, pause_btn;
    output [7:0] matrix_x, matrix_y;
    output win, game_over;
    output classic, bomb, infection;
    wire [2:0] ball_x, ball_y, paddle_x;
    wire [2:0] next_x, next_y;
    wire [47:0] brick_loc;
    wire [23:0] mode_loc;
    wire [1:0] mode;
    wire game_clk, hit, empty;
    wire game_tick, paddle_tick, restart, paddle_hit;

    // LED indicators
    assign win = empty;
    assign game_over = (ball_y == 0) && !empty;
    assign classic = (mode == 2'b00);
    assign bomb = (mode == 2'b01);
    assign infection = (mode == 2'b10);

    // instantiate
    game_clock c1 (
        .clk(clk),
        .reset(reset),
        .clkout(game_clk),
        .pause_btn(pause_btn),
        .empty(empty || game_over),
        .restart(restart),
        .game_tick(game_tick),
        .paddle_tick(paddle_tick)
    );
    ball b1 (
        .clk(clk),
        .reset(reset),
        .loc_x(ball_x),
        .loc_y(ball_y),
        .paddle_loc(paddle_x),
        .next_x(next_x),
        .next_y(next_y),
        .hit(hit),
        .game_tick(game_tick),
        .restart(restart),
        .paddle_hit(paddle_hit),
        .brick_loc(brick_loc)
    );
    paddle p1 (
        .clk(clk),
        .reset(reset),
        .lbtn(lbtn),
        .rbtn(rbtn),
        .loc(paddle_x),
        .game_tick(paddle_tick),
        .restart(restart)
    );
    display d1 (
        .clk(clk),
        .reset(reset),
        .loc_x(ball_x),
        .loc_y(ball_y),
        .pad_loc(paddle_x),
        .matrix_x(matrix_x),
        .matrix_y(matrix_y),
        .brick_loc(brick_loc),
        .mode_loc(mode_loc),
        .game_clk(game_clk)
    );
    brick br1 (
        .clk(clk),
        .reset(reset),
        .mode_btn(mode_btn),
        .mode(mode),
        .ball_x(next_x),
        .ball_y(next_y),
        .brick_loc(brick_loc),
        .mode_loc(mode_loc),
        .empty(empty),
        .hit(hit),
        .game_clk(game_clk),
        .game_tick(game_tick),
        .restart(restart),
        .paddle_hit(paddle_hit)
    );

endmodule


module game_clock(clk, clkout, reset, pause_btn, empty, restart, game_tick, paddle_tick);

    input clk, reset;
    output reg clkout;

    reg [10:0] count;
    localparam [10:0] BALL_LIMIT = 11'd999;

    input pause_btn, empty, restart;
    reg paused, prev_pause;
    output game_tick, paddle_tick;

    assign game_tick = !paused && !empty && !restart && !(pause_btn && !prev_pause)
                    && !clkout && (count == BALL_LIMIT); // clock enable signal

    assign paddle_tick = !paused && !empty && !restart && !(pause_btn && !prev_pause)
                      && (count == 11'd499); // faster paddle

    always @(posedge clk or negedge reset) begin
        // physical reset
        if (!reset) begin
            count <= 0;
            clkout <= 0;
            paused <= 0;
            prev_pause <= 0;
        end
        else begin
            prev_pause <= pause_btn;

            // mode switch
            if (restart) begin
                count <= 0;
                clkout <= 0;
                paused <= 0;
            end

            else if (pause_btn && !prev_pause)
                paused <= ~paused;

            // clock div
            else if (!paused && !empty) begin
                if (count == BALL_LIMIT) begin
                    count <= 0;
                    clkout <= ~clkout;
                end
                else count <= count + 11'd1;
            end
        end
    end

endmodule


// takes location and paints onto matrix w/ row scanning
module display(loc_x, loc_y, matrix_x, matrix_y, pad_loc,
               clk, reset, brick_loc, mode_loc, game_clk);

    input clk, reset, game_clk;
    input [2:0] loc_x, loc_y, pad_loc;
    input [47:0] brick_loc;
    input [23:0] mode_loc;
    output reg [7:0] matrix_x, matrix_y;

    reg [2:0] scan;
    wire [47:0] visible_bricks;

    assign visible_bricks = game_clk ? brick_loc :
                            brick_loc & ~{24'b0, mode_loc}; // flashing bombs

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
module ball(loc_x, loc_y, paddle_loc, clk, reset, next_x, next_y, hit,
            game_tick, restart, paddle_hit, brick_loc);

    input clk, reset, hit, game_tick, restart;
    input [2:0] paddle_loc;
    input [47:0] brick_loc;
    output reg [2:0] loc_x, loc_y;
    reg m_x, m_y;
    output [2:0] next_x, next_y;
    output paddle_hit;

    // without paddles or bricks
    assign next_x = (loc_x == 7) ? 3'd6 : // bounce back from wall
                    (loc_x == 0) ? 3'd1 :
                    m_x ? loc_x + 1 : loc_x - 1;

    assign next_y = (loc_y == 7) ? 3'd6 : // bounce back from ceiling
                    (loc_y == 0) ? 3'd1 :
                    m_y ? loc_y + 1 : loc_y - 1;

    assign paddle_hit = (next_y == 0 &&
                         next_x + 4'd1 >= paddle_loc &&
                         next_x <= paddle_loc + 4'd3);

    always @(posedge clk or negedge reset) begin

        // reset or mode change
		if (!reset) begin
			loc_x <= 0;
			loc_y <= 3'd4;
			m_x <= 1;
			m_y <= 0;
		end
		else if (restart) begin
			loc_x <= 0;
			loc_y <= 3'd4;
			m_x <= 1;
			m_y <= 0;
		end
        else if (game_tick) begin
            m_x <= (next_x > loc_x);

            // collision
            if (paddle_hit) begin
                loc_x <= next_x;
                m_y <= 1;

                // different directions for different paddle loc
                if (next_x <= paddle_loc)
                    m_x <= 0;
                else if (next_x >= paddle_loc + 2)
                    m_x <= 1;
            end
            else if (hit) begin
                if (loc_y < 2 || !brick_loc[(7 - loc_y) * 8 + next_x])
                    loc_x <= next_x; // safely move horizontally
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
module paddle(lbtn, rbtn, loc, clk, reset, game_tick, restart);

    input lbtn, rbtn, clk, reset, game_tick, restart;
    output reg [2:0] loc;

    reg pend_l, pend_r; // to not miss presses

    always @(posedge clk or negedge reset) begin
		if (!reset) begin
			loc <= 3'd3;
			pend_l <= 0;
			pend_r <= 0;
		end
        else if (restart) begin
            loc <= 3'd3;
            pend_l <= 0;
            pend_r <= 0;
        end
        else if (game_tick) begin
            if ((lbtn || pend_l) && loc != 0) loc <= loc - 1;
            else if ((rbtn || pend_r) && loc != 3'd5) loc <= loc + 1;

            pend_l <= 0;
            pend_r <= 0;
        end
        else begin // remember short button presses
            if (lbtn) pend_l <= 1;
            if (rbtn) pend_r <= 1;
        end
    end

endmodule


// LFSR for rand() implementation
module lfsr(out, reset, clk);

    input reset, clk;
    parameter [7:0] seed = 8'b00101010;
    output reg [7:0] out;

    always @(posedge clk or negedge reset) begin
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
module brick(mode_btn, clk, reset, mode, brick_loc, mode_loc, ball_x, ball_y,
             empty, hit, game_clk, game_tick, restart, paddle_hit);

    input mode_btn, clk, reset;
    input game_clk, game_tick, paddle_hit;
    input [2:0] ball_x, ball_y;

    reg prev_btn;
    output restart;
    assign restart = mode_btn && !prev_btn;

    output reg [1:0] mode;
    output reg [47:0] brick_loc;
    output [23:0] mode_loc;
    reg [23:0] bomb_loc;
    parameter S0 = 2'b0, S1 = 2'b01, S2 = 2'b10;

    assign mode_loc = (mode == S1) ? bomb_loc : 24'b0;

    wire [5:0] index;
    assign index = (7 - ball_y) * 8 + ball_x; // where's the ball at?

    wire [7:0] random_bits;
    lfsr r1 (
        .clk(game_clk),
        .reset(reset),
        .out(random_bits)
    );

    output empty;
    assign empty = (brick_loc == 48'b0); // end condition

    output hit;
    assign hit = (ball_y > 1) && brick_loc[index];

    initial mode = S0;

    always @(posedge clk) begin
        if (reset && restart) begin
            if (mode == S2) mode <= S0;
            else mode <= mode + 1;
        end
    end

    always @(posedge clk or negedge reset) begin
        if (!reset) begin
            prev_btn <= 0;
            brick_loc[23:0] <= {24{1'b1}};
            brick_loc[47:24] <= 0;
            bomb_loc <= (24'b1 << 2) |
                        (24'b1 << 13) |
                        (24'b1 << 17);
        end

        // game modes
        else begin
            prev_btn <= mode_btn;

            if (restart) begin // mode manager
                brick_loc[23:0] <= {24{1'b1}};
                brick_loc[47:24] <= 0;

                if (mode == S0) // S1, just not updated yet
                    bomb_loc <= (24'b1 << random_bits[2:0]) |
                                (24'b1 << (8 + random_bits[5:3])) |
                                (24'b1 << (16 + random_bits[7:5]));
                else bomb_loc <= 0;
            end

            else if (game_tick) begin
                if (hit) begin // classic shared behavior
                    brick_loc[index] <= 0;

                    if (mode == S1 && ball_y >= 5 && mode_loc[index]) begin: bomb

                        bomb_loc[index] <= 0;

                        if (ball_y < 7) begin // top
                            brick_loc[index - 8] <= 0;
                            bomb_loc[index - 8] <= 0;
                        end

                        if (ball_x < 7) begin // right
                            brick_loc[index + 1] <= 0;
                            bomb_loc[index + 1] <= 0;
                        end

                        if (ball_x > 0) begin // left
                            brick_loc[index - 1] <= 0;
                            bomb_loc[index - 1] <= 0;
                        end

                        if (ball_y > 2) begin // bottom
                            brick_loc[index + 8] <= 0;
                            if (ball_y > 5)
                                bomb_loc[index + 8] <= 0;
                        end

                    end
                end

                if (mode == S2 && paddle_hit) begin: infection
                    integer c, row, lowest;
                    reg [2:0] col;
                    reg infected;

                    infected = 0;

                    for (c = 0; c < 8; c = c + 1) begin
                        col = random_bits[2:0] + c;
                        lowest = -1;

                        // find lowest brick
                        for (row = 0; row < 6; row = row + 1) begin
                            if (brick_loc[row * 8 + col])
                                lowest = row * 8 + col;
                        end

                        if (!infected && lowest >= 0 && lowest < 40) begin

                            // downward
                            brick_loc[lowest + 8] <= 1;

                            // downward left
                            if (col > 0 && brick_loc[lowest - 1])
                                brick_loc[lowest + 7] <= 1;

                            // downward right
                            if (col < 7 && brick_loc[lowest + 1])
                                brick_loc[lowest + 9] <= 1;

                            infected = 1;
                        end
                    end
                end
            end
        end
    end

endmodule
