
module apb_spi_interface (
input        PCLK,PRESETn,PWRITE,PSEL,PENABLE,ss,receive_data,tip,
input  [2:0] PADDR,
input  [7:0] PWDATA,
input  [7:0] miso_data,
output       mstr,cpol,cpha,lsbfe,spiswai,PREADY,PSLVERR,spi_interrupt_request,
output [2:0] sppr,
output [2:0] spr,
output reg   send_data,
output [7:0] mosi_data,
output reg [7:0] PRDATA,
output [1:0] spi_mode
);

// REGISTER DECLARATION
reg  [7:0] SPI_CR_1, SPI_CR_2, SPI_BR, SPI_DR;
wire [7:0] SPI_SR;
reg  [1:0] apb_state, apb_next_state;

localparam APB_IDLE   = 2'b00;
localparam APB_SETUP  = 2'b01;
localparam APB_ENABLE = 2'b10;

// APB STATE MACHINE
always @(posedge PCLK or negedge PRESETn) begin
	if (!PRESETn)
		apb_state <= APB_IDLE;
	else
		apb_state <= apb_next_state;
end

always @(*) begin
case (apb_state)
APB_IDLE:
	apb_next_state = (PSEL && !PENABLE) ? APB_SETUP : APB_IDLE;

APB_SETUP:
	if (PSEL && PENABLE)
		apb_next_state = APB_ENABLE;
	else if (PSEL && !PENABLE)
		apb_next_state = APB_SETUP;
	else
		apb_next_state = APB_IDLE;

APB_ENABLE:
	if (PSEL && !PENABLE)
		apb_next_state = APB_SETUP;
	else if (PSEL && PENABLE)
		apb_next_state = APB_ENABLE;
	else
		apb_next_state = APB_IDLE;

default:
	apb_next_state = APB_IDLE;
endcase
end

// APB READ / WRITE CONTROL
wire in_enable_state, wr_enb, rd_enb;

assign in_enable_state = (apb_state == APB_ENABLE) && PSEL && PENABLE;
assign wr_enb          = in_enable_state && PWRITE;
assign rd_enb          = in_enable_state && !PWRITE;
assign PREADY          = in_enable_state;
assign PSLVERR         = 1'b0;

// SPI CONTROLLER STATE MACHINE
reg [1:0] spi_controller_state;
reg [1:0] spi_controller_next;

localparam SPI_RUN  = 2'b00;
localparam SPI_WAIT = 2'b01;
localparam SPI_STOP = 2'b10;

wire spe;
assign spe = SPI_CR_1[6];

always @(posedge PCLK or negedge PRESETn) begin
	if (!PRESETn)
		spi_controller_state <= SPI_RUN;
	else
		spi_controller_state <= spi_controller_next;
end

always @(*) begin
case (spi_controller_state)
	SPI_RUN:
		spi_controller_next = (!spe) ? SPI_WAIT : SPI_RUN;

	SPI_WAIT:
		if (spe)
			spi_controller_next = SPI_RUN;
		else if (spiswai)
			spi_controller_next = SPI_STOP;
		else
			spi_controller_next = SPI_WAIT;

	SPI_STOP:
		if (!spiswai)
			spi_controller_next = SPI_WAIT;
		else
			spi_controller_next = SPI_STOP;

	default:
		spi_controller_next = SPI_RUN;
endcase
end

assign spi_mode = spi_controller_state;
wire spi_run_or_wait;
assign spi_run_or_wait = (spi_controller_state == SPI_RUN) || (spi_controller_state == SPI_WAIT);

// SPI CONTROL REGISTER 1 (ADDRESS: 000)
always @(posedge PCLK or negedge PRESETn) begin
	if (!PRESETn)
		SPI_CR_1 <= 8'h04;
	else if (wr_enb && PADDR == 3'b000)
		SPI_CR_1 <= PWDATA;
end

assign mstr  = SPI_CR_1[4];
assign cpol  = SPI_CR_1[3];
assign cpha  = SPI_CR_1[2];
assign lsbfe = SPI_CR_1[0];

wire spie, sptie, ssoe;
assign spie  = SPI_CR_1[7];
assign sptie = SPI_CR_1[5];
assign ssoe  = SPI_CR_1[1];

// SPI CONTROL REGISTER 2 (ADDRESS: 001)
wire [7:0] cr2_mask;
assign cr2_mask = 8'b0001_1011;

always @(posedge PCLK or negedge PRESETn) begin
	if (!PRESETn)
		SPI_CR_2 <= 8'h00;
	else if (wr_enb && PADDR == 3'b001)
		SPI_CR_2 <= PWDATA & cr2_mask;
end

assign spiswai = SPI_CR_2[1];
wire modfen;
assign modfen  = SPI_CR_2[4];

// SPI BAUD RATE REGISTER (ADDRESS: 010)
wire [7:0] br_mask;
assign br_mask = 8'b0111_0111;

always @(posedge PCLK or negedge PRESETn) begin
	if (!PRESETn)
		SPI_BR <= 8'h00;
	else if (wr_enb && PADDR == 3'b010)
		SPI_BR <= PWDATA & br_mask;
end

assign sppr = SPI_BR[6:4];
assign spr  = SPI_BR[2:0];

// SPI DATA REGISTER (ADDRESS: 101)
always @(posedge PCLK or negedge PRESETn) begin
	if (!PRESETn)
		SPI_DR <= 8'b0;
	else if (wr_enb && PADDR == 3'b101)
		SPI_DR <= PWDATA;
	else if (receive_data)
		SPI_DR <= miso_data;
end

assign mosi_data = SPI_DR;

// SEND DATA CONTROL (1-cycle pulse on SPI_DR write)
always @(posedge PCLK or negedge PRESETn) begin
	if (!PRESETn)
		send_data <= 1'b0;
	else if (wr_enb && PADDR == 3'b101)
		send_data <= 1'b1;
	else
		send_data <= 1'b0;
end

// SPI STATUS REGISTER
reg  sptef, spif;
wire ss_bar, modf;

assign ss_bar = ~ss;
assign modf   = mstr && ss_bar && !modfen && ssoe;

// SPTEF: SPI transmit buffer empty
always @(posedge PCLK or negedge PRESETn) begin
	if (!PRESETn)
		sptef <= 1'b1;
	else if (wr_enb && PADDR == 3'b101)
		sptef <= 1'b0;
	else if (receive_data)
		sptef <= 1'b1;
end

// SPIF: SPI transfer complete
always @(posedge PCLK or negedge PRESETn) begin
	if (!PRESETn)
		spif <= 1'b0;
	else if (receive_data)
		spif <= 1'b1;
	else if (rd_enb && PADDR == 3'b101)
		spif <= 1'b0;
end

assign SPI_SR = {spif, 1'b0, sptef, modf, 4'b0000};

// APB READ DATA MUX
always @(*) begin
PRDATA = 8'b0;
if (rd_enb) begin
	case (PADDR)
		3'b000:  PRDATA = SPI_CR_1;
		3'b001:  PRDATA = SPI_CR_2;
		3'b010:  PRDATA = SPI_BR;
		3'b011:  PRDATA = SPI_SR;
		3'b101:  PRDATA = SPI_DR;
		default: PRDATA = 8'b0;
	endcase
end
end

// SPI INTERRUPT REQUEST
assign spi_interrupt_request = (!spie && !sptie) ? 1'b0 :
							   (spie && !sptie)  ? (spif || modf) :
							   (!spie && sptie)  ? sptef :
							   (spif || sptef || modf);
endmodule