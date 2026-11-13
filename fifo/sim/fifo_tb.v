module tb;

  reg         clk;
  reg  [15:0] din;
  wire [15:0] dout;
  reg  [15:0] rdata;
  wire        empty;
  reg         rd_en;
  reg         wr_en;
  wire        full;
  reg         rstn;
  reg         stop;
  integer     i;

  // Instância da FIFO (conectando os sinais)
  sync_fifo #(
      .DEPTH(8), 
      .DWIDTH(16)
  ) u_sync_fifo ( 
      .rstn(rstn),
      .clk(clk),
      .wr_en(wr_en),
      .rd_en(rd_en),
      .din(din),
      .dout(dout),
      .empty(empty),
      .full(full)
  );

  // Geração do Clock (Período de 20ns)
  always #10 clk = ~clk;

  // Bloco de Inicialização
  initial begin
    clk   <= 0;
    rstn  <= 0;
    wr_en <= 0;
    rd_en <= 0;
    din   <= 0;
    stop  <= 0;
    rdata <= 0;

    #50 rstn <= 1; // Libera o Reset após 50ns
  end

  // ==========================================
  // PROCESSO ESCRITOR (Writer)
  // ==========================================
  initial begin
    @(posedge rstn); // Espera o reset terminar
    @(posedge clk);

    for (i = 0; i < 20; i = i + 1) begin

      // Espera enquanto a FIFO estiver cheia
      while (full) begin
        wr_en <= 0; // Garante que a escrita está desligada
        $display("[%0t] FIFO is full, waiting...", $time);
        @(posedge clk);
      end

      // Define novos valores aleatórios
      wr_en <= $random % 2; // 0 ou 1
      din   <= $random;

      // $strobe imprime o valor DEPOIS que o <= faz efeito no clock atual
      $strobe("[%0t] Writer: iter=%0d | wr_en=%0b | din=0x%0h | full=%0b", $time, i, wr_en, din, full);

      @(posedge clk); // Aguarda a borda para efetivar a escrita
      wr_en <= 0;     // Desliga o Write Enable para o próximo ciclo
    end

    stop = 1;
    $display("[%0t] Writer finished generating data.", $time);
  end

  // ==========================================
  // PROCESSO LEITOR (Reader)
  // ==========================================
  initial begin
    @(posedge rstn); // Espera o reset terminar
    @(posedge clk);

    // Continua lendo enquanto o escritor não parar OU a fifo não estiver vazia
    while (!stop || !empty) begin
        
      // Se estiver vazia, aguarda sem fazer nada
      while (empty && !stop) begin
        rd_en <= 0;
        @(posedge clk);
      end

      if (!empty) begin
        rd_en <= $random % 2; // Decide aleatoriamente se vai ler neste ciclo
        
        $strobe("[%0t] Reader: rd_en=%0b | empty=%0b", $time, rd_en, empty);
        
        @(posedge clk); // Aguarda a borda (onde a FIFO processa o rd_en)
        
        if (rd_en) begin
            // Como a leitura é SÍNCRONA, o `dout` atualiza logo após a borda do clk.
            // O delay de #1 garante que não vamos capturar o dado velho.
            #1; 
            rdata = dout;
            $display("[%0t] ----> Read Valid! rdata=0x%0h", $time, rdata);
        end
        rd_en <= 0; // Desliga a leitura
      end else begin
        @(posedge clk);
      end
    end

    $display("[%0t] FIFO is drained and Writer is stopped. Finishing.", $time);
    #100 $finish; // Encerra a simulação
  end

endmodule