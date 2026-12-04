`timescale 1ns / 1ps
//====================================================================
// tb_sha1_accelerator.v
// Acts as a "host": loads the 16-word padded message block through
// the register interface, triggers START, polls STATUS until READY,
// then reads back the digest and checks it against the known NIST
// test vector for SHA-1("abc").
//====================================================================

module tb_sha1_accelerator;

    reg         clk;
    reg         rst_n;
    reg         cs;
    reg         we;
    reg  [7:0]  addr;
    reg  [31:0] wdata;
    wire [31:0] rdata;

    integer i;
    reg [31:0] expected [0:4];
    reg        pass;

    // DUT
    sha1_accelerator dut (
        .clk   (clk),
        .rst_n (rst_n),
        .cs    (cs),
        .we    (we),
        .addr  (addr),
        .wdata (wdata),
        .rdata (rdata)
    );

    // 100 MHz clock
    initial clk = 0;
    always #5 clk = ~clk;

    // Simple bus-write task
    task bus_write(input [7:0] a, input [31:0] d);
        begin
            @(posedge clk);
            cs    <= 1'b1;
            we    <= 1'b1;
            addr  <= a;
            wdata <= d;
            @(posedge clk);
            cs    <= 1'b0;
            we    <= 1'b0;
        end
    endtask

    // Simple bus-read task
    task bus_read(input [7:0] a, output [31:0] d);
        begin
            @(posedge clk);
            cs   <= 1'b1;
            we   <= 1'b0;
            addr <= a;
            #1;                // allow combinational rdata to settle
            d = rdata;
            @(posedge clk);
            cs   <= 1'b0;
        end
    endtask

    reg [31:0] status;
    reg [31:0] got0, got1, got2, got3, got4;

    initial begin
        $dumpfile("sha1_accel_wave.vcd");
        $dumpvars(0, tb_sha1_accelerator);

        rst_n = 0;
        cs    = 0;
        we    = 0;
        addr  = 0;
        wdata = 0;

        repeat (5) @(posedge clk);
        rst_n = 1;
        repeat (2) @(posedge clk);

        // -------------------------------------------------------
        // Load padded message block for SHA-1("abc")
        // "abc" = 0x616263, padded with 0x80, zero-fill,
        // then 64-bit length field = 24 (0x18) in the last word.
        // -------------------------------------------------------
        bus_write(8'h10, 32'h61626380); // DATA_IN[0]
        bus_write(8'h14, 32'h00000000); // DATA_IN[1]
        bus_write(8'h18, 32'h00000000); // DATA_IN[2]
        bus_write(8'h1C, 32'h00000000); // DATA_IN[3]
        bus_write(8'h20, 32'h00000000); // DATA_IN[4]
        bus_write(8'h24, 32'h00000000); // DATA_IN[5]
        bus_write(8'h28, 32'h00000000); // DATA_IN[6]
        bus_write(8'h2C, 32'h00000000); // DATA_IN[7]
        bus_write(8'h30, 32'h00000000); // DATA_IN[8]
        bus_write(8'h34, 32'h00000000); // DATA_IN[9]
        bus_write(8'h38, 32'h00000000); // DATA_IN[10]
        bus_write(8'h3C, 32'h00000000); // DATA_IN[11]
        bus_write(8'h40, 32'h00000000); // DATA_IN[12]
        bus_write(8'h44, 32'h00000000); // DATA_IN[13]
        bus_write(8'h48, 32'h00000000); // DATA_IN[14]
        bus_write(8'h4C, 32'h00000018); // DATA_IN[15] = length = 24 bits

        // -------------------------------------------------------
        // Trigger START
        // -------------------------------------------------------
        bus_write(8'h00, 32'h00000001); // CTRL.START = 1

        // -------------------------------------------------------
        // Poll STATUS until READY (bit0) goes high
        // -------------------------------------------------------
        status = 0;
        while (status[0] == 1'b0) begin
            bus_read(8'h04, status);
        end
        $display("[%0t] Accelerator READY asserted.", $time);

        // -------------------------------------------------------
        // Read back the digest
        // -------------------------------------------------------
        bus_read(8'h50, got0);
        bus_read(8'h54, got1);
        bus_read(8'h58, got2);
        bus_read(8'h5C, got3);
        bus_read(8'h60, got4);

        // Known NIST test vector: SHA-1("abc")
        // = a9993e36 4706816a ba3e2571 7850c26c 9cd0d89d
        expected[0] = 32'ha9993e36;
        expected[1] = 32'h4706816a;
        expected[2] = 32'hba3e2571;
        expected[3] = 32'h7850c26c;
        expected[4] = 32'h9cd0d89d;

        pass = (got0 == expected[0]) && (got1 == expected[1]) &&
               (got2 == expected[2]) && (got3 == expected[3]) &&
               (got4 == expected[4]);

        $display("--------------------------------------------------");
        $display("Computed digest : %08h%08h%08h%08h%08h", got0, got1, got2, got3, got4);
        $display("Expected digest : %08h%08h%08h%08h%08h",
                   expected[0], expected[1], expected[2], expected[3], expected[4]);
        if (pass)
            $display("RESULT: PASS - digest matches NIST test vector for \"abc\"");
        else
            $display("RESULT: FAIL - digest mismatch");
        $display("--------------------------------------------------");

        $finish;
    end

endmodule
