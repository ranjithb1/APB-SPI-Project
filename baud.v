
module baud_rate_generator (
    input         PCLK,
    input         PRESET_n,
    input         ss_i,
    input         cpha_i,
    input         cpol_i,
    input         spiswai_i,
    input  [1:0]  spi_mode_i,
    input  [2:0]  sppr_i,
    input  [2:0]  spr_i,
    output reg    sclk_o,
    output reg    miso_receive_sclk_o,
    output reg    miso_receive_sclk0_o,
    output reg    mosi_send_sclk_o,
    output reg    mosi_send_sclk0_o,
    output [11:0] baudratedivisor_o
);

    reg  [11:0] count_s;
    wire        pre_sclk_s;
    wire [11:0] half_baud_s;

    assign baudratedivisor_o = (sppr_i + 4'd1) * (12'd1 << (spr_i + 4'd1));
    assign pre_sclk_s        = cpol_i ? 1'b1 : 1'b0;
    assign half_baud_s       = baudratedivisor_o >> 1;

    // SCLK Generation
    always @(posedge PCLK or negedge PRESET_n) begin
        if (!PRESET_n) begin
            count_s <= 12'b0;
            sclk_o  <= pre_sclk_s;
        end
        else if (!ss_i && !spiswai_i && (spi_mode_i == 2'b00 || spi_mode_i == 2'b01)) begin
            if (count_s == half_baud_s - 12'd1) begin
                count_s <= 12'b0;
                sclk_o  <= ~sclk_o;
            end
            else begin
                count_s <= count_s + 12'd1;
                sclk_o  <= sclk_o;
            end
        end
        else begin
            sclk_o  <= pre_sclk_s;
            count_s <= 12'b0;
        end
    end

    // MISO Receive SCLK Flags
    always @(posedge PCLK or negedge PRESET_n) begin
        if (!PRESET_n) begin
            miso_receive_sclk0_o <= 1'b0;
            miso_receive_sclk_o  <= 1'b0;
        end
        else begin
            miso_receive_sclk0_o <= 1'b0;
            miso_receive_sclk_o  <= 1'b0;

            if (!ss_i && !spiswai_i && (spi_mode_i == 2'b00 || spi_mode_i == 2'b01)) begin
                if ((!cpha_i && cpol_i) || (cpha_i && !cpol_i)) begin
                    if (sclk_o && (half_baud_s != 12'd0) && (count_s == half_baud_s - 12'd1))
                        miso_receive_sclk0_o <= 1'b1;
                end
                else begin
                    if (!sclk_o && (half_baud_s != 12'd0) && (count_s == half_baud_s - 12'd1))
                        miso_receive_sclk_o <= 1'b1;
                end
            end
        end
    end

    // MOSI Send SCLK Flags (fixed: !sclk_o for Mode 1/2, sclk_o for Mode 0/3)
    always @(posedge PCLK or negedge PRESET_n) begin
        if (!PRESET_n) begin
            mosi_send_sclk0_o <= 1'b0;
            mosi_send_sclk_o  <= 1'b0;
        end
        else begin
            mosi_send_sclk0_o <= 1'b0;
            mosi_send_sclk_o  <= 1'b0;

            if (!ss_i && !spiswai_i && (spi_mode_i == 2'b00 || spi_mode_i == 2'b01)) begin
                if ((!cpha_i && cpol_i) || (cpha_i && !cpol_i)) begin
                    if (!sclk_o && (count_s == (half_baud_s == 12'd1 ? 12'd0 : (half_baud_s - 12'd2))))
                        mosi_send_sclk0_o <= 1'b1;
                end
                else begin
                    if (sclk_o && (count_s == (half_baud_s == 12'd1 ? 12'd0 : (half_baud_s - 12'd2))))
                        mosi_send_sclk_o <= 1'b1;
                end
            end
        end
    end

endmodule