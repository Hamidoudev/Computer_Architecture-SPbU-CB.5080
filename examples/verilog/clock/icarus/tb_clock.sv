`timescale 1ns/1ps

module tb_clock;
    localparam [2:0] LC_COUNT        = 3'd0;
    localparam [2:0] LC_RESET        = 3'd1;
    localparam [2:0] LC_HOUR         = 3'd2;
    localparam [2:0] LC_MIN          = 3'd3;
    localparam [2:0] LC_ALARM_HOUR   = 3'd4;
    localparam [2:0] LC_ALARM_MIN    = 3'd5;
    localparam [2:0] LC_ALARM_ENABLE = 3'd6;

    reg clk = 1'b0;
    reg [2:0] cmd = LC_COUNT;

    clock_digits_t digits;
    alarm_digits_t alarm;
    logic alarm_enabled;
    logic buzzer;

    seg7_in_t si_h10, si_h1, si_m10, si_m1, si_s10, si_s1;
    seg7_out_t so_h10, so_h1, so_m10, so_m1, so_s10, so_s1;

    assign si_h10 = {digits.h10, 1'b0};
    assign si_h1  = {digits.h1,  1'b0};
    assign si_m10 = {digits.m10, 1'b0};
    assign si_m1  = {digits.m1,  1'b0};
    assign si_s10 = {digits.s10, 1'b0};
    assign si_s1  = {digits.s1,  1'b0};

    seg7_enc e_h10 (.p(si_h10), .q(so_h10));
    seg7_enc e_h1  (.p(si_h1),  .q(so_h1));
    seg7_enc e_m10 (.p(si_m10), .q(so_m10));
    seg7_enc e_m1  (.p(si_m1),  .q(so_m1));
    seg7_enc e_s10 (.p(si_s10), .q(so_s10));
    seg7_enc e_s1  (.p(si_s1),  .q(so_s1));

    clock_core dut (
        .clk(clk),
        .cmd(cmd),
        .digits(digits),
        .alarm(alarm),
        .alarm_enabled(alarm_enabled),
        .buzzer(buzzer)
    );

    integer cmd_fd = 0;
    integer frame_fd;
    integer n;
    integer plus_ret;
    integer vcd_en = 0;
    reg [2047:0] cmd_path, disp_path, line;
    reg [63:0] key;

    task write_frame;
        begin
            frame_fd = $fopen(disp_path, "w");
            if (frame_fd != 0) begin
                $fdisplay(frame_fd, "S %02h %02h %02h %02h %02h %02h",
                          so_h10.seg, so_h1.seg, so_m10.seg,
                          so_m1.seg, so_s10.seg, so_s1.seg);
                $fdisplay(frame_fd, "A %0d %0d %0d %0d %0d %0d",
                          alarm.h10, alarm.h1, alarm.m10, alarm.m1,
                          alarm_enabled, buzzer);
                $fclose(frame_fd);
            end
        end
    endtask

    task step(input [2:0] op);
        begin
            cmd = op;
            #1 clk = 1'b1;
            #1 clk = 1'b0;
            #1 write_frame();
        end
    endtask

    initial begin
        cmd_path = "cmd.fifo";
        disp_path = "disp.fifo";
        plus_ret = $value$plusargs("CMD=%s", cmd_path);
        plus_ret = $value$plusargs("DISP=%s", disp_path);

        cmd_fd = $fopen(cmd_path, "r+");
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
            line = "                                                        ";
            n = $fgets(line, cmd_fd);
            if (n <= 0) begin
                #1;
            end else begin
                n = $sscanf(line, "%s", key);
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
