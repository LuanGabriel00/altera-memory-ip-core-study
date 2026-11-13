`timescale 1ns/1ps
//============================================================
// fifo_tb.v - FIFO show-ahead - auto-verificavel
//============================================================
module fifo_tb;

    localparam integer CLK_PERIOD = 20;
    localparam integer DEPTH      = 8;

    //---- sinais do testbench ----
    reg        clk_tb, rst_tb, clr_tb, wr_en_tb, rd_en_tb;
    reg  [7:0] data_i_tb;
    wire [7:0] data_o_tb;
    wire       empty_tb, full_tb;

    //---- modelo de referencia ----
    reg  [7:0] model_tb [0:DEPTH-1];
    integer    m_head_tb, m_count_tb;

    integer    errs_tb, n_tb, pre_head_tb, pre_count_tb, cycle_tb;
    reg  [7:0] b_tb;

    fifo #(.DEPTH(DEPTH)) dut 
	(
        .clk_i   (clk_tb),
        .rst_i   (rst_tb),
        .clr_i   (clr_tb),
        .wr_en_i (wr_en_tb),
        .data_i  (data_i_tb),
        .rd_en_i (rd_en_tb),
        .data_o  (data_o_tb),
        .empty_o (empty_tb),
        .full_o  (full_tb)
    );

    initial 
	begin 
		clk_tb = 1'b0; 
		forever #(CLK_PERIOD/2) clk_tb = ~clk_tb; 
	end

    //========================================================
    // encerramento
    //========================================================
    task end_sim;
        begin
            $display("");
            if (errs_tb == 0) $display("[RESULTADO] FIFO OK");
            else              $display("[RESULTADO] %0d FALHA(S)", errs_tb);
            $display("[INFO] parada em %0t ns - use 'run -continue' para retomar", $time);
            $stop;
        end
    endtask

    //========================================================
    // modelo
    //========================================================
    task model_clear;
        begin m_head_tb = 0; m_count_tb = 0; end
    endtask

    task model_push(input [7:0] v);
        begin
            model_tb[(m_head_tb + m_count_tb) % DEPTH] = v;
            m_count_tb = m_count_tb + 1;
        end
    endtask

    task model_pop;
        begin
            m_head_tb  = (m_head_tb + 1) % DEPTH;
            m_count_tb = m_count_tb - 1;
        end
    endtask

    //========================================================
    // invariantes verificadas apos cada operacao
    //========================================================
    task check_state(input [8*24-1:0] ctx);
        begin
            #1;
            if (empty_tb !== (m_count_tb == 0)) begin
                $display("[ FAIL ] [%0s] empty=%b count=%0d", ctx, empty_tb, m_count_tb);
                errs_tb = errs_tb + 1;
            end
            if (full_tb !== (m_count_tb == DEPTH)) begin
                $display("[ FAIL ] [%0s] full=%b count=%0d", ctx, full_tb, m_count_tb);
                errs_tb = errs_tb + 1;
            end
            if (m_count_tb > 0 && data_o_tb !== model_tb[m_head_tb]) begin
                $display("[ FAIL ] [%0s] head=0x%h esperado 0x%h",
                         ctx, data_o_tb, model_tb[m_head_tb]);
                errs_tb = errs_tb + 1;
            end
        end
    endtask

    //========================================================
    // operacoes
    //========================================================
    task push(input [7:0] v);
        begin
            @(negedge clk_tb);
            wr_en_tb = 1'b1; data_i_tb = v;
            @(negedge clk_tb);
            wr_en_tb = 1'b0; data_i_tb = 8'h00;
            if (m_count_tb < DEPTH) model_push(v);   // DUT ignora quando cheia
            check_state("[ push ]");
        end
    endtask

    task pop_head;
        begin
            @(negedge clk_tb);
            rd_en_tb = 1'b1;
            @(negedge clk_tb);
            rd_en_tb = 1'b0;
            if (m_count_tb > 0) model_pop;           // DUT ignora quando vazia
            check_state("[ pop ]");
        end
    endtask

    task pop_expect(input [7:0] exp);
        begin
            if (m_count_tb == 0) begin
                $display("[ FAIL ] pop_expect em fila vazia");
                errs_tb = errs_tb + 1;
            end
            else if (data_o_tb !== exp) begin
                $display("[ FAIL ] pop_expect: head=0x%h esperado 0x%h", data_o_tb, exp);
                errs_tb = errs_tb + 1;
            end
            pop_head;
        end
    endtask

    task push_pop_sim(input [7:0] v);
        begin
            pre_head_tb  = m_head_tb;
            pre_count_tb = m_count_tb;
            @(negedge clk_tb);
            wr_en_tb = 1'b1; rd_en_tb = 1'b1; data_i_tb = v;
            @(negedge clk_tb);
            wr_en_tb = 1'b0; rd_en_tb = 1'b0; data_i_tb = 8'h00;

            // a decisao usa o count ANTERIOR (logica combinacional do DUT)
            if (pre_count_tb > 0) begin              // do_rd exige !empty
                m_head_tb  = (pre_head_tb + 1) % DEPTH;
                m_count_tb = pre_count_tb - 1;
            end
            if (pre_count_tb < DEPTH) begin          // do_wr exige !full
                model_tb[(pre_head_tb + pre_count_tb) % DEPTH] = v;
                m_count_tb = m_count_tb + 1;
            end
            check_state("[ sim ]");
        end
    endtask

    task fill_to_full;
        begin
            n_tb = 0;
            while (full_tb !== 1'b1 && n_tb <= DEPTH + 2) begin
                push(8'h40 + n_tb);
                n_tb = n_tb + 1;
            end
            if (full_tb !== 1'b1) begin
                $display("[ FAIL ] full nao subiu apos %0d pushes", n_tb);
                errs_tb = errs_tb + 1;
            end
            else $display("[  ok  ] full=1 com %0d bytes", m_count_tb);
        end
    endtask

    task drain_all;
        begin
            n_tb = 0;
            while (empty_tb !== 1'b1 && n_tb <= DEPTH + 2) begin
                pop_head;
                n_tb = n_tb + 1;
            end
            if (empty_tb !== 1'b1) begin
                $display("[ FAIL ] empty nao subiu apos %0d pops", n_tb);
                errs_tb = errs_tb + 1;
            end
            else $display("[  ok  ] empty=1 apos drenar %0d bytes", n_tb);
        end
    endtask

    //========================================================
    initial begin
        errs_tb = 0; rst_tb = 1'b1; clr_tb = 1'b0;
        wr_en_tb = 1'b0; rd_en_tb = 1'b0; data_i_tb = 8'h00;
        model_clear;

        repeat (5) @(posedge clk_tb);
        rst_tb = 1'b0;
        repeat (2) @(posedge clk_tb);

        $display("");
        $display("=== [1] estado apos reset ===");
        check_state("reset");
        if (empty_tb === 1'b1 && full_tb === 1'b0) $display("[  ok  ] empty=1 full=0");
        else begin $display("[ FAIL ] estado inicial"); errs_tb = errs_tb + 1; end

        $display("");
        $display("=== [2] show-ahead ===");
        push(8'h11);
        if (empty_tb === 1'b0) $display("[  ok  ] empty=0 apos push");
        else begin $display("[ FAIL ] empty apos push"); errs_tb = errs_tb + 1; end
        push(8'h22);
        push(8'h33);
        if (data_o_tb === 8'h11) $display("[  ok  ] head=0x11 com 3 bytes");
        else begin $display("[ FAIL ] head=0x%h", data_o_tb); errs_tb = errs_tb + 1; end

        $display("");
        $display("=== [3] ordem de leitura ===");
        pop_expect(8'h11);
        pop_expect(8'h22);
        pop_expect(8'h33);
        if (empty_tb === 1'b1) $display("[  ok  ] ordem preservada, fila vazia");
        else begin $display("[ FAIL ] fila nao esvaziou"); errs_tb = errs_tb + 1; end

        $display("");
        $display("=== [4] enche ate full (dinamico) ===");
        fill_to_full;

        $display("");
        $display("=== [5] push com fila cheia e ignorado ===");
        b_tb = data_o_tb;
        push(8'hEE);
        if (data_o_tb === b_tb) $display("[  ok  ] head inalterada (0x%h)", b_tb);
        else begin $display("[ FAIL ] head mudou para 0x%h", data_o_tb); errs_tb = errs_tb + 1; end
        if (full_tb === 1'b1) $display("[  ok  ] full continua alto");
        else begin $display("[ FAIL ] full caiu"); errs_tb = errs_tb + 1; end

        $display("");
        $display("=== [6] drena tudo (dinamico) ===");
        drain_all;

        $display("");
        $display("=== [7] leitura em fila vazia nao move ponteiro ===");
        pop_head; pop_head;
        if (empty_tb === 1'b1) $display("[  ok  ] fila permanece vazia");
        else begin $display("[ FAIL ] estado apos pops em vazio"); errs_tb = errs_tb + 1; end

        $display("");
        $display("=== [8] escrita e leitura simultaneas (fila parcial) ===");
        push(8'hA1);
        push(8'hA2);
        push_pop_sim(8'hA3);          // consome A1, insere A3 -> fila: A2, A3
        pop_expect(8'hA2);
        pop_expect(8'hA3);
        if (empty_tb === 1'b1) $display("[  ok  ] head avancou e A3 entrou no fim");
        else begin $display("[ FAIL ] simultaneo desbalanceou"); errs_tb = errs_tb + 1; end

        $display("");
        $display("=== [9] push com fila cheia + pop simultaneo ===");
        drain_all;
        fill_to_full;                 // 0x40..0x47, head=0x40
        push_pop_sim(8'hEE);          // push descartado, 0x40 sai
        if (data_o_tb === 8'h41) $display("[  ok  ] head=0x41 (push em cheio descartado)");
        else begin $display("[ FAIL ] head=0x%h esperado 0x41", data_o_tb); errs_tb = errs_tb + 1; end
        if (full_tb === 1'b0) $display("[  ok  ] full caiu (pop abriu espaco)");
        else begin $display("[ FAIL ] full continua alto"); errs_tb = errs_tb + 1; end
        drain_all;

        $display("");
        $display("=== [10] clear ===");
        push(8'h77);
        push(8'h88);
        @(negedge clk_tb); clr_tb = 1'b1;
        @(negedge clk_tb); clr_tb = 1'b0;
        model_clear;
        check_state("clear");
        if (empty_tb === 1'b1) $display("[  ok  ] clear esvazia fifo");
        else begin $display("[ FAIL ] clear nao esvaziou"); errs_tb = errs_tb + 1; end

        $display("");
        $display("=== [11] wrap-around dos ponteiros ===");
        for (cycle_tb = 0; cycle_tb < 3; cycle_tb = cycle_tb + 1) begin
            fill_to_full;
            drain_all;
        end
        if (errs_tb == 0) $display("[  ok  ] 3 ciclos completos sem divergencia");

        end_sim;
    end

endmodule
