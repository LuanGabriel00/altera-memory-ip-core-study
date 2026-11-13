module fifo_circular_top
#(parameter integer DEPTH = 8, parameter AW  = $clog2(DEPTH))

(
   input  wire       clk_i,
   input  wire       rst_i,
   input  wire       clr_i,
   input  wire       wr_en_i,
   input  wire [7:0] data_i,
   input  wire       rd_en_i,
   output wire [7:0] data_o,
   output wire       empty_o,
   output wire       full_o
);

    //localparam integer AW = $clog2(DEPTH);
   (* ramstyle = "MLAB" *)
    reg [7:0]    mem [0:DEPTH-1];
    reg [AW-1:0] wr_ptr, rd_ptr;
    reg [AW:0]   count;

    assign empty_o = (count == 0);
    assign full_o  = (count == DEPTH);
    assign data_o  =  mem[rd_ptr];          // show-ahead

    wire do_wr = wr_en_i && !full_o;
    wire do_rd = rd_en_i && !empty_o;

    always @(posedge clk_i or posedge rst_i) begin
        if (rst_i) begin
            wr_ptr <= {AW{1'b0}};
            rd_ptr <= {AW{1'b0}};
            count  <= {(AW+1){1'b0}};
        end
        else if (clr_i) begin
            wr_ptr <= {AW{1'b0}};
            rd_ptr <= {AW{1'b0}};
            count  <= {(AW+1){1'b0}};
        end
        else if (do_wr && do_rd) begin
            mem[wr_ptr] <= data_i;
            wr_ptr      <= wr_ptr + 1'b1;
            rd_ptr      <= rd_ptr + 1'b1;
        end
        else if (do_wr) begin
            mem[wr_ptr] <= data_i;
            wr_ptr      <= wr_ptr + 1'b1;
            count       <= count + 1'b1;
        end
        else if (do_rd) begin
            rd_ptr <= rd_ptr + 1'b1;
            count  <= count - 1'b1;
        end
    end

endmodule
