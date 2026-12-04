//====================================================================
// sha1_accelerator.v
// Memory-mapped wrapper around sha1_core, turning the bare hash
// function into a host-accessible accelerator IP block.
//
// Register Map (byte addressed):
//   0x00  CTRL         [W]  bit0 = START (self-clearing pulse)
//   0x04  STATUS       [R]  bit0 = READY (1 = digest valid)
//   0x10  DATA_IN[0]   [W]  block_data[511:480]  (MS word)
//   0x14  DATA_IN[1]   [W]  block_data[479:448]
//   0x18  DATA_IN[2]   [W]  block_data[447:416]
//   0x1C  DATA_IN[3]   [W]  block_data[415:384]
//   0x20  DATA_IN[4]   [W]  block_data[383:352]
//   0x24  DATA_IN[5]   [W]  block_data[351:320]
//   0x28  DATA_IN[6]   [W]  block_data[319:288]
//   0x2C  DATA_IN[7]   [W]  block_data[287:256]
//   0x30  DATA_IN[8]   [W]  block_data[255:224]
//   0x34  DATA_IN[9]   [W]  block_data[223:192]
//   0x38  DATA_IN[10]  [W]  block_data[191:160]
//   0x3C  DATA_IN[11]  [W]  block_data[159:128]
//   0x40  DATA_IN[12]  [W]  block_data[127:96]
//   0x44  DATA_IN[13]  [W]  block_data[95:64]
//   0x48  DATA_IN[14]  [W]  block_data[63:32]
//   0x4C  DATA_IN[15]  [W]  block_data[31:0]    (LS word, message length)
//   0x50  DIGEST_OUT[0][R]  digest[159:128]  (h0)
//   0x54  DIGEST_OUT[1][R]  digest[127:96]   (h1)
//   0x58  DIGEST_OUT[2][R]  digest[95:64]    (h2)
//   0x5C  DIGEST_OUT[3][R]  digest[63:32]    (h3)
//   0x60  DIGEST_OUT[4][R]  digest[31:0]     (h4)
//====================================================================

module sha1_accelerator (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        cs,     // chip select - this transaction targets us
    input  wire        we,     // 1 = write, 0 = read
    input  wire [7:0]  addr,   // byte address (word aligned, use bits [7:2])
    input  wire [31:0] wdata,  // write data
    output reg  [31:0] rdata   // read data (valid same cycle for this simple bus)
);

    // ---------------------------------------------------------------
    // Internal storage
    // ---------------------------------------------------------------
    reg  [31:0] data_in [0:15];  // holds the 16 words of the message block
    reg         start_pulse;     // 1-cycle pulse fed to the core
    wire        core_ready;
    wire [159:0] core_digest;
    wire [511:0] block_data;
    integer     j;               // loop variable (declared here for Verilog-2005 compat)

    // Pack the 16 stored words into the 512-bit block expected by the core
    assign block_data = { data_in[0],  data_in[1],  data_in[2],  data_in[3],
                          data_in[4],  data_in[5],  data_in[6],  data_in[7],
                          data_in[8],  data_in[9],  data_in[10], data_in[11],
                          data_in[12], data_in[13], data_in[14], data_in[15] };

    // ---------------------------------------------------------------
    // Instantiate the SHA-1 compute core
    // ---------------------------------------------------------------
    sha1_core u_core (
        .clk        (clk),
        .rst_n      (rst_n),
        .start      (start_pulse),
        .block_data (block_data),
        .ready      (core_ready),
        .digest     (core_digest)
    );

    // ---------------------------------------------------------------
    // Register interface: writes
    // ---------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            start_pulse <= 1'b0;
            for (j = 0; j < 16; j = j + 1) data_in[j] <= 32'd0;
        end else begin
            // start is a one-shot pulse: default low unless CTRL is written this cycle
            start_pulse <= 1'b0;

            if (cs && we) begin
                case (addr[7:2]) // word-aligned index
                    6'h00: start_pulse <= wdata[0];        // 0x00 CTRL
                    6'h04: data_in[0]  <= wdata;            // 0x10
                    6'h05: data_in[1]  <= wdata;            // 0x14
                    6'h06: data_in[2]  <= wdata;            // 0x18
                    6'h07: data_in[3]  <= wdata;            // 0x1C
                    6'h08: data_in[4]  <= wdata;            // 0x20
                    6'h09: data_in[5]  <= wdata;            // 0x24
                    6'h0A: data_in[6]  <= wdata;            // 0x28
                    6'h0B: data_in[7]  <= wdata;            // 0x2C
                    6'h0C: data_in[8]  <= wdata;            // 0x30
                    6'h0D: data_in[9]  <= wdata;            // 0x34
                    6'h0E: data_in[10] <= wdata;            // 0x38
                    6'h0F: data_in[11] <= wdata;            // 0x3C
                    6'h10: data_in[12] <= wdata;            // 0x40
                    6'h11: data_in[13] <= wdata;            // 0x44
                    6'h12: data_in[14] <= wdata;            // 0x48
                    6'h13: data_in[15] <= wdata;            // 0x4C
                    default: ; // STATUS/DIGEST registers are read-only, ignore writes
                endcase
            end
        end
    end

    // ---------------------------------------------------------------
    // Register interface: reads (combinational, simple synchronous bus)
    // ---------------------------------------------------------------
    always @(*) begin
        rdata = 32'd0;
        if (cs && !we) begin
            case (addr[7:2])
                6'h01:   rdata = {31'd0, core_ready};       // 0x04 STATUS
                6'h14:   rdata = core_digest[159:128];      // 0x50 DIGEST_OUT[0]
                6'h15:   rdata = core_digest[127:96];       // 0x54 DIGEST_OUT[1]
                6'h16:   rdata = core_digest[95:64];        // 0x58 DIGEST_OUT[2]
                6'h17:   rdata = core_digest[63:32];        // 0x5C DIGEST_OUT[3]
                6'h18:   rdata = core_digest[31:0];         // 0x60 DIGEST_OUT[4]
                default: rdata = 32'd0;
            endcase
        end
    end

endmodule
