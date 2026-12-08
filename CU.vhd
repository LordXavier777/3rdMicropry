-- MÓDULO: CU.vhd
-- DESCRIPCIÓN: Máquina de Estados Finitos (FSM) del Control Path.

LIBRARY ieee;
USE ieee.std_logic_1164.ALL;

ENTITY CU IS
    PORT (
        clk         : IN  STD_LOGIC;                    -- Clock del sistema
        rst_n       : IN  STD_LOGIC;                    -- Reset activo en bajo
        opcode      : IN  STD_LOGIC_VECTOR(3 DOWNTO 0); -- Bits [7:4] del IR
        zero_flag   : IN  STD_LOGIC;                    -- Bandera Z registrada
        pc_inc      : OUT STD_LOGIC;                    -- Incrementar PC
        pc_load     : OUT STD_LOGIC;                    -- Cargar salto en PC
        ir_load     : OUT STD_LOGIC;                    -- Capturar instrucción en IR
        reg_we      : OUT STD_LOGIC;                    -- Escribir en Banco de Registros
        ram_we      : OUT STD_LOGIC;                    -- Escribir en Memoria de Datos / E-S
        flag_we     : OUT STD_LOGIC;                    -- Actualizar registro de bandera Zero
        mux_reg_src : OUT STD_LOGIC_VECTOR(1 DOWNTO 0); -- "00": ALU, "01": RAM/IO, "10": ROM (LDI)
        alu_sel     : OUT STD_LOGIC_VECTOR(2 DOWNTO 0)  -- Operación de la ALU
    );
END CU;

ARCHITECTURE behave OF CU IS
    TYPE state_type IS (
        S_FETCH,
        S_DECODE,
        S_EXEC_ALU,
        S_EXEC_LOAD,
        S_EXEC_STORE,
        S_EXEC_JUMP,
        S_EXEC_LDI,
        S_EXEC_JZ,
        S_EXEC_NOP
    );
    SIGNAL current_state, next_state : state_type;
BEGIN

    
    PROCESS (clk, rst_n)    ---- Registro de estado sincrono
    BEGIN
        IF rst_n = '0' THEN
            current_state <= S_FETCH;
        ELSIF rising_edge(clk) THEN
            current_state <= next_state;
        END IF;
    END PROCESS;

    
    PROCESS (current_state, opcode, zero_flag) ---- Logica combinacional del siguiente estado y señales del Control Path
    BEGIN
        pc_inc      <= '0';
        pc_load     <= '0';
        ir_load     <= '0';
        reg_we      <= '0';
        ram_we      <= '0';
        flag_we     <= '0';
        mux_reg_src <= "00";
        alu_sel     <= "000";
        next_state  <= S_FETCH;

        CASE current_state IS
            
            WHEN S_FETCH =>        -- 1. Busqueda de instruccion (Fetch)
                ir_load    <= '1';
                pc_inc     <= '1';
                next_state <= S_DECODE;

            
            WHEN S_DECODE =>        -- 2. Decodificacion del OpCode (Decode)
                CASE opcode IS
                    WHEN "0001" | "0010" | "0011" | "0100" |
                         "0101" | "1011" | "1100" | "1101" =>
                        next_state <= S_EXEC_ALU;
                    WHEN "0110" =>
                        next_state <= S_EXEC_LOAD;
                    WHEN "0111" =>
                        next_state <= S_EXEC_STORE;
                    WHEN "1000" =>
                        next_state <= S_EXEC_JUMP;
                    WHEN "1001" =>
                        next_state <= S_EXEC_LDI;
                    WHEN "1010" =>
                        next_state <= S_EXEC_JZ;
                    WHEN OTHERS =>
                        next_state <= S_EXEC_NOP;
                END CASE;

          
            WHEN S_EXEC_ALU =>        -- 3A. Operación aritmético-lógica en ALU
                reg_we      <= '1';
                flag_we     <= '1';
                mux_reg_src <= "00";
					 
                CASE opcode IS
                    WHEN "0001" => alu_sel <= "000"; -- ADD
                    WHEN "0010" => alu_sel <= "001"; -- SUB
                    WHEN "0011" => alu_sel <= "010"; -- AND
                    WHEN "0100" => alu_sel <= "011"; -- OR
                    WHEN "1100" => alu_sel <= "100"; -- XOR
                    WHEN "1101" => alu_sel <= "101"; -- NOT A
                    WHEN "0101" => alu_sel <= "110"; -- INC A
                    WHEN "1011" => alu_sel <= "111"; -- DEC A
                    WHEN OTHERS => alu_sel <= "000";
                END CASE;
                next_state <= S_FETCH;

            
            WHEN S_EXEC_LOAD =>     -- 3B. Lectura desde RAM o Periféricos de Entrada (LOAD Ra, [Rb])
                mux_reg_src <= "01";
                reg_we      <= '1';
                next_state  <= S_FETCH;

            
            WHEN S_EXEC_STORE =>   -- 3C. Escritura en RAM o Periféricos de Salida (STORE Ra, [Rb])
                ram_we     <= '1';
                next_state <= S_FETCH;

            
            WHEN S_EXEC_JUMP =>     -- 3D. Salto incondicional (JUMP [Rb])
                pc_load    <= '1';
                next_state <= S_FETCH;

            
            WHEN S_EXEC_LDI =>        -- 3E. Carga de inmediato de 8 bits desde ROM (LDI Ra, imm8) 
                mux_reg_src <= "10";
                reg_we      <= '1';
                pc_inc      <= '1';
                next_state  <= S_FETCH;

            
            WHEN S_EXEC_JZ =>            -- 3F. Salto condicional si Zero = '1' (JZ [Rb])
                IF zero_flag = '1' THEN
                    pc_load <= '1';
                END IF;
                next_state <= S_FETCH;

            
            WHEN S_EXEC_NOP =>           -- 3G. Sin operación (NOP)
                next_state <= S_FETCH;
        END CASE;
    END PROCESS;

END behave;
