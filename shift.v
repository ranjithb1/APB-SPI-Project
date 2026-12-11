
module shiftregister (
    input        PCLK,
    input        PRESETn,
    input        ss,
    input        send_data,
    input        lsbfe,
    input        cpha,
    input        cpol,
    input        miso_receive_sclk,
    input        miso_receive_sclk0,
    input        mosi_send_sclk,
    input        mosi_send_sclk0,
    input  [7:0] data_mosi,
    input        miso,
    input        receive_data,
    output reg   mosi,
    output [7:0] data_miso
);

    reg [7:0] temp_shift_reg;
    reg [7:0] temp;
    reg [3:0] count, count1, count2, count3;

    wire mode_1_2;
    assign mode_1_2  = (!cpol && cpha) || (cpol && !cpha);
    assign data_miso = receive_data ? temp : 8'b0;

    // Load Transmit Shift Register
    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn)
            temp_shift_reg <= 8'b0;
        else if (send_data)
            temp_shift_reg <= data_mosi;
    end

    // MOSI Output Logic
    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn)
            mosi <= 1'b0;
        else if (!ss) begin
            if (mode_1_2) begin
                if (lsbfe) begin
                    if (count <= 4'd7 && mosi_send_sclk0)
                        mosi <= temp_shift_reg[count[2:0]];
                end
                else begin
                    if (mosi_send_sclk0)
                        mosi <= temp_shift_reg[count1[2:0]];
                end
            end
            else begin
                if (lsbfe) begin
                    if (count <= 4'd7 && mosi_send_sclk)
                        mosi <= temp_shift_reg[count[2:0]];
                end
                else begin
                    if (mosi_send_sclk)
                        mosi <= temp_shift_reg[count1[2:0]];
                end
            end
        end
    end

    // Transmit Bit Counters (count & count1)
    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            count  <= 4'd0;
            count1 <= 4'd7;
        end
        else if (ss) begin
            count  <= 4'd0;
            count1 <= 4'd7;
        end
        else begin
            if (mode_1_2) begin
                if (lsbfe) begin
                    if (count <= 4'd7) begin
                        if (mosi_send_sclk0)
                            count <= count + 4'd1;
                    end
                    else
                        count <= 4'd0;
                end
                else begin
                    if (mosi_send_sclk0) begin
                        if (count1 == 4'd0)
                            count1 <= 4'd7;
                        else
                            count1 <= count1 - 4'd1;
                    end
                end
            end
            else begin
                if (lsbfe) begin
                    if (count <= 4'd7) begin
                        if (mosi_send_sclk)
                            count <= count + 4'd1;
                    end
                    else
                        count <= 4'd0;
                end
                else begin
                    if (mosi_send_sclk) begin
                        if (count1 == 4'd0)
                            count1 <= 4'd7;
                        else
                            count1 <= count1 - 4'd1;
                    end
                end
            end
        end
    end

    // Receive Bit Counters (count2 & count3)
    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            count2 <= 4'd0;
            count3 <= 4'd7;
        end
        else if (ss) begin
            count2 <= 4'd0;
            count3 <= 4'd7;
        end
        else begin
            if (mode_1_2) begin
                if (lsbfe) begin
                    if (count2 <= 4'd7) begin
                        if (miso_receive_sclk0)
                            count2 <= count2 + 4'd1;
                    end
                    else
                        count2 <= 4'd0;
                end
                else begin
                    if (miso_receive_sclk0) begin
                        if (count3 == 4'd0)
                            count3 <= 4'd7;
                        else
                            count3 <= count3 - 4'd1;
                    end
                end
            end
            else begin
                if (lsbfe) begin
                    if (count2 <= 4'd7) begin
                        if (miso_receive_sclk)
                            count2 <= count2 + 4'd1;
                    end
                    else
                        count2 <= 4'd0;
                end
                else begin
                    if (miso_receive_sclk) begin
                        if (count3 == 4'd0)
                            count3 <= 4'd7;
                        else
                            count3 <= count3 - 4'd1;
                    end
                end
            end
        end
    end

    // MISO Capture Logic (not gated by !ss so the 8th bit is captured cleanly)
    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn)
            temp <= 8'b0;
        else begin
            if (mode_1_2) begin
                if (lsbfe) begin
                    if (count2 <= 4'd7 && miso_receive_sclk0)
                        temp[count2[2:0]] <= miso;
                end
                else begin
                    if (miso_receive_sclk0)
                        temp[count3[2:0]] <= miso;
                end
            end
            else begin
                if (lsbfe) begin
                    if (count2 <= 4'd7 && miso_receive_sclk)
                        temp[count2[2:0]] <= miso;
                end
                else begin
                    if (miso_receive_sclk)
                        temp[count3[2:0]] <= miso;
                end
            end
        end
    end

endmodule