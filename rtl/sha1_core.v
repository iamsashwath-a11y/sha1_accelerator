module sha1_core (
    input  wire         clk,        // 100MHz System Clock
    input  wire         rst_n,      // Active-low asynchronous reset
    input  wire         start,      // Handshake trigger input
    input  wire [511:0] block_data, // 512-bit padded data block input bus
    output reg          ready,      // Active-high execution complete flag
    output wire [159:0] digest      // 160-bit final computed hash output bus
);

    // --- Finite State Machine (FSM) States ---
    localparam STATE_IDLE     = 2'b00;
    localparam STATE_COMPRESS = 2'b01;
    localparam STATE_UPDATE   = 2'b10;
    localparam STATE_DONE     = 2'b11;

    reg [1:0] state;
    reg [6:0] round_cnt; // Tracks compression rounds (0 to 79)

    // --- SHA-1 Core Accumulator Registers ---
    reg [31:0] h0, h1, h2, h3, h4;

    // --- Working Mix Registers ---
    reg [31:0] a, b, c, d, e;

    // --- Message Schedule Shift-Register Array (16 Words) ---
    reg [31:0] w [0:15];

    // --- Combinational Mixer Variables ---
    reg [31:0] f;
    reg [31:0] k;

    // Core structural wires
    wire [31:0] w_current;
    wire [31:0] w_expanded;

    // Circular bit rotation combinations
    wire [31:0] a_rot5  = {a[26:0], a[31:27]};
    wire [31:0] b_rot30 = {b[1:0], b[31:2]};

    // --- SHA-1 Step Combinational Functions ---
    always @(*) begin
        if (round_cnt <= 19) begin
            f = (b & c) | (~b & d);
            k = 32'h5A827999;
        end else if (round_cnt <= 39) begin
            f = b ^ c ^ d;
            k = 32'h6ED9EBA1;
        end else if (round_cnt <= 59) begin
            f = (b & c) | (b & d) | (c & d);
            k = 32'h8F1BBCDC;
        end else begin
            f = b ^ c ^ d;
            k = 32'hCA62C1D6;
        end
    end

    // --- Message Schedule Logic ---
    assign w_current = w[0];

    wire [31:0] w_xor = w[13] ^ w[8] ^ w[2] ^ w[0];
    assign w_expanded = {w_xor[30:0], w_xor[31]}; // Left rotate by 1 bit

    integer i;

    // --- Sequential FSM Core Logic ---
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= STATE_IDLE;
            round_cnt <= 0;
            ready     <= 0;

            h0        <= 32'h67452301;
            h1        <= 32'hEFCDAB89;
            h2        <= 32'h98BADCFE;
            h3        <= 32'h10325476;
            h4        <= 32'hC3D2E1F0;

            a <= 0; b <= 0; c <= 0; d <= 0; e <= 0;
            for (i = 0; i < 16; i = i + 1) w[i] <= 0;
        end else begin
            case (state)

                STATE_IDLE: begin
                    ready     <= 0;
                    round_cnt <= 0;

                    if (start) begin
                        w[0]  <= block_data[511:480];
                        w[1]  <= block_data[479:448];
                        w[2]  <= block_data[447:416];
                        w[3]  <= block_data[415:384];
                        w[4]  <= block_data[383:352];
                        w[5]  <= block_data[351:320];
                        w[6]  <= block_data[319:288];
                        w[7]  <= block_data[287:256];
                        w[8]  <= block_data[255:224];
                        w[9]  <= block_data[223:192];
                        w[10] <= block_data[191:160];
                        w[11] <= block_data[159:128];
                        w[12] <= block_data[127:96];
                        w[13] <= block_data[95:64];
                        w[14] <= block_data[63:32];
                        w[15] <= block_data[31:0];

                        a <= h0;
                        b <= h1;
                        c <= h2;
                        d <= h3;
                        e <= h4;

                        state <= STATE_COMPRESS;
                    end
                end

                STATE_COMPRESS: begin
                    a <= a_rot5 + f + e + w_current + k;
                    b <= a;
                    c <= b_rot30;
                    d <= c;
                    e <= d;

                    for (i = 0; i < 15; i = i + 1) begin
                        w[i] <= w[i+1];
                    end
                    w[15] <= w_expanded;

                    if (round_cnt == 79) begin
                        state <= STATE_UPDATE;
                    end else begin
                        round_cnt <= round_cnt + 1;
                    end
                end

                STATE_UPDATE: begin
                    h0 <= h0 + a;
                    h1 <= h1 + b;
                    h2 <= h2 + c;
                    h3 <= h3 + d;
                    h4 <= h4 + e;

                    state <= STATE_DONE;
                end

                STATE_DONE: begin
                    ready <= 1;
                    state <= STATE_IDLE;
                end

                default: state <= STATE_IDLE;
            endcase
        end
    end

    assign digest = {h0, h1, h2, h3, h4};

endmodule