
`timescale 1ns/1ps

module testbench;

reg        PCLK, PRESETn;
reg  [2:0] PADDR;
reg        PWRITE, PSEL, PENABLE;
reg  [7:0] PWDATA;
reg        miso;

wire [7:0] PRDATA;
wire       PREADY, PSLVERR;
wire       mosi, sclk, ss;
wire       spi_interrupt_request;

// DUT
top dut (
    .PCLK(PCLK),
    .PRESETn(PRESETn),
    .PADDR(PADDR),
    .PWRITE(PWRITE),
    .PSEL(PSEL),
    .PENABLE(PENABLE),
    .PWDATA(PWDATA),
    .PRDATA(PRDATA),
    .PREADY(PREADY),
    .PSLVERR(PSLVERR),
    .miso(miso),
    .mosi(mosi),
    .sclk(sclk),
    .ss(ss),
    .spi_interrupt_request(spi_interrupt_request)
);

// EXPOSE INTERNAL DUT SIGNALS FOR WAVEFORM
wire mstr, cpol, cpha, lsbfe;
wire [1:0] spi_mode;
wire send_data, receive_data, tip;
wire [7:0] miso_data;
wire [11:0] baudratedivisor;

assign mstr            = dut.mstr;
assign cpol            = dut.cpol;
assign cpha            = dut.cpha;
assign lsbfe           = dut.lsbfe;
assign spi_mode        = dut.spi_mode;
assign send_data       = dut.send_data;
assign receive_data    = dut.receive_data;
assign tip             = dut.tip;
assign miso_data       = dut.miso_data;
assign baudratedivisor = dut.baudratedivisor;

// CLOCK GENERATION: 100 MHz
initial PCLK = 1'b0;
always #5 PCLK = ~PCLK;

// SLAVE REGISTERS
reg [7:0] slave_tx_data;
reg [7:0] slave_rx_data;

// SLAVE INITIALIZATION
initial begin
    slave_tx_data = 8'hA5;
    slave_rx_data = 8'h00;
    miso          = 1'b0;
end

// SLAVE TRANSMISSION
// Mode 1: Drive MISO on rising SCLK edge
always @(posedge sclk or posedge ss or negedge PRESETn) begin
    if (!PRESETn) begin
        slave_tx_data <= 8'hA5;
        miso          <= 1'b0;
    end
    else if (ss) begin
        slave_tx_data <= 8'hA5;
    end
    else begin
        miso          <= slave_tx_data[0];
        slave_tx_data <= {1'b0, slave_tx_data[7:1]};
    end
end

// SLAVE RECEPTION
// Mode 1: Sample MOSI on falling SCLK edge
always @(negedge sclk or negedge PRESETn) begin
    if (!PRESETn)
        slave_rx_data <= 8'h00;
    else
        slave_rx_data <= {mosi, slave_rx_data[7:1]};
end

// MAIN TEST SEQUENCE
initial begin

    PRESETn = 1'b0;
    PADDR   = 3'b000;
    PWRITE  = 1'b0;
    PSEL    = 1'b0;
    PENABLE = 1'b0;
    PWDATA  = 8'h00;

    // RESET
    repeat (4) @(negedge PCLK);
    PRESETn = 1'b1;

    repeat (2) @(negedge PCLK);

    // SPI CONTROL REGISTER 1
    // SPIE=1, SPE=1, MSTR=1, CPOL=0, CPHA=1, LSBFE=1
    apb_write(3'b000, 8'b1101_0101);

    // SPI CONTROL REGISTER 2
    // SPISWAI=0
    apb_write(3'b001, 8'b0000_0000);

    // SPI BAUD RATE REGISTER
    // SPPR=0, SPR=1
    // BaudRateDivisor = 4
    apb_write(3'b010, 8'b0000_0001);

    // SPI DATA REGISTER
    // Transmit F0
    apb_write(3'b101, 8'hF0);

    // WAIT FOR TRANSFER START
    wait (ss == 1'b0);

    $display("\n******** SPI TRANSFER STARTED ********\n");

    // WAIT FOR TRANSFER COMPLETION
    wait (ss == 1'b1);

    $display("\n******** SPI TRANSFER COMPLETED ********\n");

    repeat (5) @(negedge PCLK);

    // FINAL DATA CHECK
    $display("==============================================");
    $display("          FINAL SPI TRANSFER RESULT           ");
    $display("==============================================");

    $display("Master Transmitted MOSI : %h", 8'hF0);
    $display("Slave Received MOSI    : %h", slave_rx_data);
    $display("Slave Transmitted MISO : %h", 8'hA5);
    $display("Master Received MISO   : %h", miso_data);

    if (slave_rx_data == 8'hF0)
        $display("MOSI CHECK: PASS");
    else
        $display("MOSI CHECK: FAIL");

    if (miso_data == 8'hA5)
        $display("MISO CHECK: PASS");
    else
        $display("MISO CHECK: FAIL");

    $display("==============================================");

    // APB REGISTER READS
    apb_read(3'b000);
    apb_read(3'b001);
    apb_read(3'b010);
    apb_read(3'b011);
    apb_read(3'b101);

    repeat (10) @(negedge PCLK);

    $display("\n******** SIMULATION FINISHED ********\n");

    $finish;
end

// APB WRITE TASK
task apb_write;
    input [2:0] addr;
    input [7:0] data;

    begin
        // SETUP PHASE
        @(negedge PCLK);
        PADDR   = addr;
        PWDATA  = data;
        PWRITE  = 1'b1;
        PSEL    = 1'b1;
        PENABLE = 1'b0;

        // ACCESS PHASE
        @(negedge PCLK);
        PENABLE = 1'b1;

        // WAIT FOR READY
        while (PREADY !== 1'b1)
            @(negedge PCLK);

        $display("APB WRITE: TIME=%0t ADDR=%b DATA=%h",
                 $time, addr, data);

        // RETURN TO IDLE
        @(negedge PCLK);
        PSEL    = 1'b0;
        PENABLE = 1'b0;
        PWRITE  = 1'b0;
        PADDR   = 3'b000;
        PWDATA  = 8'h00;
    end
endtask

// APB READ TASK
task apb_read;
    input [2:0] addr;

    begin
        // SETUP PHASE
        @(negedge PCLK);
        PADDR   = addr;
        PWRITE  = 1'b0;
        PSEL    = 1'b1;
        PENABLE = 1'b0;

        // ACCESS PHASE
        @(negedge PCLK);
        PENABLE = 1'b1;

        // WAIT FOR READY
        while (PREADY !== 1'b1)
            @(negedge PCLK);

        // DISPLAY READ DATA
        $display("APB READ : TIME=%0t ADDR=%b DATA=%h",
                 $time, addr, PRDATA);

        // RETURN TO IDLE
        @(negedge PCLK);
        PSEL    = 1'b0;
        PENABLE = 1'b0;
        PADDR   = 3'b000;
    end
endtask

// CYCLE-BY-CYCLE MONITOR
integer cycle_no;

initial cycle_no = 0;

always @(posedge PCLK) begin
    #1;
    cycle_no = cycle_no + 1;

    $display("\n========== CYCLE %0d | TIME %0t ==========",
             cycle_no, $time);

    // CLOCK AND RESET
    $display("CLOCK : PCLK=%b RESET=%b SCLK=%b SS=%b",
             PCLK, PRESETn, sclk, ss);

    // APB INTERFACE
    $display("APB   : SEL=%b EN=%b WR=%b ADDR=%b WDATA=%h READY=%b RDATA=%h",
             PSEL, PENABLE, PWRITE, PADDR,
             PWDATA, PREADY, PRDATA);

    // SPI CONFIGURATION
    $display("CONFIG: MSTR=%b CPOL=%b CPHA=%b LSBFE=%b STATE=%b",
             mstr, cpol, cpha, lsbfe, spi_mode);

    // BAUD GENERATOR
    $display("BAUD  : DIV=%d HALF=%d COUNT=%d",
             baudratedivisor,
             dut.mod2.half_baud_s,
             dut.mod2.count_s);

    // SPI CONTROLLER
    $display("CTRL  : COUNT=%d TARGET=%d RCV=%b RECEIVE=%b TIP=%b",
             dut.mod3.count, dut.mod3.target,
             dut.mod3.rcv, receive_data, tip);

    // TIMING FLAGS
    $display("FLAGS : MISO=%b MISO0=%b MOSI=%b MOSI0=%b",
             dut.miso_receive_sclk_o,
             dut.miso_receive_sclk0_o,
             dut.mosi_send_sclk_o,
             dut.mosi_send_sclk0_o);

    // SHIFT REGISTER
    $display("SHIFT : TX=%h RX=%h TX_LSB=%d TX_MSB=%d RX_LSB=%d RX_MSB=%d",
             dut.mod4.temp_shift_reg,
             dut.mod4.temp,
             dut.mod4.count,
             dut.mod4.count1,
             dut.mod4.count2,
             dut.mod4.count3);

    // SERIAL DATA
    $display("SERIAL: MOSI=%b MISO=%b",
             mosi, miso);

    // SLAVE DATA
    $display("SLAVE : TX=%h RX=%h",
             slave_tx_data, slave_rx_data);

    // STATUS
    $display("STATUS: SEND=%b RECEIVE=%b IRQ=%b",
             send_data, receive_data, spi_interrupt_request);
end

// SIMULATION TIMEOUT
initial begin
    #100000;
    $display("\nERROR: SIMULATION TIMEOUT");
    $finish;
end

endmodule
