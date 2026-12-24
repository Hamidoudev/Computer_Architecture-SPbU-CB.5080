module clock_core (
    input  logic       clk,
    input  logic [2:0] cmd,
    digits_if.out      bus
);
    localparam logic [2:0] C_COUNT        = 3'd0;
    localparam logic [2:0] C_RESET        = 3'd1;
    localparam logic [2:0] C_HOUR         = 3'd2;
    localparam logic [2:0] C_MIN          = 3'd3;
    localparam logic [2:0] C_ALARM_HOUR   = 3'd4;
    localparam logic [2:0] C_ALARM_MIN    = 3'd5;
    localparam logic [2:0] C_ALARM_ENABLE = 3'd6;

    clock_digits_t d;
    alarm_digits_t alarm_view;
    logic [10:0] alarm_minutes;
		logic [10:0] alarm_h10_full;
logic [10:0] alarm_h1_full;
logic [10:0] alarm_m10_full;
logic [10:0] alarm_m1_full;
    logic alarm_enabled_reg;

    assign bus.d = d;

   assign alarm_h10_full = alarm_minutes / 11'd600;
assign alarm_h1_full  = (alarm_minutes / 11'd60) % 11'd10;
assign alarm_m10_full = (alarm_minutes % 11'd60) / 11'd10;
assign alarm_m1_full  = alarm_minutes % 11'd10;

assign alarm_view.h10 = alarm_h10_full[3:0];
assign alarm_view.h1  = alarm_h1_full[3:0];
assign alarm_view.m10 = alarm_m10_full[3:0];
assign alarm_view.m1  = alarm_m1_full[3:0];

    assign bus.alarm = alarm_view;
    assign bus.alarm_enabled = alarm_enabled_reg;

    assign bus.buzzer = alarm_enabled_reg &&
                        (d.h10 == alarm_view.h10) &&
                        (d.h1  == alarm_view.h1)  &&
                        (d.m10 == alarm_view.m10) &&
                        (d.m1  == alarm_view.m1);

    bcd_if s1(), s10(), m1(), m10(), h1(), h10();

    wire inc_s1  = (cmd == C_COUNT);
    wire inc_s10 = inc_s1 & s1.y.carry;
    wire sec_wrap = (d.s10 == 4'd5) && inc_s10;

    wire inc_m1  = (cmd == C_COUNT) ?
                   (s10.y.carry | sec_wrap) : (cmd == C_MIN);
    wire inc_m10 = inc_m1 & m1.y.carry;
    wire min_wrap = (d.m10 == 4'd5) && inc_m10;

    wire inc_h1  = (cmd == C_COUNT) ?
                   (m10.y.carry | min_wrap) : (cmd == C_HOUR);
    wire inc_h10 = inc_h1 & h1.y.carry;

    assign s1.a  = {d.s1,  inc_s1};
    assign s10.a = {d.s10, inc_s10};
    assign m1.a  = {d.m1,  inc_m1};
    assign m10.a = {d.m10, inc_m10};
    assign h1.a  = {d.h1,  inc_h1};
    assign h10.a = {d.h10, inc_h10};

    assign s1.b  = '{4'd0, 1'b0};
    assign s10.b = '{4'd0, 1'b0};
    assign m1.b  = '{4'd0, 1'b0};
    assign m10.b = '{4'd0, 1'b0};
    assign h1.b  = '{4'd0, 1'b0};
    assign h10.b = '{4'd0, 1'b0};

    bcd_alu u_s1  (.bus(s1.add));
    bcd_alu u_s10 (.bus(s10.add));
    bcd_alu u_m1  (.bus(m1.add));
    bcd_alu u_m10 (.bus(m10.add));
    bcd_alu u_h1  (.bus(h1.add));
    bcd_alu u_h10 (.bus(h10.add));

    wire hour_wrap = (d.h10 == 4'd2) &&
                     (d.h1 == 4'd3) && inc_h1;

    always_ff @(posedge clk) begin
        if (cmd == C_RESET) begin
            d <= '{default: '0};
            alarm_minutes <= 11'd0;
            alarm_enabled_reg <= 1'b0;
        end else begin
            d.s1  <= inc_s1 ? s1.y.digit : d.s1;
            d.s10 <= sec_wrap ? 4'd0 :
                     (inc_s10 ? s10.y.digit : d.s10);

            d.m1  <= inc_m1 ? m1.y.digit : d.m1;
            d.m10 <= min_wrap ? 4'd0 :
                     (inc_m10 ? m10.y.digit : d.m10);

            if (hour_wrap) begin
                d.h1  <= 4'd0;
                d.h10 <= 4'd0;
            end else begin
                d.h1  <= inc_h1 ? h1.y.digit : d.h1;
                d.h10 <= inc_h10 ? h10.y.digit : d.h10;
            end

            if (cmd == C_ALARM_HOUR)
                alarm_minutes <= (alarm_minutes >= 11'd1380) ?
                                 alarm_minutes - 11'd1380 :
                                 alarm_minutes + 11'd60;
            else if (cmd == C_ALARM_MIN)
                alarm_minutes <= (alarm_minutes == 11'd1439) ?
                                 11'd0 : alarm_minutes + 11'd1;

            if (cmd == C_ALARM_ENABLE)
                alarm_enabled_reg <= ~alarm_enabled_reg;
        end
    end
endmodule
