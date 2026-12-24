`timescale 1ns/1ps

module tb_alarm_direct;

    localparam logic [2:0] LC_COUNT        = 3'd0;
    localparam logic [2:0] LC_RESET        = 3'd1;
    localparam logic [2:0] LC_ALARM_MIN    = 3'd5;
    localparam logic [2:0] LC_ALARM_ENABLE = 3'd6;

    logic clk = 0;
    logic [2:0] cmd = LC_COUNT;

    digits_if bus();

    clock_core dut (
        .clk(clk),
        .cmd(cmd),
        .bus(bus)
    );

    task automatic pulse(input logic [2:0] op);
        begin
            cmd = op;
            #5 clk = 1;
            #5 clk = 0;
            #1;
        end
    endtask

    integer i;

    initial begin
        $display("TEST 1: Reset");
        pulse(LC_RESET);

        if (bus.alarm_enabled !== 0)
            $fatal(1, "Alarm should be disabled after reset");

        $display("TEST 2: Set alarm to 00:01");
        pulse(LC_ALARM_MIN);

        if (bus.alarm.h10 != 0 || bus.alarm.h1 != 0 ||
            bus.alarm.m10 != 0 || bus.alarm.m1 != 1)
            $fatal(1, "Incorrect alarm time");

        $display("TEST 3: Enable alarm");
        pulse(LC_ALARM_ENABLE);

        if (bus.alarm_enabled !== 1)
            $fatal(1, "Alarm was not enabled");

        $display("TEST 4: Advance clock by 60 seconds");
        for (i = 0; i < 60; i = i + 1)
            pulse(LC_COUNT);

        if (bus.d.h10 != 0 || bus.d.h1 != 0 ||
            bus.d.m10 != 0 || bus.d.m1 != 1)
            $fatal(1, "Clock did not reach 00:01");

        if (bus.buzzer !== 1)
            $fatal(1, "Buzzer should be active at 00:01");

        $display("TEST 5: Disable alarm");
        pulse(LC_ALARM_ENABLE);

        if (bus.alarm_enabled !== 0 || bus.buzzer !== 0)
            $fatal(1, "Alarm disable failed");

        $display("SUCCESS: All alarm tests passed");
        $finish;
    end

endmodule
