module shiftregister_tb();
reg pclk,presetn,spi_swai,cpol,cpha,ss;
wire [1:0] spi_mode;
reg send_data, lsbfe, miso, rcv_data;
reg [7:0] data_mosi;
reg sclk,miso_receive_sclk,miso_receive_sclk0,mosi_send_sclk,mosi_send_sclk0;
wire [11:0] bdv;
wire mosi;
wire [7:0] data_miso;
integer i;
reg [11:0] count;
shiftregister uut2(.pclk(pclk),.presetn(presetn),.ss(ss),.send_data(send_data),.lsbfe(lsbfe),.miso(miso),.rcv_data(rcv_data),.mosi(mosi),.data_miso(data_miso),.miso_receive_sclk(miso_receive_sclk),.mosi_send_sclk(mosi_send_sclk),.miso_receive_sclk0(miso_receive_sclk0),.mosi_send_sclk0(mosi_send_sclk0),.cpol(cpol),.cpha(cpha),.data_mosi(data_mosi));

assign bdv = 8;
assign spi_mode = 2'd0;


always@(posedge pclk or negedge presetn)
begin
  if(!presetn)
      count<=0;
  else if((spi_mode==2'b00)||((spi_mode==2'b01)&&(!spi_swai)&&(!ss)))
     begin 
	   if(count==((bdv/2)-1))
	      count<=0;
		else 
		   count<=count+1'b1;
		   
	end
end
always@(posedge pclk or negedge presetn)
begin
    if(!presetn)
	    sclk<=cpol;
	 else if((spi_mode==2'b00&&(!ss))||((spi_mode==2'b01)&&(!spi_swai)&&(!ss)))
	    begin  
		   if(count==((bdv/2)-1))
		      sclk<=~sclk;
			  
			else 
			  sclk<=sclk;
	end
	   else 
	     sclk<=cpol;
end
always@(posedge pclk or negedge presetn)
begin
  if(!presetn)
     miso_receive_sclk0<=1'b0; //neg
  else if((cpol&&(~cpha))||((~cpol)&&cpha))
  begin
    if(sclk)
	 begin
	   if(count==((bdv/2)-1'b1))
	       miso_receive_sclk0<=1'b1;
		else
		    miso_receive_sclk0<=1'b0;
	  end
	else
	    miso_receive_sclk0<=1'b0;
	end
	end
always@(posedge pclk or negedge presetn)
begin
  if(!presetn)
     miso_receive_sclk<=1'b0; //pos
  else if(cpol==cpha)
  begin
    if(~sclk)
	 begin
	   if(count==((bdv/2)-1'b1))
	       miso_receive_sclk<=1'b1;
		else
		    miso_receive_sclk<=1'b0;
	  end
	else
	    miso_receive_sclk<=1'b0;
	end
	end
always@(posedge pclk or negedge presetn)
begin
  if(!presetn)
     mosi_send_sclk<=1'b0; //pos
  else if(cpol==cpha)
  begin
    if(~sclk)
	 begin
	   if(count==((bdv/2)-2'b10))
	       mosi_send_sclk<=1'b1;
		else
		    mosi_send_sclk<=1'b0;
	  end
	else
	    mosi_send_sclk<=1'b0;
	end
	end
always@(posedge pclk or negedge presetn)
begin
  if(!presetn)
     mosi_send_sclk0<=1'b0; //neg
  else if((cpol&&(~cpha))||((~cpol)&&cpha))
  begin
    if(sclk)
	 begin
	   if(count==((bdv/2)-2'b10))
	       mosi_send_sclk0<=1'b1;
		else
		    mosi_send_sclk0<=1'b0;
	  end
	else
	    mosi_send_sclk0<=1'b0;
	end
	end

initial
 pclk=0;
 always
 begin
#5    pclk=~pclk;
end
task initialize;
begin
	presetn=0;
	cpha=1'b1;
	cpol=1'b0;
	ss=1'b0;
	send_data=1'b0;
	lsbfe=1'b0;
	data_mosi=1'b0;
	spi_swai=1'b0;
	rcv_data=1'b0;
end
endtask	
task reset;
begin
  @(negedge pclk);
     presetn=1'b0;
  @(negedge pclk);
     presetn=1'b1;
end
endtask
task send_mosi_data_pos(input [7:0]k);
begin
    cpol=1'b0;
	cpha=1'b1;
	 lsbfe=1'b0;

	@(negedge pclk)
	   presetn=1'b0;
	 @(negedge pclk)
	    presetn=1'b1;
		ss=1'b0;
		
		spi_swai=1'b0;
		send_data=1'b1;
		  data_mosi=k;
		  @(negedge pclk);
		     send_data=1'b0;
	end
	endtask
task recieve_miso_pos(input [7:0]in);
begin
   cpol=1'b0;
   cpha=1'b1;
   lsbfe=1'b0;

   for(i=0;i<=7;i=i+1)
   begin  
      @(posedge sclk)
	      begin
		      miso=in[i];
	end
	end
	@(negedge sclk);
	@(posedge pclk);
	   rcv_data=1'b1;
	  @(posedge pclk);
	    rcv_data=1'b0;
	  ss=1'b1;
	 end
	 endtask

	 initial
	   begin
		initialize;
		reset;
	      fork
		     send_mosi_data_pos(8'b1010_1100);
		     recieve_miso_pos(8'b0101_0011);
		 join
		  
	end
initial
	#1000 $finish;
	endmodule