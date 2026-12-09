--============================================================================
-- MÓDULO: ALU.vhd
-- DESCRIPCIÓN: Unidad Aritmético-Lógica combinacional de 8 bits con DOS salidas
--              independientes (Result_Luz para RAM[0] y Result_Vent para RAM[1]).
--              Evalúa sw_modo (A(2)) y selecciona switches o secuencia.
--============================================================================
LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
USE ieee.numeric_std.ALL;

ENTITY ALU IS
    PORT (
        A           : IN  STD_LOGIC_VECTOR(7 DOWNTO 0); -- Switches sincronizados / Operando A
        B           : IN  STD_LOGIC_VECTOR(7 DOWNTO 0); -- Dato-Dir instrucción / Operando B
        ALU_Sel     : IN  STD_LOGIC_VECTOR(2 DOWNTO 0); -- Selector de operación
        Result_Luz  : OUT STD_LOGIC_VECTOR(7 DOWNTO 0); -- Salida 1 -> RAM[0] (Luz)
        Result_Vent : OUT STD_LOGIC_VECTOR(7 DOWNTO 0); -- Salida 2 -> RAM[1] (Ventilador)
        Zero        : OUT STD_LOGIC                     -- '1' = Manual (sw_modo=0) / Resultado cero
    );
END ALU;

ARCHITECTURE behave OF ALU IS

    SIGNAL a_uns, b_uns       : UNSIGNED(7 DOWNTO 0);
    SIGNAL res_luz_u          : UNSIGNED(7 DOWNTO 0);
    SIGNAL res_vent_u         : UNSIGNED(7 DOWNTO 0);
    SIGNAL zero_int           : STD_LOGIC;
BEGIN
    a_uns <= UNSIGNED(A);
    b_uns <= UNSIGNED(B);

    PROCESS (a_uns, b_uns, A, B, ALU_Sel)
    BEGIN
        res_luz_u  <= (OTHERS => '0');
        res_vent_u <= (OTHERS => '0');
        zero_int   <= '0';

        CASE ALU_Sel IS
            WHEN "000" => -- ADD
                res_luz_u  <= a_uns + b_uns;
                res_vent_u <= a_uns + b_uns;
                IF (a_uns + b_uns) = 0 THEN zero_int <= '1'; END IF;

            WHEN "001" => -- SUB
                res_luz_u  <= a_uns - b_uns;
                res_vent_u <= a_uns - b_uns;
                IF (a_uns - b_uns) = 0 THEN zero_int <= '1'; END IF;

            WHEN "010" => -- AND
                res_luz_u  <= a_uns AND b_uns;
                res_vent_u <= a_uns AND b_uns;
                IF (a_uns AND b_uns) = 0 THEN zero_int <= '1'; END IF;

            WHEN "011" => -- OR
                res_luz_u  <= a_uns OR b_uns;
                res_vent_u <= a_uns OR b_uns;
                IF (a_uns OR b_uns) = 0 THEN zero_int <= '1'; END IF;

            WHEN "100" => -- EVALUA_MODO_MANUAL: Compara sw_modo (A(2)) y saca ambos switches
                IF A(2) = '0' THEN
                    res_luz_u  <= UNSIGNED'("0000000" & A(0)); -- sw_luz  -> RAM[0]
                    res_vent_u <= UNSIGNED'("0000000" & A(1)); -- sw_vent -> RAM[1]
                    zero_int   <= '1';                         -- '1': continuar en Manual
                ELSE
                    res_luz_u  <= (OTHERS => '0');
                    res_vent_u <= (OTHERS => '0');
                    zero_int   <= '0';                         -- '0': saltar a Automático
                END IF;

            WHEN "101" => -- SEQ_AUTO: Extrae ambos bits de la secuencia (B(2)=Luz, B(3)=Vent)
                res_luz_u  <= UNSIGNED'("0000000" & B(2)); -- bit_luz  -> RAM[0]
                res_vent_u <= UNSIGNED'("0000000" & B(3)); -- bit_vent -> RAM[1]
                zero_int   <= '0';

            WHEN "110" => -- XOR
                res_luz_u  <= a_uns XOR b_uns;
                res_vent_u <= a_uns XOR b_uns;
                IF (a_uns XOR b_uns) = 0 THEN zero_int <= '1'; END IF;

            WHEN OTHERS => -- NOT A
                res_luz_u  <= NOT a_uns;
                res_vent_u <= NOT a_uns;
                IF (NOT a_uns) = 0 THEN zero_int <= '1'; END IF;
        END CASE;
    END PROCESS;

    Result_Luz  <= STD_LOGIC_VECTOR(res_luz_u);
    Result_Vent <= STD_LOGIC_VECTOR(res_vent_u);
    Zero        <= zero_int;
END behave;
