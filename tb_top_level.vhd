-- MODULO: tb_Top_Level.vhd
-- DESCRIPCION: Banco de pruebas para el microcontrolador RISC de 8 bits.
--              Verifica reset, modo manual (4 combinaciones), ciclo completo
--              del modo automatico (7 pasos = 16 s simulados) y retorno a manual.
-- ESCALA DE TIEMPO: CLK_PERIOD = 20 ns (50 MHz), CLK_FREQ = 50 -> 1 s = 1 us.

LIBRARY ieee;
USE ieee.std_logic_1164.ALL;

ENTITY tb_top_level IS
    
END tb_top_level;

ARCHITECTURE sim OF tb_top_level IS

    COMPONENT Top_Level IS -- Declaracion del DUT
        GENERIC (
            CLK_FREQ : INTEGER := 50_000_000
        );
        PORT (
            clk           : IN  STD_LOGIC;
            rst_n         : IN  STD_LOGIC;
            sw_luz        : IN  STD_LOGIC;
            sw_vent       : IN  STD_LOGIC;
            sw_modo       : IN  STD_LOGIC;
            out_luz       : OUT STD_LOGIC;
            out_vent      : OUT STD_LOGIC;
            debug_pc      : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
            debug_ir      : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
            debug_alu_res : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
            debug_zero    : OUT STD_LOGIC
        );
    END COMPONENT;

    -- Constantes de simulacion
    CONSTANT CLK_PERIOD   : TIME    := 20 ns; -- 50 MHz
    CONSTANT SIM_CLK_FREQ : INTEGER := 50;    -- 50 ciclos * 20 ns = 1 us por "segundo"

    -- Señales virtuales
    SIGNAL tb_clk           : STD_LOGIC := '0';
    SIGNAL tb_rst_n         : STD_LOGIC := '0';
    SIGNAL tb_sw_luz        : STD_LOGIC := '0';
    SIGNAL tb_sw_vent       : STD_LOGIC := '0';
    SIGNAL tb_sw_modo       : STD_LOGIC := '0';

    SIGNAL tb_out_luz       : STD_LOGIC;
    SIGNAL tb_out_vent      : STD_LOGIC;
    SIGNAL tb_debug_pc      : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL tb_debug_ir      : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL tb_debug_alu_res : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL tb_debug_zero    : STD_LOGIC;

    SIGNAL sim_done         : BOOLEAN := FALSE;

BEGIN

   
    DUT : Top_Level
        GENERIC MAP (
            CLK_FREQ => SIM_CLK_FREQ   -- Instanciacion del Top_level con escala acelerada de temporizador
        )
        PORT MAP (
            clk           => tb_clk,
            rst_n         => tb_rst_n,
            sw_luz        => tb_sw_luz,
            sw_vent       => tb_sw_vent,
            sw_modo       => tb_sw_modo,
            out_luz       => tb_out_luz,
            out_vent      => tb_out_vent,
            debug_pc      => tb_debug_pc,
            debug_ir      => tb_debug_ir,
            debug_alu_res => tb_debug_alu_res,
            debug_zero    => tb_debug_zero
        );

 
    clk_process : PROCESS    -- Generador de reloj de 50 MHz 
    BEGIN
        WHILE NOT sim_done LOOP
            tb_clk <= '0';
            WAIT FOR CLK_PERIOD / 2;
            tb_clk <= '1';
            WAIT FOR CLK_PERIOD / 2;
        END LOOP;
        WAIT;
    END PROCESS;

    
    stim_proc : PROCESS
    BEGIN
        
        -- PRUEBA 1: Reset asincrono inicial (activo en bajo)
      
        tb_rst_n   <= '0';
        tb_sw_modo <= '0';
        tb_sw_luz  <= '0';
        tb_sw_vent <= '0';
        WAIT FOR 100 ns;

        tb_rst_n <= '1'; -- Libera reset: arranca en ROM[0] (Modo Manual)
        WAIT FOR 100 ns;

        
        -- PRUEBA 2: Modo Manual (sw_modo = '0') / Las 4 combinaciones
        
        -- 2A. Solo iluminacion encendida
        tb_sw_luz  <= '1';
        tb_sw_vent <= '0';
        WAIT FOR 400 ns;

        -- 2B. Solo ventilacion encendida
        tb_sw_luz  <= '0';
        tb_sw_vent <= '1';
        WAIT FOR 400 ns;

        -- 2C. Ambos encendidos
        tb_sw_luz  <= '1';
        tb_sw_vent <= '1';
        WAIT FOR 400 ns;

        -- 2D. Ambos apagados antes de entrar a automatico
        tb_sw_luz  <= '0';
        tb_sw_vent <= '0';
        WAIT FOR 400 ns;

        
        -- PRUEBA 3: Modo Automatico (sw_modo = '1') - Secuencia de 16 s
        --   ROM[2]: Vent=1, Luz=0 (2 us) | ROM[3]: Off (1 us)
        --   ROM[4]: Vent=0, Luz=1 (2 us) | ROM[5]: Off (2 us)
        --   ROM[6]: Vent=0, Luz=1 (1 us) | ROM[7]: Vent=1, Luz=0 (5 us)
        --   ROM[8]: Off (3 us) -> vuelve a ROM[0]
        
        tb_sw_modo <= '1';
        WAIT FOR 10 us; -- Recorre pasos 1 a 5 y entra al paso 6 (Vent 5 s)

                           
        tb_sw_modo <= '0';  -- Bajamos sw_modo a '0' y prendemos sw_luz a mitad de secuencia para
        tb_sw_luz  <= '1';  -- comprobar que la CU termina los 16 s sin interrupción y luego pasa a Manual
        
        WAIT FOR 9 us;  -- Termina pasos 6 y 7, salta a ROM[0] y enciende out_luz manual

        
        -- PRUEBA 4: Reset final
        
        tb_rst_n <= '0';
        WAIT FOR 100 ns;
        tb_rst_n <= '1';
        WAIT FOR 100 ns;

        sim_done <= TRUE;
        WAIT;
    END PROCESS;

END sim;
