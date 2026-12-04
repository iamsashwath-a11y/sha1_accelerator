`timescale 1ns / 1ps
//====================================================================
// tb_sha1_core.v
// Drives sha1_core directly at its own ports (start, block_data, ready,
// digest) with no register interface in between. Verifies the raw
// compute engine against the NIST reference test vector for
// SHA-1("abc"), independent of the accelerator wrapper.
//====================================================================

module tb_sha1_core;

    reg         clk;
    reg         rst_n;
    reg         start;
    reg [511:0] block_data;
    wire        ready;
    wire [159:0] digest;

    reg [159:0] expected;
    reg         pass;

    // DUT: the bare compression core
    sha1_core dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .start      (start),
        .block_data (block_data),
        .ready      (ready),
        .digest     (digest)
    );

    // 100 MHz clock
    initial clk = 0;
    always #5 clk = ~clk;

    initial begin
        $dumpfile("sha1_core_wave.vcd");
        $dumpvars(0, tb_sha1_core);

        rst_n      = 0;
        start      = 0;
        block_data = 512'd0;

        repeat (5) @(posedge clk);
        rst_n = 1;
        repeat (2) @(posedge clk);

        // -------------------------------------------------------
        // Padded message block for SHA-1("abc")
        // "abc" = 0x616263, padded with 0x80, zero-fill,
        // then 64-bit length field = 24 (0x18) in the last word.
        // Loaded as a single 512-bit bus, exactly as sha1_core
        // expects it (no register interface involved here).
        // -------------------------------------------------------
        block_data = {
            32'h61626380, // w[0]
            32'h00000000, // w[1]
            32'h00000000, // w[2]
            32'h00000000, // w[3]
            32'h00000000, // w[4]
            32'h00000000, // w[5]
            32'h00000000, // w[6]
            32'h00000000, // w[7]
            32'h00000000, // w[8]
            32'h00000000, // w[9]
            32'h00000000, // w[10]
            32'h00000000, // w[11]
            32'h00000000, // w[12]
            32'h00000000, // w[13]
            32'h00000000, // w[14]
            32'h00000018  // w[15] = length = 24 bits
        };

        // Pulse start for one cycle
        @(posedge clk);
        start = 1;
        @(posedge clk);
        start = 0;

        // Wait for the core to assert ready
        wait (ready == 1'b1);
        $display("[%0t] Core READY asserted.", $time);

        // Known NIST test vector: SHA-1("abc")
        // = a9993e36 4706816a ba3e2571 7850c26c 9cd0d89d
        expected = 160'ha9993e364706816aba3e25717850c26c9cd0d89d;
        pass = (digest == expected);

        $display("--------------------------------------------------");
        $display("Computed digest : %040h", digest);
        $display("Expected digest : %040h", expected);
        if (pass)
            $display("RESULT: PASS - digest matches NIST test vector for \"abc\"");
        else
            $display("RESULT: FAIL - digest mismatch");
        $display("--------------------------------------------------");

        @(posedge clk);
        $finish;
    end

endmodule
