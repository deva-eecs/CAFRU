`timescale 1ns / 1ps

module tb_soc_top;

    reg clk;
    reg sys_rst_n;
    wire bottleneck_warn;
    wire [7:0] gpio_out;
    wire uart_tx;

    // Instantiate Top System Under Test
    soc_top uut (
        .clk(clk),
        .sys_rst_n(sys_rst_n),
        .gpio_out(gpio_out),
        .uart_tx(uart_tx),
        .uart_rx(1'b1),
        .bottleneck_warn(bottleneck_warn)
    );

    // 50 MHz System Clock Generation (20 ns period)
    always #10 clk = ~clk;

    initial begin
        $dumpfile("dec10.vcd");
        $dumpvars(0, tb_soc_top);

        clk = 0;
        sys_rst_n = 0;
        #100;
        sys_rst_n = 1;
        #200;

        // ---------------------------------------------------------------------
        // TEST 1: SOFT BOTTLENECK (Fault 4'd4) ON UART
        // ---------------------------------------------------------------------
        $display("[%0t ns] --- TEST 1: Injecting Soft Bottleneck (>32 cycles) on UART ---", $time);
        force uut.u_bus.m_wb_adr_i = 32'h4000_0000;
        force uut.u_bus.m_wb_cyc_i = 1'b1;
        force uut.u_bus.m_wb_stb_i = 1'b1;
        force uut.u_bus.s1_wb_ack_i = 1'b0;

        #800; // 40 cycles -> triggers bottleneck_warn, no reset

        release uut.u_bus.m_wb_adr_i;
        release uut.u_bus.m_wb_cyc_i;
        release uut.u_bus.m_wb_stb_i;
        release uut.u_bus.s1_wb_ack_i;
        #500;

        // ---------------------------------------------------------------------
        // TEST 2: HARD TIMEOUT (Fault 4'd1) ON GPIO
        // ---------------------------------------------------------------------
        $display("[%0t ns] --- TEST 2: Injecting Hard Timeout (>256 cycles) on GPIO ---", $time);
        force uut.u_bus.m_wb_adr_i = 32'h4001_0000;
        force uut.u_bus.m_wb_cyc_i = 1'b1;
        force uut.u_bus.m_wb_stb_i = 1'b1;
        force uut.u_bus.s2_wb_ack_i = 1'b0;

        #5200; // 260 cycles -> pulses rst_n_gpio low for 16 cycles

        release uut.u_bus.m_wb_adr_i;
        release uut.u_bus.m_wb_cyc_i;
        release uut.u_bus.m_wb_stb_i;
        release uut.u_bus.s2_wb_ack_i;
        #1000;

        // ---------------------------------------------------------------------
        // TEST 3: BUS ERROR (Fault 4'd2) ON TIMER DOMAIN
        // ---------------------------------------------------------------------
        $display("[%0t ns] --- TEST 3: Injecting Bus Error (wb_err) on Timer ---", $time);
        force uut.u_bus.m_wb_adr_i = 32'h4002_0004; // Timer address range
        force uut.u_bus.m_wb_cyc_i = 1'b1;
        force uut.u_bus.m_wb_stb_i = 1'b1;
        force uut.u_bus.m_wb_err_o = 1'b1;          // Force explicit Wishbone bus error

        #20; // Single clock cycle triggers instantaneous 4'd2 detection

        release uut.u_bus.m_wb_adr_i;
        release uut.u_bus.m_wb_cyc_i;
        release uut.u_bus.m_wb_stb_i;
        release uut.u_bus.m_wb_err_o;
        #1000; // Observe 16-cycle pulse on rst_n_timer

        // ---------------------------------------------------------------------
        // TEST 4: BUS ERROR (Fault 4'd2) ON UNMAPPED ADDRESS (CPU Reset)
        // ---------------------------------------------------------------------
        $display("[%0t ns] --- TEST 4: Injecting Unmapped Address Bus Error ---", $time);
        force uut.u_bus.m_wb_adr_i = 32'h9000_0000; // Unmapped address (triggers wb_err naturally)
        force uut.u_bus.m_wb_cyc_i = 1'b1;
        force uut.u_bus.m_wb_stb_i = 1'b1;

        #40; // Bus interconnect asserts m_wb_err_o -> triggers rst_n_cpu

        release uut.u_bus.m_wb_adr_i;
        release uut.u_bus.m_wb_cyc_i;
        release uut.u_bus.m_wb_stb_i;
        #1000;

        // ---------------------------------------------------------------------
        // TEST 5: CORE EXCEPTION TRAP (Fault 4'd3)
        // ---------------------------------------------------------------------
        $display("[%0t ns] --- TEST 5: Injecting PicoRV32 Core Trap ---", $time);
        force uut.core_trap = 1'b1;

        #20; // 1 cycle triggers 4'd3 detection and pulses rst_n_cpu low

        release uut.core_trap;
        #1000;

        $display("[%0t ns] --- ALL 5 VERIFICATION SCENARIOS COMPLETE ---", $time);
        $finish;
    end

endmodule
