module fifo_top #(parameter DEPTH  = 8, parameter DWIDTH = 16)
(
    input  wire              rstn,  // Active low reset
    input  wire              clk,   // Clock
    input  wire              wr_en, // Write enable
    input  wire              rd_en, // Read enable
    input  wire [DWIDTH-1:0] din,   // Data written into FIFO
    output reg  [DWIDTH-1:0] dout,  // Data read from FIFO
    output wire              empty, // FIFO is empty when high
    output wire              full   // FIFO is full when high
);

  reg [$clog2(DEPTH)-1:0] wptr;     // Write address, wraps at DEPTH
  reg [$clog2(DEPTH)-1:0] rptr;     // Read address, wraps at DEPTH
  reg [$clog2(DEPTH):0]   count;    // Variable counter (Needs 1 extra bit for DEPTH)
  
  // Atributo para forçar os testes no Quartus (M9K, MLAB, etc)
  // (* ramstyle = "M9K" *)
  reg [DWIDTH-1 : 0]      fifo[0:DEPTH-1];  // Storage

  // Flags agora baseadas no contador
  assign empty = (count == 0);
  assign full  = (count == DEPTH);

  // Write side
  always @(posedge clk) begin
    if (!rstn) begin
      wptr <= 0;
    end else begin
      if (wr_en && !full) begin
        fifo[wptr] <= din;
        wptr <= wptr + 1'b1;
      end
    end
  end

  // Read side (Leitura Síncrona -> Ideal para inferir M9K)
  always @(posedge clk) begin
    if (!rstn) begin
      rptr <= 0;
      dout <= 0;
    end else begin
      if (rd_en && !empty) begin
        dout <= fifo[rptr];
        rptr <= rptr + 1'b1;
      end
    end
  end

  // Logic for the counter
  always @(posedge clk) begin
    if (!rstn) begin
      count <= 0;
    end else begin
      case ({wr_en && !full, rd_en && !empty})
        2'b10: count <= count + 1'b1; // Apenas escreve (soma 1)
        2'b01: count <= count - 1'b1; // Apenas lê (subtrai 1)
        // 2'b11 (Lê e escreve junto) ou 2'b00 (Nenhum) -> contador não muda
        default: count <= count; 
      endcase
    end
  end

endmodule