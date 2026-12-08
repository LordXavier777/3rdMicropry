--============================================================================
-- MÓDULO: Registry.vhd
-- DESCRIPCIÓN: Archivo de 4 registros de propósito general (R0 a R3) de 8 bits.
--              Escritura síncrona en sel_a y lectura combinacional doble.
--============================================================================
LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
USE ieee.numeric_std.ALL;

ENTITY Registry IS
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
END Registry;

ARCHITECTURE behave OF Registry IS
    TYPE reg_file_type IS ARRAY (0 TO 3) OF STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL regs : reg_file_type;
BEGIN
    PROCESS (clk, rst_n)
    BEGIN
        IF rst_n = '0' THEN
            regs(0) <= x"00";
            regs(1) <= x"00";
            regs(2) <= x"00";
            regs(3) <= x"00";
        ELSIF rising_edge(clk) THEN
            IF reg_we = '1' THEN
                regs(TO_INTEGER(UNSIGNED(sel_a))) <= data_in;
            END IF;
        END IF;
    END PROCESS;

    reg_a_out <= regs(TO_INTEGER(UNSIGNED(sel_a)));
    reg_b_out <= regs(TO_INTEGER(UNSIGNED(sel_b)));
END behave;
