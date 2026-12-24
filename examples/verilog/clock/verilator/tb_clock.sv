`timescale 1ns/1ps

module tb_clock;
    localparam logic [2:0] LC_COUNT        = 3'd0;
    localparam logic [2:0] LC_RESET        = 3'd1;
    localparam logic [2:0] LC_HOUR         = 3'd2;
    localparam logic [2:0] LC_MIN          = 3'd3;
    localparam logic [2:0] LC_ALARM_HOUR   = 3'd4;
    localparam logic [2:0] LC_ALARM_MIN    = 3'd5;
    localparam logic [2:0] LC_ALARM_ENABLE = 3'd6;

    logic clk = 1'b0;
    logic [2:0] cmd = LC_COUNT;

    digits_if digits_bus();

    clock_core dut (
        .clk(clk),
        .cmd(cmd),
        .bus(digits_bus)
    );

    seg7_if e_h10(), e_h1(), e_m10(), e_m1(), e_s10(), e_s1();

    assign e_h10.p = {digits_bus.d.h10, 1'b0};
    assign e_h1.p  = {digits_bus.d.h1,  1'b0};
    assign e_m10.p = {digits_bus.d.m10, 1'b0};
    assign e_m1.p  = {digits_bus.d.m1,  1'b0};
    assign e_s10.p = {digits_bus.d.s10, 1'b0};
    assign e_s1.p  = {digits_bus.d.s1,  1'b0};

    seg7_enc enc_h10(.bus(e_h10));
    seg7_enc enc_h1 (.bus(e_h1));
    seg7_enc enc_m10(.bus(e_m10));
    seg7_enc enc_m1 (.bus(e_m1));
    seg7_enc enc_s10(.bus(e_s10));
    seg7_enc enc_s1 (.bus(e_s1));

    int cmd_fd = 0;
    int frame_fd;
    int n;
    int plus_ret;
    int vcd_en = 0;
    string cmd_path, disp_path, line;
    string key;

    task automatic write_frame;
        begin
            $display("DEBUG DIGITS: %0d %0d %0d %0d %0d %0d", digits_bus.d.h10, digits_bus.d.h1, digits_bus.d.m10, digits_bus.d.m1, digits_bus.d.s10, digits_bus.d.s1);
            $display("DEBUG SEGMENTS: %02h %02h %02h %02h %02h %02h", e_h10.q.seg, e_h1.q.seg, e_m10.q.seg, e_m1.q.seg, e_s10.q.seg, e_s1.q.seg);
            frame_fd = $fopen(disp_path, "w");
            if (frame_fd != 0) begin
                $fdisplay(frame_fd, "S %02h %02h %02h %02h %02h %02h",
                          e_h10.q.seg, e_h1.q.seg, e_m10.q.seg,
                          e_m1.q.seg, e_s10.q.seg, e_s1.q.seg);
                $fdisplay(frame_fd, "A %0d %0d %0d %0d %0d %0d",
                          digits_bus.alarm.h10, digits_bus.alarm.h1,
                          digits_bus.alarm.m10, digits_bus.alarm.m1,
                          digits_bus.alarm_enabled, digits_bus.buzzer);
                $fclose(frame_fd);
            end
        end
    endtask

    task automatic step(input logic [2:0] op);
        begin
            cmd = op;
            $display("DEBUG STEP: operation=%0d", op);
            #1 clk = 1'b1;
            #1 clk = 1'b0;
            #1 write_frame();
            $display("DEBUG STEP: frame written");
        end
    endtask

    initial begin
        cmd_path = "cmd.fifo";
        disp_path = "disp.fifo";
        plus_ret = $value$plusargs("CMD=%s", cmd_path);
        plus_ret = $value$plusargs("DISP=%s", disp_path);

        cmd_fd = $fopen(cmd_path, "r+");
         $display("DEBUG: cmd_path=%0s", cmd_path);
         $display("DEBUG: disp_path=%0s", disp_path);
         $display("DEBUG: cmd_fd=%0d", cmd_fd);
        if (cmd_fd == 0) begin
            $display("tb: cannot open cmd FIFO");
            $finish;
        end

        plus_ret = $value$plusargs("VCD=%d", vcd_en);
        if (plus_ret != 0) begin
            $dumpfile("clock.vcd");
            $dumpvars(0, tb_clock);
        end
    end

    initial begin
        forever begin
            line = "";
            n = $fgets(line, cmd_fd);
             if (n > 0)
              $display("DEBUG: received command: %0s", line);
            if (n <= 0) begin
                #1;
            end else begin
                n = $sscanf(line, "%s", key);
                $display("DEBUG PARSE: n=%0d key=[%0s] keyhex=%h", n, key, key);
                if (n >= 1) begin
                    case (key)
                        "T": step(LC_COUNT);
                        "R": step(LC_RESET);
                        "H": step(LC_HOUR);
                        "M": step(LC_MIN);
                        "I": step(LC_ALARM_HOUR);
                        "N": step(LC_ALARM_MIN);
                        "A": step(LC_ALARM_ENABLE);
                        "Q": begin
                            $fclose(cmd_fd);
                            $finish;
                        end
                        default: $display("tb: unknown command [%0s]", key);
                    endcase
                end
            end
        end
    end
endmodule
