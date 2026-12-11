module spi_slave_control_top (
    input         PCLK,
    input         PRESETn,
    input         mstr,
    input         spiswai,
    input  [1:0]  spi_mode,
    input         send_data,
    output        receive_data,
    input  [11:0] BaudRateDivisor,
    output        tip,
    output        ss
);

    reg [15:0] count;
    reg        rcv;
    reg        ss_dff;
    reg        receive_dff;

    wire [15:0] target;
    wire        target_valid;
    wire        ctrl_and;
    wire        count_terminal;
    wire        count_active;

    // 8-bit transfer = BaudRateDivisor * 8
    assign target         = {BaudRateDivisor, 3'b000};
    assign target_valid   = (BaudRateDivisor != 12'd0);
    assign ctrl_and       = mstr && ((spi_mode == 2'b00) || (spi_mode == 2'b01)) && (!spiswai) && target_valid;
    assign count_active   = (count < target);
    assign count_terminal = (count == (target - 16'd1)) && target_valid;

    // Receive Complete Flag
    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn)
            rcv <= 1'b0;
        else if (!ctrl_and || send_data)
            rcv <= 1'b0;
        else if (count_terminal)
            rcv <= 1'b1;
        else
            rcv <= 1'b0;
    end

    // Slave Select Control
    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn)
            ss_dff <= 1'b1;
        else if (!ctrl_and)
            ss_dff <= 1'b1;
        else if (send_data)
            ss_dff <= 1'b0;
        else if (count_terminal)
            ss_dff <= 1'b1;
        else
            ss_dff <= ss_dff;
    end

    assign ss = PRESETn ? ss_dff : 1'b1;

    // Main Counter
    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn)
            count <= 16'hFFFF;
        else if (!ctrl_and)
            count <= 16'hFFFF;
        else if (send_data)
            count <= 16'd0;
        else if (count_active)
            count <= count + 16'd1;
        else
            count <= 16'hFFFF;
    end

    // Register Receive Flag
    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn)
            receive_dff <= 1'b0;
        else
            receive_dff <= rcv;
    end

    assign receive_data = PRESETn ? receive_dff : 1'b0;
    assign tip          = ~ss;

endmodule