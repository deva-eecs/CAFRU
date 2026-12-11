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

    // 50 MHz System Clock Generation
    always #10 clk = ~clk;

    
    initial begin
    $dumpfile("novemberlastfile.vcd");
    $dumpvars(0, tb_soc_top);

    clk = 0;
    sys_rst_n = 0;
    #100;
    sys_rst_n = 1;
    #200;

    // --- TEST 1: SOFT BOTTLENECK (Verify 1-cycle spike on bottleneck_warn) ---
    $display("Injecting Soft Bottleneck on UART...");
    // Force UART bus cycle active and block ACK
    force uut.u_bus.m_wb_adr_i = 32'h4000_0000; // Force UART Address Range
    force uut.u_bus.m_wb_cyc_i = 1'b1;
    force uut.u_bus.m_wb_stb_i = 1'b1;
    force uut.u_bus.s1_wb_ack_i = 1'b0;

    // Wait 40 cycles (40 * 20ns = 800ns) -> Pass 32-cycle threshold
    #800; 

    // Release forces
    release uut.u_bus.m_wb_adr_i;
    release uut.u_bus.m_wb_cyc_i;
    release uut.u_bus.m_wb_stb_i;
    release uut.u_bus.s1_wb_ack_i;

    #500;

    // --- TEST 2: HARD TIMEOUT ON GPIO (Verify rst_n_gpio pulse) ---
    $display("Injecting Hard Timeout on GPIO...");
    force uut.u_bus.m_wb_adr_i = 32'h4001_0000; // Force GPIO Address Range (0x4001_xxxx)
    force uut.u_bus.m_wb_cyc_i = 1'b1;
    force uut.u_bus.m_wb_stb_i = 1'b1;
    force uut.u_bus.s2_wb_ack_i = 1'b0; // Block GPIO ACK

    // Wait > 256 cycles (260 * 20ns = 5200ns)
    #5200;

    release uut.u_bus.m_wb_adr_i;
    release uut.u_bus.m_wb_cyc_i;
    release uut.u_bus.m_wb_stb_i;
    release uut.u_bus.s2_wb_ack_i;

    #2000;
    $finish;
end
    
    //
//    // =========================================================================
//    // MAIN VERIFICATION SUITE (ALL SCENARIOS IN ONE TESTBENCH)
//    // =========================================================================
//    initial begin
//        // Setup Waveform Dumping for GTKWave
//        $dumpfile("tb_soc_top.vcd");
//        $dumpvars(0, tb_soc_top);
//
//        // --- STEP 0: System Power-On Reset ---
//        clk = 0;
//        sys_rst_n = 0;
//        #100;
//        sys_rst_n = 1;
//        #200;
//
//        // ---------------------------------------------------------------------
//        // SCENARIO 1: Baseline Normal Operation
//        // ---------------------------------------------------------------------
//        $display("[%0t ns] --- SCENARIO 1: Testing Normal Bus Transactions ---", $time);
//        #1000;
//        // Verify: uut.u_cafru.fault_valid == 0
//
//        // ---------------------------------------------------------------------
//        // SCENARIO 2: Soft Performance Bottleneck Injection (Stall > 32 cycles)
//        // ---------------------------------------------------------------------
//        $display("[%0t ns] --- SCENARIO 2: Injecting Soft Bottleneck (>32 cycles) ---", $time);
//        
//        // Force the UART peripheral stub to delay ACK for 40 cycles
//        force uut.u_bus.s1_wb_ack_i = 1'b0;
//        #800; // Hold ACK low for 40 clock cycles (40 * 20ns = 800ns)
//        release uut.u_bus.s1_wb_ack_i;
//        
//        #500;
//        // Verify: bottleneck_warn pulses high, rst_n_uart stays 1'b1 (NO RESET)
//
//        // ---------------------------------------------------------------------
//        // SCENARIO 3: Hard Bus Timeout & Localized Reset Isolation (Stall > 256 cycles)
//        // ---------------------------------------------------------------------
//        $display("[%0t ns] --- SCENARIO 3: Injecting GPIO Hard Timeout (>256 cycles) ---", $time);
//        
//        // Force GPIO slave ACK low indefinitely to trigger hard timeout
//        force uut.u_bus.s2_wb_ack_i = 1'b0;
//        #6000; // Wait past 256 clock cycles (256 * 20ns = 5120ns)
//        release uut.u_bus.s2_wb_ack_i;
//
//        #1000;
//        // Verify: rst_n_gpio drops LOW for 16 cycles while rst_n_cpu & rst_n_uart stay HIGH[cite: 1, 2]
//
//        // ---------------------------------------------------------------------
//        // SCENARIO 4: CPU Exception Trap Recovery
//        // ---------------------------------------------------------------------
//        $display("[%0t ns] --- SCENARIO 4: Injecting Core Execution Trap ---", $time);
//        
//        // Force CPU trap flag high for 1 clock cycle
//        force uut.core_trap = 1'b1;
//        #20;
//        release uut.core_trap;
//
//        #1000;
//        // Verify: rst_n_cpu pulses LOW for 16 cycles to reboot processor core[cite: 1, 2]
//
//        $display("[%0t ns] --- ALL TEST SCENARIOS COMPLETED SUCCESSFULLY ---", $time);
//        $finish;
//    end
//
endmodule
