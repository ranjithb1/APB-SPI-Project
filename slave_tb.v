
`timescale 1ns/1ps

module tb_spi_slave_control;

reg         PCLK;
reg         PRESETn;
reg         mstr;
reg         spiswai;
reg  [1:0]  spi_mode;
reg         send_data;
reg  [11:0] BaudRateDivisor;

wire        receive_data;
wire        tip;
wire        ss;

integer low_cycles;
integer timeout_count;
integer test_number;

reg completed;

// DUT INSTANTIATION
spi_slave_control_top dut (
    .PCLK(PCLK),
    .PRESETn(PRESETn),
    .mstr(mstr),
    .spiswai(spiswai),
    .spi_mode(spi_mode),
    .send_data(send_data),
    .BaudRateDivisor(BaudRateDivisor),
    .receive_data(receive_data),
    .tip(tip),
    .ss(ss)
);

// CLOCK GENERATION
initial begin
    PCLK = 1'b0;
    forever #5 PCLK = ~PCLK;
end

// WAVEFORM DUMP
initial begin
    $dumpfile("spi_slave_control.vcd");
    $dumpvars(0, tb_spi_slave_control);
end

// MONITOR IMPORTANT SIGNALS
initial begin
    $monitor(
    "TIME=%0t | RESET=%b | MODE=%b | MSTR=%b | WAIT=%b | SEND=%b | DIV=%d | TARGET=%d | COUNT=%d | CTRL=%b | VALID=%b | ACTIVE=%b | TERMINAL=%b | RCV=%b | SS_DFF=%b | RECEIVE_DFF=%b | SS=%b | TIP=%b | RECEIVE=%b | LOW_CYCLES=%0d | COMPLETED=%b",
    $time, PRESETn, spi_mode, mstr, spiswai,
    send_data, BaudRateDivisor,
    dut.target, dut.count,
    dut.ctrl_and, dut.target_valid,
    dut.count_active, dut.count_terminal,
    dut.rcv, dut.ss_dff, dut.receive_dff,
    ss, tip, receive_data,
    low_cycles, completed
    );
end

// RESET TASK
task reset_test;
begin

    $display("\n========== RESET TEST ==========");

    #2 PRESETn = 1'b0;
    #1;

    if (ss == 1'b1 &&
        tip == 1'b0 &&
        receive_data == 1'b0 &&
        dut.count == 16'hFFFF)
        $display("PASS: Asynchronous reset");
    else
        $display("FAIL: Reset condition");

    repeat(2) @(negedge PCLK);

    PRESETn = 1'b1;

    repeat(2) @(negedge PCLK);

end
endtask

// TRANSACTION TASK
task run_transaction;

input [1:0] mode;
input mstr_val;
input spiswai_val;
input expect_active;

begin

    test_number = test_number + 1;

    $display("\n========================================");
    $display("TEST %0d", test_number);
    $display("MODE=%b MSTR=%b WAIT=%b DIVISOR=%d",
             mode, mstr_val, spiswai_val,
             BaudRateDivisor);

    // APPLY INPUTS
    @(negedge PCLK);

    spi_mode = mode;
    mstr = mstr_val;
    spiswai = spiswai_val;
    send_data = 1'b1;

    low_cycles = 0;
    timeout_count = 0;
    completed = 1'b0;

    // START TRANSACTION
    @(posedge PCLK);
    #1;

    if (expect_active)
    begin

        if (ss == 1'b0 &&
            tip == 1'b1 &&
            dut.count == 16'd0)
        begin
            $display("PASS: Transaction started");
            low_cycles = 1;
        end
        else
            $display("FAIL: Transaction start");

    end
    else
    begin

        if (ss == 1'b1 && tip == 1'b0)
            $display("PASS: Invalid configuration blocked");
        else
            $display("FAIL: Unexpected transaction start");

    end

    // DEASSERT SEND
    @(negedge PCLK);
    send_data = 1'b0;

    if (expect_active)
    begin

        // MONITOR SS LOW DURATION
        while ((ss == 1'b0) && (timeout_count < 100))
        begin

            @(posedge PCLK);
            #1;

            timeout_count = timeout_count + 1;

            if (ss == 1'b0)
                low_cycles = low_cycles + 1;

            if (tip !== ~ss)
                $display("FAIL: TIP and SS mismatch");

        end

        // CHECK COMPLETION
        if (ss == 1'b1 && tip == 1'b0)
        begin
            completed = 1'b1;
            $display("PASS: Transaction completed");
        end
        else
            $display("FAIL: Transaction timeout");

        // CHECK COUNTER
        if (dut.count == (BaudRateDivisor * 8))
            $display("PASS: Counter reached target");
        else
            $display("FAIL: Counter value = %0d",
                     dut.count);

        // CHECK SS DURATION
        if (low_cycles == (BaudRateDivisor * 8))
            $display("PASS: SS LOW duration = %0d cycles",
                     low_cycles);
        else
            $display("FAIL: SS LOW duration = %0d, expected = %0d",
                     low_cycles, BaudRateDivisor * 8);

        // CHECK INTERNAL RECEIVE FLAG
        if (dut.rcv == 1'b1)
            $display("PASS: Internal completion flag");
        else
            $display("FAIL: Internal completion flag");

        // RECEIVE OUTPUT MUST BE DELAYED
        if (receive_data == 1'b0)
            $display("PASS: Receive output pipeline delay");
        else
            $display("FAIL: Unexpected receive timing");

        // CHECK REGISTERED RECEIVE PULSE
        @(posedge PCLK);
        #1;

        if (receive_data == 1'b1)
            $display("PASS: Receive completion pulse");
        else
            $display("FAIL: Receive pulse missing");

        if (dut.receive_dff == 1'b1)
            $display("PASS: Receive register updated");
        else
            $display("FAIL: Receive register");

        // CHECK ONE-CLOCK PULSE WIDTH
        @(posedge PCLK);
        #1;

        if (receive_data == 1'b0)
            $display("PASS: Receive pulse width = 1 clock");
        else
            $display("FAIL: Receive pulse width");

        // CHECK IDLE STATE
        if (ss == 1'b1 &&
            tip == 1'b0 &&
            dut.count == 16'hFFFF)
            $display("PASS: Controller returned to idle");
        else
            $display("FAIL: Idle state");

    end
    else
    begin

        // INVALID CONFIGURATION CHECK
        completed = 1'b1;

        repeat(4)
        begin

            @(posedge PCLK);
            #1;

            if (ss !== 1'b1 ||
                tip !== 1'b0 ||
                receive_data !== 1'b0 ||
                dut.count !== 16'hFFFF)
                completed = 1'b0;

        end

        if (completed == 1'b1)
            $display("PASS: Controller remained idle");
        else
            $display("FAIL: Controller unexpectedly active");

    end

    @(negedge PCLK);

end
endtask

// MAIN TEST SEQUENCE
initial begin

    PRESETn = 1'b1;
    mstr = 1'b0;
    spiswai = 1'b0;
    spi_mode = 2'b00;
    send_data = 1'b0;

    BaudRateDivisor = 12'd2;

    test_number = 0;
    low_cycles = 0;
    timeout_count = 0;
    completed = 1'b0;

    // RESET
    reset_test;

    // VALID CONFIGURATIONS
    run_transaction(2'b00, 1'b1, 1'b0, 1'b1);

    run_transaction(2'b01, 1'b1, 1'b0, 1'b1);

    // INVALID CONFIGURATIONS
    run_transaction(2'b10, 1'b1, 1'b0, 1'b0);

    run_transaction(2'b00, 1'b0, 1'b0, 1'b0);

    run_transaction(2'b00, 1'b1, 1'b1, 1'b0);

    // ZERO DIVISOR TEST
    BaudRateDivisor = 12'd0;

    run_transaction(2'b00, 1'b1, 1'b0, 1'b0);

    $display("\n========================================");
    $display("SPI SLAVE CONTROL VERIFICATION FINISHED");
    $display("========================================");

    #20;
    $finish;

end

endmodule
