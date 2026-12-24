module clock_core (
    input  logic         clk,
    input  logic [2:0]   cmd,
    output clock_digits_t digits,
    output alarm_digits_t alarm,
    output logic         alarm_enabled,
    output logic         buzzer
);
    localparam logic [2:0] C_COUNT        = 3'd0;
    localparam logic [2:0] C_RESET        = 3'd1;
    localparam logic [2:0] C_HOUR         = 3'd2;
    localparam logic [2:0] C_MIN          = 3'd3;
    localparam logic [2:0] C_ALARM_HOUR   = 3'd4;
    localparam logic [2:0] C_ALARM_MIN    = 3'd5;
    localparam logic [2:0] C_ALARM_ENABLE = 3'd6;

    clock_digits_t d;
    logic [10:0] alarm_minutes;
    alarm_digits_t alarm_view;

    assign digits = d;
    assign alarm = alarm_view;

    // Conversion du compteur de minutes en HH:MM.
    assign alarm_view.h10 = alarm_minutes / 11'd600;
    assign alarm_view.h1  = (alarm_minutes / 11'd60) % 11'd10;
    assign alarm_view.m10 = (alarm_minutes % 11'd60) / 11'd10;
    assign alarm_view.m1  = alarm_minutes % 11'd10;

    assign buzzer = alarm_enabled &&
                    (d.h10 == alarm_view.h10) &&
                    (d.h1  == alarm_view.h1)  &&
                    (d.m10 == alarm_view.m10) &&
                    (d.m1  == alarm_view.m1);

    bcd_with_carry a_s1,  b_s1,  q_s1;
    bcd_with_carry a_s10, b_s10, q_s10;
    bcd_with_carry a_m1,  b_m1,  q_m1;
    bcd_with_carry a_m10, b_m10, q_m10;
    bcd_with_carry a_h1,  b_h1,  q_h1;
    bcd_with_carry a_h10, b_h10, q_h10;

    wire inc_s1  = (cmd == C_COUNT);
    wire inc_s10 = inc_s1 & q_s1.carry;
    wire sec_wrap = (d.s10 == 4'd5) && inc_s10;

    wire inc_m1  = (cmd == C_COUNT) ?
                   (q_s10.carry | sec_wrap) : (cmd == C_MIN);
    wire inc_m10 = inc_m1 & q_m1.carry;
    wire min_wrap = (d.m10 == 4'd5) && inc_m10;

    wire inc_h1  = (cmd == C_COUNT) ?
                   (q_m10.carry | min_wrap) : (cmd == C_HOUR);
    wire inc_h10 = inc_h1 & q_h1.carry;

    assign a_s1  = {d.s1,  inc_s1};
    assign a_s10 = {d.s10, inc_s10};
    assign a_m1  = {d.m1,  inc_m1};
    assign a_m10 = {d.m10, inc_m10};
    assign a_h1  = {d.h1,  inc_h1};
    assign a_h10 = {d.h10, inc_h10};

    assign b_s1  = {4'd0, 1'b0};
    assign b_s10 = {4'd0, 1'b0};
    assign b_m1  = {4'd0, 1'b0};
    assign b_m10 = {4'd0, 1'b0};
    assign b_h1  = {4'd0, 1'b0};
    assign b_h10 = {4'd0, 1'b0};

    bcd_alu u_s1  (.a(a_s1),  .b(b_s1),  .y(q_s1));
    bcd_alu u_s10 (.a(a_s10), .b(b_s10), .y(q_s10));
    bcd_alu u_m1  (.a(a_m1),  .b(b_m1),  .y(q_m1));
    bcd_alu u_m10 (.a(a_m10), .b(b_m10), .y(q_m10));
    bcd_alu u_h1  (.a(a_h1),  .b(b_h1),  .y(q_h1));
    bcd_alu u_h10 (.a(a_h10), .b(b_h10), .y(q_h10));

    wire hour_wrap = (d.h10 == 4'd2) &&
                     (d.h1 == 4'd3) && inc_h1;

    always @(posedge clk) begin
        if (cmd == C_RESET) begin
            d <= {6{4'd0}};
            alarm_minutes <= 11'd0;
            alarm_enabled <= 1'b0;
        end else begin
            d.s1  <= inc_s1 ? q_s1.digit : d.s1;
            d.s10 <= sec_wrap ? 4'd0 :
                     (inc_s10 ? q_s10.digit : d.s10);

            d.m1  <= inc_m1 ? q_m1.digit : d.m1;
            d.m10 <= min_wrap ? 4'd0 :
                     (inc_m10 ? q_m10.digit : d.m10);

            if (hour_wrap) begin
                d.h1  <= 4'd0;
                d.h10 <= 4'd0;
            end else begin
                d.h1  <= inc_h1 ? q_h1.digit : d.h1;
                d.h10 <= inc_h10 ? q_h10.digit : d.h10;
            end

            if (cmd == C_ALARM_HOUR)
                alarm_minutes <= (alarm_minutes >= 11'd1380) ?
                                 alarm_minutes - 11'd1380 :
                                 alarm_minutes + 11'd60;
            else if (cmd == C_ALARM_MIN)
                alarm_minutes <= (alarm_minutes == 11'd1439) ?
                                 11'd0 : alarm_minutes + 11'd1;

            if (cmd == C_ALARM_ENABLE)
                alarm_enabled <= ~alarm_enabled;
        end
    end
endmodule
