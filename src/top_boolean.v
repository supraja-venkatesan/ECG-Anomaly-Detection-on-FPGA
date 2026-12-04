module top_boolean(
    input  wire clk,
    input  wire [15:0] sw,
    input  wire [3:0]  btn,
    output reg  [15:0] led
);

    // RESET (BTN3)
    wire rst = btn[3];

    // CONSTANTS
    wire [31:0] mu_RR     = 32'h443D21DE;
    wire [31:0] mu_QRS    = 32'h4267A920;
    wire [31:0] threshold = 32'h40000000;

    // BTN0 Rising Edge
    reg btn0_d = 0;
    always @(posedge clk)
        btn0_d <= btn[0];

    wire btn0_rise = btn[0] & ~btn0_d;

    // RUN FLAG
    reg run = 0;
    reg finished = 0;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            run      <= 0;
            finished <= 0;
        end
        else if (btn0_rise && !finished)
            run <= 1;
        else if (finished)
            run <= 0;
    end

    
    parameter DELAY = 32'd10_000_000;

    reg [31:0] auto_cnt = 0;
    reg tick = 0;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            auto_cnt <= 0;
            tick     <= 0;
        end
        else if (run) begin
            if (auto_cnt >= DELAY) begin
                auto_cnt <= 0;
                tick     <= 1;
            end
            else begin
                auto_cnt <= auto_cnt + 1;
                tick     <= 0;
            end
        end
        else begin
            auto_cnt <= 0;
            tick     <= 0;
        end
    end

    // SAMPLE INDEX (0 → 17, NO LOOP)
    reg [4:0] sample_idx = 0;

    always @(posedge clk or posedge rst) begin
        if (rst)
            sample_idx <= 0;
        else if (tick && run) begin
            if (sample_idx == 5'd17) begin
                sample_idx <= sample_idx;  // stay here
                finished   <= 1;           // stop system
            end
            else
                sample_idx <= sample_idx + 1;
        end
    end

    // START_VALID
    reg start_valid = 0;
    always @(posedge clk)
        start_valid <= tick & run;

    // SAMPLE SELECTION
    reg [31:0] RR_in, QRS_in;

    always @(*) begin
        case (sample_idx)

            5'd0:  begin RR_in = 32'h44405C71; QRS_in = 32'h42CD8E39; end
            5'd1:  begin RR_in = 32'h445C238E; QRS_in = 32'h42055555; end
            5'd2:  begin RR_in = 32'h4406E38E; QRS_in = 32'h41DE38E4; end
            5'd3:  begin RR_in = 32'h44604E39; QRS_in = 32'h42C271C7; end
            5'd4:  begin RR_in = 32'h44696666; QRS_in = 32'h41DE38E4; end
            5'd5:  begin RR_in = 32'h445E38E4; QRS_in = 32'h41F47AE1; end
            5'd6:  begin RR_in = 32'h44604E39; QRS_in = 32'h42C271C7; end
            5'd7:  begin RR_in = 32'h4406E38E; QRS_in = 32'h41F47AE1; end
            5'd8:  begin RR_in = 32'h449A8000; QRS_in = 32'h42055555; end
            5'd9:  begin RR_in = 32'h446C71C7; QRS_in = 32'h42055555; end
            5'd10: begin RR_in = 32'h445C238E; QRS_in = 32'h42055555; end
            5'd11: begin RR_in = 32'h44574E39; QRS_in = 32'h42055555; end
            5'd12: begin RR_in = 32'h4467C71C; QRS_in = 32'h42CD8E39; end
            5'd13: begin RR_in = 32'h4404B1C7; QRS_in = 32'h42055555; end
            5'd14: begin RR_in = 32'h449F8E39; QRS_in = 32'h41F44444; end
            5'd15: begin RR_in = 32'h44674000; QRS_in = 32'h41F44444; end
            5'd16: begin RR_in = 32'h44598E39; QRS_in = 32'h41F44444; end
            5'd17: begin RR_in = 32'h44656666; QRS_in = 32'h41F44444; end

            default: begin
                RR_in  = 32'h443D21DE;
                QRS_in = 32'h4267A920;
            end
        endcase
    end

    // DUT
    wire [7:0]  is_anomaly_raw;
    wire        anomaly_raw;
    wire [31:0] D2_debug_raw;

    correctmahala_design_wrapper dut (
        .clk_in1_0   (clk),
        .start_valid (start_valid),
        .RR_in       (RR_in),
        .QRS_in      (QRS_in),
        .mu_RR       (mu_RR),
        .mu_QRS      (mu_QRS),
        .threshold   (threshold),
        .is_anomaly  (is_anomaly_raw),
        .anomaly     (anomaly_raw),
        .D2_debug    (D2_debug_raw)
    );

    // HOLD RESULT
    reg [7:0]  is_anomaly_hold = 0;
    reg        anomaly_hold    = 0;
    reg [31:0] D2_hold         = 0;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            is_anomaly_hold <= 0;
            anomaly_hold    <= 0;
            D2_hold         <= 0;
        end
        else if (anomaly_raw) begin
            is_anomaly_hold <= is_anomaly_raw;
            anomaly_hold    <= is_anomaly_raw[0];
            D2_hold         <= D2_debug_raw;
        end
    end

    // LED MAP
    always @(*) begin
        led        = 16'b0;
        led[0]     = anomaly_hold;
        led[8:1]   = is_anomaly_hold;
        led[15:9]  = D2_hold[6:0];
    end

endmodule