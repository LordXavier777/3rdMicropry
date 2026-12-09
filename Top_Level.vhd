-- MODULO: Top_Level.vhd
-- DESCRIPCION: Integra los 7 modulos del sistema (PC, ROM, IR, CU, Registry,
--              ALU con doble salida y RAM) siguiendo el flujo directo:
--              PC -> ROM -> IR -> CU -> ALU -> RAM -> CU -> Salidas.

LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
USE ieee.numeric_std.ALL;

ENTITY Top_Level IS
    GENERIC (
        CLK_FREQ : INTEGER := 50_000_000 -- 50 MHz (tal cual el clock de la FPGA)
    );
    PORT (
        clk           : IN  STD_LOGIC;
        rst_n         : IN  STD_LOGIC;
        sw_luz        : IN  STD_LOGIC;
        sw_vent       : IN  STD_LOGIC;
        sw_modo       : IN  STD_LOGIC; -- '0': Manual, '1': Automatico
        out_luz       : OUT STD_LOGIC;
        out_vent      : OUT STD_LOGIC;
        debug_pc      : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
        debug_ir      : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
        debug_alu_res : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
        debug_zero    : OUT STD_LOGIC
    );
END Top_Level;

ARCHITECTURE structural OF Top_Level IS

    COMPONENT PC IS
        PORT (
            clk     : IN  STD_LOGIC;
            rst_n   : IN  STD_LOGIC;
            pc_inc  : IN  STD_LOGIC;
            pc_load : IN  STD_LOGIC;
            data_in : IN  STD_LOGIC_VECTOR(7 DOWNTO 0);
            pc_out  : OUT STD_LOGIC_VECTOR(7 DOWNTO 0)
        );
    END COMPONENT;

    COMPONENT ROM IS
        PORT (
            address  : IN  STD_LOGIC_VECTOR(7 DOWNTO 0);
            data_out : OUT STD_LOGIC_VECTOR(7 DOWNTO 0)
        );
    END COMPONENT;

    COMPONENT IR IS
        PORT (
            clk      : IN  STD_LOGIC;
            rst_n    : IN  STD_LOGIC;
            load_en  : IN  STD_LOGIC;
            data_in  : IN  STD_LOGIC_VECTOR(7 DOWNTO 0);
            data_out : OUT STD_LOGIC_VECTOR(7 DOWNTO 0)
        );
    END COMPONENT;

    COMPONENT CU IS
        PORT (
            clk         : IN  STD_LOGIC;
            rst_n       : IN  STD_LOGIC;
            ir_data     : IN  STD_LOGIC_VECTOR(7 DOWNTO 0);
            pc_curr     : IN  STD_LOGIC_VECTOR(7 DOWNTO 0);
            sw_sync     : IN  STD_LOGIC_VECTOR(2 DOWNTO 0);
            alu_zero    : IN  STD_LOGIC;
            ram_data_in : IN  STD_LOGIC_VECTOR(7 DOWNTO 0);
            sec_flag    : IN  STD_LOGIC;
            pc_inc      : OUT STD_LOGIC;
            pc_load     : OUT STD_LOGIC;
            pc_target   : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
            ir_load     : OUT STD_LOGIC;
            alu_op_a    : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
            alu_op_b    : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
            alu_sel     : OUT STD_LOGIC_VECTOR(2 DOWNTO 0);
            ram_we      : OUT STD_LOGIC;
            ram_addr    : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
            timer_rst   : OUT STD_LOGIC;
            out_luz     : OUT STD_LOGIC;
            out_vent    : OUT STD_LOGIC
        );
    END COMPONENT;

    COMPONENT Registry IS
        PORT (
            clk       : IN  STD_LOGIC;
            rst_n     : IN  STD_LOGIC;
            reg_we    : IN  STD_LOGIC;
            sel_a     : IN  STD_LOGIC_VECTOR(1 DOWNTO 0);
            sel_b     : IN  STD_LOGIC_VECTOR(1 DOWNTO 0);
            data_in   : IN  STD_LOGIC_VECTOR(7 DOWNTO 0);
            reg_a_out : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
            reg_b_out : OUT STD_LOGIC_VECTOR(7 DOWNTO 0)
        );
    END COMPONENT;

    COMPONENT ALU IS
        PORT (
            A           : IN  STD_LOGIC_VECTOR(7 DOWNTO 0);
            B           : IN  STD_LOGIC_VECTOR(7 DOWNTO 0);
            ALU_Sel     : IN  STD_LOGIC_VECTOR(2 DOWNTO 0);
            Result_Luz  : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
            Result_Vent : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
            Zero        : OUT STD_LOGIC
        );
    END COMPONENT;

    COMPONENT RAM IS
        PORT (
            clk      : IN  STD_LOGIC;
            ram_we   : IN  STD_LOGIC;
            address  : IN  STD_LOGIC_VECTOR(7 DOWNTO 0);
            data_in  : IN  STD_LOGIC_VECTOR(7 DOWNTO 0);
            data_out : OUT STD_LOGIC_VECTOR(7 DOWNTO 0)
        );
    END COMPONENT;

    -- Buses internos
    SIGNAL pc_to_rom     : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL pc_target_s   : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL pc_inc_s      : STD_LOGIC;
    SIGNAL pc_load_s     : STD_LOGIC;
    SIGNAL rom_data_out  : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL ir_out        : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL ir_load_s     : STD_LOGIC;
    SIGNAL alu_op_a_s    : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL alu_op_b_s    : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL alu_sel_s     : STD_LOGIC_VECTOR(2 DOWNTO 0);
    SIGNAL alu_res_luz   : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL alu_res_vent  : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL alu_zero_s    : STD_LOGIC;
    SIGNAL ram_we_s      : STD_LOGIC;
    SIGNAL ram_addr_s    : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL ram_din_s     : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL ram_data_out  : STD_LOGIC_VECTOR(7 DOWNTO 0);

    -- Señales para solucionar la metaestabilidad y temporizador de 1 s
    SIGNAL sw_sync_1     : STD_LOGIC_VECTOR(2 DOWNTO 0);
    SIGNAL sw_sync_2     : STD_LOGIC_VECTOR(2 DOWNTO 0);
    SIGNAL timer_cnt     : INTEGER RANGE 0 TO CLK_FREQ;
    SIGNAL timer_rst_s   : STD_LOGIC;
    SIGNAL sec_flag      : STD_LOGIC;

BEGIN

    -- 1. Instanciación de los 7 modulos internos
    U_PC : PC
        PORT MAP (
            clk     => clk,
            rst_n   => rst_n,
            pc_inc  => pc_inc_s,
            pc_load => pc_load_s,
            data_in => pc_target_s,
            pc_out  => pc_to_rom
        );

    U_ROM : ROM
        PORT MAP (
            address  => pc_to_rom,
            data_out => rom_data_out
        );

    U_IR : IR
        PORT MAP (
            clk      => clk,
            rst_n    => rst_n,
            load_en  => ir_load_s,
            data_in  => rom_data_out,
            data_out => ir_out
        );

    U_CU : CU
        PORT MAP (
            clk         => clk,
            rst_n       => rst_n,
            ir_data     => ir_out,
            pc_curr     => pc_to_rom,
            sw_sync     => sw_sync_2,
            alu_zero    => alu_zero_s,
            ram_data_in => ram_data_out,
            sec_flag    => sec_flag,
            pc_inc      => pc_inc_s,
            pc_load     => pc_load_s,
            pc_target   => pc_target_s,
            ir_load     => ir_load_s,
            alu_op_a    => alu_op_a_s,
            alu_op_b    => alu_op_b_s,
            alu_sel     => alu_sel_s,
            ram_we      => ram_we_s,
            ram_addr    => ram_addr_s,
            timer_rst   => timer_rst_s,
            out_luz     => out_luz,
            out_vent    => out_vent
        );

  
    U_REGS : Registry     -- Banco de registros
        PORT MAP (
            clk       => clk,
            rst_n     => rst_n,
            reg_we    => '0', --inactivo: reg_we = '0'
            sel_a     => ir_out(3 DOWNTO 2),
            sel_b     => ir_out(1 DOWNTO 0),
            data_in   => alu_res_luz,
            reg_a_out => OPEN,
            reg_b_out => OPEN
        );

    U_ALU : ALU
        PORT MAP (
            A           => alu_op_a_s,
            B           => alu_op_b_s,
            ALU_Sel     => alu_sel_s,
            Result_Luz  => alu_res_luz,
            Result_Vent => alu_res_vent,
            Zero        => alu_zero_s
        );

    
    ram_din_s <= alu_res_vent WHEN ram_addr_s(0) = '1' ELSE alu_res_luz; -- Seleccion de las dos salidas de la ALU segun la dirección de RAM (0 = Luz, 1 = Vent)

    U_RAM : RAM
        PORT MAP (
            clk      => clk,
            ram_we   => ram_we_s,
            address  => ram_addr_s,
            data_in  => ram_din_s,
            data_out => ram_data_out
        );

    
    PROCESS (clk, rst_n)   -- 2. Sincronizador de doble flip-flop para switches externos
    BEGIN
        IF rst_n = '0' THEN
            sw_sync_1 <= (OTHERS => '0');
            sw_sync_2 <= (OTHERS => '0');
        ELSIF rising_edge(clk) THEN
            sw_sync_1 <= sw_modo & sw_vent & sw_luz;
            sw_sync_2 <= sw_sync_1;
        END IF;
    END PROCESS;

    -- 3. Temporizador hardware de 1 segundo
    PROCESS (clk, rst_n)
    BEGIN
        IF rst_n = '0' THEN
            timer_cnt <= 0;
            sec_flag  <= '0';
        ELSIF rising_edge(clk) THEN
            IF timer_rst_s = '1' THEN
                timer_cnt <= 0;
                sec_flag  <= '0';
            ELSIF timer_cnt = CLK_FREQ - 1 THEN
                timer_cnt <= 0;
                sec_flag  <= '1';
            ELSE
                timer_cnt <= timer_cnt + 1;
                sec_flag  <= '0';
            END IF;
        END IF;
    END PROCESS;

    -- 4. Puertos de depuración 
    debug_pc      <= pc_to_rom;
    debug_ir      <= ir_out;
    debug_alu_res <= alu_res_vent(3 DOWNTO 0) & alu_res_luz(3 DOWNTO 0);
    debug_zero    <= alu_zero_s;

END structural;
