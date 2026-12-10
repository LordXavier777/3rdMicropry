--============================================================================
-- MÓDULO: CU.vhd
-- DESCRIPCIÓN: Unidad de Control pura (FSM de 7 estados).
--              Guarda las dos salidas de la ALU en RAM[0] (Luz) y RAM[1] (Vent),
--              las lee hacia las salidas físicas y controla el flujo del PC.
--============================================================================
LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
USE ieee.numeric_std.ALL;

ENTITY CU IS
    PORT (
        clk         : IN  STD_LOGIC;
        rst_n       : IN  STD_LOGIC;
        ir_data     : IN  STD_LOGIC_VECTOR(7 DOWNTO 0); -- Instrucción desde IR
        pc_curr     : IN  STD_LOGIC_VECTOR(7 DOWNTO 0); -- Dirección actual del PC
        sw_sync     : IN  STD_LOGIC_VECTOR(2 DOWNTO 0); -- (2)=modo, (1)=vent, (0)=luz
        alu_zero    : IN  STD_LOGIC;                    -- Bandera Zero desde ALU
        ram_data_in : IN  STD_LOGIC_VECTOR(7 DOWNTO 0); -- Dato leído desde RAM
        sec_flag    : IN  STD_LOGIC;                    -- Pulso de 1 segundo
        -- Control hacia PC e IR
        pc_inc      : OUT STD_LOGIC;
        pc_load     : OUT STD_LOGIC;
        pc_target   : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
        ir_load     : OUT STD_LOGIC;
        -- Entradas y selector hacia ALU
        alu_op_a    : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
        alu_op_b    : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
        alu_sel     : OUT STD_LOGIC_VECTOR(2 DOWNTO 0);
        -- Control hacia RAM y Temporizador
        ram_we      : OUT STD_LOGIC;
        ram_addr    : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
        timer_rst   : OUT STD_LOGIC;
        -- Salidas físicas
        out_luz     : OUT STD_LOGIC;
        out_vent    : OUT STD_LOGIC
    );
END CU;

ARCHITECTURE behave OF CU IS
    TYPE state_type IS (
        S_FETCH,
        S_DECODE,
        S_WRITE_RAM_LUZ,
        S_WRITE_RAM_VENT,
        S_READ_RAM_LUZ,
        S_READ_RAM_VENT,
        S_WAIT_SECONDS
    );

    SIGNAL current_state, next_state : state_type;
    SIGNAL luz_reg     : STD_LOGIC;
    SIGNAL vent_reg    : STD_LOGIC;
    SIGNAL sec_cnt     : UNSIGNED(2 DOWNTO 0);
    SIGNAL target_secs : UNSIGNED(2 DOWNTO 0);

    ALIAS opcode   : STD_LOGIC_VECTOR(3 DOWNTO 0) IS ir_data(7 DOWNTO 4);
    ALIAS dato_dir : STD_LOGIC_VECTOR(3 DOWNTO 0) IS ir_data(3 DOWNTO 0);
BEGIN

    -- Decodificación de duración (00=1s, 01=2s, 10=3s, 11=5s)
    WITH dato_dir(1 DOWNTO 0) SELECT
        target_secs <= "001" WHEN "00",
                       "010" WHEN "01",
                       "011" WHEN "10",
                       "101" WHEN OTHERS;

    -- Registro de estado y captura de salidas desde RAM
    PROCESS (clk, rst_n)
    BEGIN
        IF rst_n = '0' THEN
            current_state <= S_FETCH;
            luz_reg       <= '0';
            vent_reg      <= '0';
            sec_cnt       <= (OTHERS => '0');
        ELSIF rising_edge(clk) THEN
            current_state <= next_state;

            IF current_state = S_READ_RAM_LUZ THEN
                luz_reg <= ram_data_in(0); -- Lee RAM[0] -> out_luz
            ELSIF current_state = S_READ_RAM_VENT THEN
                vent_reg <= ram_data_in(0); -- Lee RAM[1] -> out_vent
                sec_cnt  <= (OTHERS => '0');
            ELSIF current_state = S_WAIT_SECONDS THEN
                IF sec_flag = '1' THEN
                    IF (sec_cnt + 1) >= target_secs THEN
                        sec_cnt <= (OTHERS => '0');
                    ELSE
                        sec_cnt <= sec_cnt + 1;
                    END IF;
                END IF;
            END IF;
        END IF;
    END PROCESS;

    -- Lógica combinacional de próximo estado y señales de control
    PROCESS (current_state, opcode, dato_dir, pc_curr, sw_sync, alu_zero, sec_flag, sec_cnt, target_secs)
    BEGIN
	     -- Se inicializan en cero para evitar latches
        pc_inc     <= '0';
        pc_load    <= '0';
        pc_target  <= (OTHERS => '0');
        ir_load    <= '0';                   
        alu_op_a   <= "00000" & sw_sync;
        alu_op_b   <= "0000" & dato_dir;
        alu_sel    <= "100";
        ram_we     <= '0';
        ram_addr   <= (OTHERS => '0');
        timer_rst  <= '0';
        next_state <= S_FETCH;

        CASE current_state IS
            -- 1. Captura instrucción desde ROM hacia IR
            WHEN S_FETCH =>
                ir_load    <= '1';
                next_state <= S_DECODE;

            -- 2. Evalúa modo en ALU; si sw_modo='1' salta directo a ROM[2]
            WHEN S_DECODE =>
                IF opcode = "0001" THEN
                    alu_sel <= "100"; -- EVAL_MODO_MANUAL
                    IF alu_zero = '0' THEN
                        pc_load    <= '1';
                        pc_target  <= x"02"; -- Inicia secuencia automática en ROM[2]
                        next_state <= S_FETCH;
                    ELSE
                        next_state <= S_WRITE_RAM_LUZ;
                    END IF;
                ELSE
                    alu_sel    <= "101"; -- SEQ_AUTO
                    next_state <= S_WRITE_RAM_LUZ;
                END IF;

            -- 3. Escribe Result_Luz (salida 1 de ALU) en RAM[0]
            WHEN S_WRITE_RAM_LUZ =>
                IF opcode = "0001" THEN alu_sel <= "100"; ELSE alu_sel <= "101"; END IF;
                ram_we     <= '1';
                ram_addr   <= x"00";
                next_state <= S_WRITE_RAM_VENT;

            -- 4. Escribe Result_Vent (salida 2 de ALU) en RAM[1]
            WHEN S_WRITE_RAM_VENT =>
                IF opcode = "0001" THEN alu_sel <= "100"; ELSE alu_sel <= "101"; END IF;
                ram_we     <= '1';
                ram_addr   <= x"01";
                next_state <= S_READ_RAM_LUZ;

            -- 5. Lee RAM[0] hacia CU para actualizar out_luz
            WHEN S_READ_RAM_LUZ =>
                ram_addr   <= x"00";
                next_state <= S_READ_RAM_VENT;

            -- 6. Lee RAM[1] hacia CU para actualizar out_vent y decide avance de PC
            WHEN S_READ_RAM_VENT =>
                ram_addr <= x"01";
                IF opcode = "0001" THEN
                    -- Bucle manual de 2 instrucciones (0 <-> 1)
                    IF pc_curr = x"00" THEN
                        pc_inc <= '1';
                    ELSE
                        pc_load   <= '1';
                        pc_target <= x"00";
                    END IF;
                    next_state <= S_FETCH;
                ELSE
                    -- Paso automático: reinicia temporizador de 1 s y espera
                    timer_rst  <= '1';
                    next_state <= S_WAIT_SECONDS;
                END IF;

            -- 7. Espera los segundos del paso sin interrupción
            WHEN S_WAIT_SECONDS =>
                IF sec_flag = '1' AND (sec_cnt + 1) >= target_secs THEN
                    IF pc_curr = x"08" THEN
                        pc_load   <= '1';
                        pc_target <= x"00"; -- Fin de secuencia: vuelve a ROM[0]
                    ELSE
                        pc_inc <= '1';
                    END IF;
                    next_state <= S_FETCH;
                ELSE
                    next_state <= S_WAIT_SECONDS;
                END IF;
        END CASE;
    END PROCESS;

    out_luz  <= luz_reg;
    out_vent <= vent_reg;
END behave;
