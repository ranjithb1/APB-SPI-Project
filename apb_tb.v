
module tb_apb_spi_interface;

reg PCLK;
reg PRESETn;
reg [2:0] PADDR;
reg PWRITE;
reg PSEL;
reg PENABLE;
reg [7:0] PWDATA;
reg ss;
reg [7:0] miso_data;
reg receive_data;
reg tip;

wire [7:0] PRDATA;
wire PREADY;
wire PSLVERR;

wire mstr, cpol, cpha, lsbfe, spiswai;
wire [2:0] sppr, spr;

wire spi_interrupt_request;
wire send_data;
wire [7:0] mosi_data;  // Corrected: 8-bit output

wire [1:0] spi_mode;


// DUT INSTANTIATION
apb_spi_interface dut (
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
    .ss(ss),
    .miso_data(miso_data),
    .receive_data(receive_data),
    .tip(tip),
    .mstr(mstr),
    .cpol(cpol),
    .cpha(cpha),
    .lsbfe(lsbfe),
    .spiswai(spiswai),
    .sppr(sppr),
    .spr(spr),
    .spi_interrupt_request(spi_interrupt_request),
    .send_data(send_data),
    .mosi_data(mosi_data),
    .spi_mode(spi_mode)
);


// CLOCK GENERATION
initial PCLK = 0;
always #5 PCLK = ~PCLK;


// MAIN TEST
initial begin

    $display("==========================================");
    $display("       APB-SPI INTERFACE TEST START");
    $display("==========================================");

    PRESETn = 0;
    PADDR = 0;
    PWRITE = 0;
    PSEL = 0;
    PENABLE = 0;
    PWDATA = 0;
    ss = 1;
    miso_data = 8'hA5;
    receive_data = 0;
    tip = 0;

    #20;
    PRESETn = 1;

    $display("\nRESET RELEASED");

    // WRITE SPI CONTROL REGISTER 1
    apb_write(3'b000, 8'h95);

    // WRITE SPI CONTROL REGISTER 2
    apb_write(3'b001, 8'h1F);

    // WRITE SPI BAUD RATE REGISTER
    apb_write(3'b010, 8'h6B);

    // WRITE SPI DATA REGISTER
    apb_write(3'b101, 8'hF0);

    // READ ALL REGISTERS
    $display("\n========== REGISTER READ RESULTS ==========");

    apb_read(3'b000);
    apb_read(3'b001);
    apb_read(3'b010);
    apb_read(3'b011);
    apb_read(3'b101);

    // DISPLAY CONTROL SIGNALS
    #1;
    $display("\n========== SPI CONTROL SIGNALS ==========");
    $display("MSTR       = %b", mstr);
    $display("CPOL       = %b", cpol);
    $display("CPHA       = %b", cpha);
    $display("LSBFE      = %b", lsbfe);
    $display("SPISWAI    = %b", spiswai);
    $display("SPPR       = %b", sppr);
    $display("SPR        = %b", spr);
    $display("SPI_MODE   = %b", spi_mode);
    $display("MOSI_DATA  = %h", mosi_data);

    // RECEIVE DATA FROM SPI
    $display("\n========== SPI RECEIVE OPERATION ==========");

    miso_data = 8'h55;
    receive_data = 1;
    ss = 0;

    #50;

    $display("Received MISO Data = %h", miso_data);
    $display("SPI_DR Register    = %h", dut.SPI_DR);
    $display("MOSI_DATA          = %h", mosi_data);
    $display("SPI_STATUS         = %h", dut.SPI_SR);
    $display("SPIF               = %b", dut.spif);
    $display("SPTEF              = %b", dut.sptef);
    $display("MODF               = %b", dut.modf);
    $display("INTERRUPT          = %b", spi_interrupt_request);

    receive_data = 0;
    ss = 1;

    #20;

    $display("\n========== FINAL RESULTS ==========");
    $display("SPI_CR_1 = %h", dut.SPI_CR_1);
    $display("SPI_CR_2 = %h", dut.SPI_CR_2);
    $display("SPI_BR   = %h", dut.SPI_BR);
    $display("SPI_DR   = %h", dut.SPI_DR);
    $display("SPI_SR   = %h", dut.SPI_SR);

    $display("\n==========================================");
    $display("       APB-SPI TEST COMPLETED");
    $display("==========================================");

    #20;
    $finish;

end


// APB WRITE TASK
task apb_write(input [2:0] addr, input [7:0] data);
begin

    @(posedge PCLK);
    PADDR   <= addr;
    PWDATA  <= data;
    PWRITE  <= 1;
    PSEL    <= 1;
    PENABLE <= 0;

    @(posedge PCLK);
    PENABLE <= 1;

    wait(PREADY == 1);

    @(posedge PCLK);
    PSEL    <= 0;
    PENABLE <= 0;
    PWRITE  <= 0;

    #1;
    $display("\nAPB WRITE:");
    $display("Address       = %b", addr);
    $display("Write Data    = %h", data);
    $display("SPI_DR        = %h", dut.SPI_DR);
    $display("SEND_DATA     = %b", send_data);

end
endtask


// APB READ TASK
task apb_read(input [2:0] addr);
begin

@(posedge PCLK);
PADDR   <= addr;
PWRITE  <= 0;
PSEL    <= 1;
PENABLE <= 0;

@(posedge PCLK);
PENABLE <= 1;

wait(PREADY == 1);

@(posedge PCLK);
$display("Read from Addr %b = %h", addr, PRDATA);

PSEL    <= 0;
PENABLE <= 0;

end
endtask

integer cycle_count = 0;

always @(posedge PCLK) begin
#1;
cycle_count = cycle_count + 1;

$display("\n---------------------------------------------");
$display("CLOCK CYCLE       : %0d", cycle_count);
$display("TIME              : %0t ns", $time);
$display("---------------------------------------------");

$display("RESET             : %b", PRESETn);

$display("APB SIGNALS:");
$display("PSEL              : %b", PSEL);
$display("PENABLE           : %b", PENABLE);
$display("PWRITE            : %b", PWRITE);
$display("PADDR             : %b", PADDR);
$display("PWDATA            : %h", PWDATA);
$display("PREADY            : %b", PREADY);
$display("PRDATA            : %h", PRDATA);

$display("APB FSM STATE     : %b", dut.apb_state);

$display("\nREGISTER VALUES:");
$display("SPI_CR_1          : %h", dut.SPI_CR_1);
$display("SPI_CR_2          : %h", dut.SPI_CR_2);
$display("SPI_BR            : %h", dut.SPI_BR);
$display("SPI_DR            : %h", dut.SPI_DR);
$display("SPI_SR            : %h", dut.SPI_SR);

$display("\nSPI SIGNALS:");
$display("MOSI DATA         : %h", mosi_data);
$display("MISO DATA         : %h", miso_data);
$display("RECEIVE DATA      : %b", receive_data);
$display("SEND DATA         : %b", send_data);
$display("SPI MODE          : %b", spi_mode);
$display("INTERRUPT         : %b", spi_interrupt_request);

$display("\nSTATUS FLAGS:");
$display("SPIF              : %b", dut.spif);
$display("SPTEF             : %b", dut.sptef);
$display("MODF              : %b", dut.modf);

end
endmodule
