
module top (
input        PCLK, PRESETn,

input  [2:0] PADDR,
input        PWRITE,PSEL,PENABLE,
input  [7:0] PWDATA,

output [7:0] PRDATA,
output       PREADY,PSLVERR,
input        miso,
output       mosi,sclk,ss,spi_interrupt_request
);

// Internal Wires
wire [7:0]  miso_data;
wire        receive_data, tip;

wire        mstr, cpol, cpha, lsbfe, spiswai;
wire [2:0]  sppr, spr;
wire        send_data;

wire [7:0]  mosi_data;
wire [1:0]  spi_mode;
wire [11:0] baudratedivisor;

// Baud Generator Timing Signals
wire        miso_receive_sclk_o;
wire        miso_receive_sclk0_o;
wire        mosi_send_sclk_o;
wire        mosi_send_sclk0_o;

// BLOCK 1: APB SPI INTERFACE
apb_spi_interface mod1 (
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

// BLOCK 2: BAUD RATE GENERATOR
baud_rate_generator mod2 (
	.PCLK(PCLK),
	.PRESET_n(PRESETn),
	.ss_i(ss),
	.cpha_i(cpha),
	.cpol_i(cpol),
	.spiswai_i(spiswai),
	.spi_mode_i(spi_mode),
	.sppr_i(sppr),
	.spr_i(spr),
	.sclk_o(sclk),
	.miso_receive_sclk_o(miso_receive_sclk_o),
	.miso_receive_sclk0_o(miso_receive_sclk0_o),
	.mosi_send_sclk_o(mosi_send_sclk_o),
	.mosi_send_sclk0_o(mosi_send_sclk0_o),
	.baudratedivisor_o(baudratedivisor)
);

// BLOCK 3: SPI SLAVE CONTROL
spi_slave_control_top mod3 (
	.PCLK(PCLK),
	.PRESETn(PRESETn),
	.mstr(mstr),
	.spiswai(spiswai),
	.spi_mode(spi_mode),
	.send_data(send_data),
	.receive_data(receive_data),
	.BaudRateDivisor(baudratedivisor),
	.tip(tip),
	.ss(ss)
);

// BLOCK 4: SHIFT REGISTER
shiftregister mod4 (
	.PCLK(PCLK),
	.PRESETn(PRESETn),
	.ss(ss),
	.send_data(send_data),
	.receive_data(receive_data),
	.lsbfe(lsbfe),
	.cpha(cpha),
	.cpol(cpol),
	.miso_receive_sclk(miso_receive_sclk_o),
	.miso_receive_sclk0(miso_receive_sclk0_o),
	.mosi_send_sclk(mosi_send_sclk_o),
	.mosi_send_sclk0(mosi_send_sclk0_o),
	.data_mosi(mosi_data),
	.miso(miso),
	.mosi(mosi),
	.data_miso(miso_data)
);

endmodule