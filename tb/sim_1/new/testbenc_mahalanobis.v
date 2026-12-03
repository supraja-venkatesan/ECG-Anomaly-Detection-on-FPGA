`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
// Testbench for correctmahala_design_wrapper
//
// - Prints D² (hex and decimal) for each sample
// - Shows anomaly flag
// - Converts 32-bit IEEE-754 properly in decimal manually
//////////////////////////////////////////////////////////////////////////////////

module testbench_mahalanobis;

    // --------------------------------------------------
    // Clock
    // --------------------------------------------------
    reg clk = 0;
    always #5 clk = ~clk; // 100 MHz

    // --------------------------------------------------
    // DUT Inputs
    // --------------------------------------------------
    reg        start_valid;
    reg [31:0] RR_in;
    reg [31:0] QRS_in;
    reg [31:0] mu_RR;
    reg [31:0] mu_QRS;
    reg [31:0] threshold;

    // --------------------------------------------------
    // DUT Outputs
    // --------------------------------------------------
    wire [7:0] is_anomaly;
    wire       anomaly;
    wire [31:0] D2_debug;

    // --------------------------------------------------
    // File I/O
    // --------------------------------------------------
    integer fd;
    integer r;
    integer count;
    real    rr_val;
    real    qrs_val;
    real    D2_real;

    // --------------------------------------------------
    // Helper function: convert 32-bit IEEE float to real
    // --------------------------------------------------
    function real fp32_to_real;
        input [31:0] f;
        real mant;
        integer exp;
        integer sign;
        begin
            sign = f[31] ? -1 : 1;
            exp  = f[30:23] - 127; // exponent bias
            mant = 1.0 + (f[22:0] / (2.0**23));
            fp32_to_real = sign * mant * (2.0 ** exp);
        end
    endfunction

    // --------------------------------------------------
    // DUT instantiation
    // --------------------------------------------------
    correctmahala_design_wrapper uut (
        .clk_in1_0 (clk),
        .start_valid(start_valid),
        .RR_in      (RR_in),
        .QRS_in     (QRS_in),
        .mu_RR      (mu_RR),
        .mu_QRS     (mu_QRS),
        .threshold  (threshold),
        .is_anomaly (is_anomaly),
        .anomaly    (anomaly),
        .D2_debug   (D2_debug)
    );

    // --------------------------------------------------
    // Test sequence
    // --------------------------------------------------
    initial begin
        // ------------------------------
        // Constants (IEEE-754)
        // ------------------------------
        mu_RR     = 32'h443D21DE; // 756.52919588
        mu_QRS    = 32'h4267A920; // 57.9151597
        threshold = 32'h41680000; // (D² threshold)

        // ------------------------------
        // Open file
        // ------------------------------
        fd = $fopen("C:/Temp/ecg_vectors_small.txt", "r");
        if (fd == 0) begin
            $display("ERROR: Could not open ECG file.");
            $stop;
        end
        $display("SUCCESS: File opened.");

        // ------------------------------
        // Init
        // ------------------------------
        RR_in = 0; QRS_in = 0; start_valid = 0; count = 0;
        #20;

        // ------------------------------
        // Main loop
        // ------------------------------
        while (!$feof(fd)) begin
            r = $fscanf(fd, "%f %f\n", rr_val, qrs_val);
            if (r == 2) begin
                count = count + 1;

                // Convert 64-bit real to 32-bit IEEE float (simple truncation)
                RR_in  = $realtobits(rr_val) >> 32;
                QRS_in = $realtobits(qrs_val) >> 32;

                $display("\nSample %0d: RR=%f, QRS=%f", count, rr_val, qrs_val);

                // Start pulse
                @(posedge clk);
                start_valid = 1;
                @(posedge clk);
                start_valid = 0;

                // Wait pipeline
                #5000;

                // Convert 32-bit FP to real for display
                D2_real = fp32_to_real(D2_debug);

                // Display
                $display("   D^2 (hex) = %h", D2_debug);
                $display("   D^2 (dec) = %f", D2_real);

                if (is_anomaly == 8'h01)
                    $display("   --> ANOMALY    (is_anomaly=%b)", is_anomaly);
                else if (is_anomaly == 8'h00)
                    $display("   --> NORMAL    (is_anomaly=%b)", is_anomaly);
                else
                    $display("   --> UNKNOWN    (is_anomaly=%b)", is_anomaly);

                @(posedge clk);
            end
        end

        $fclose(fd);
        $display("INFO: Simulation complete. %0d samples processed.", count);
        $stop;
    end

endmodule

