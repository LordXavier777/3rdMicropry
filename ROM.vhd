-- MODULO: ROM.vhd
-- DESCRIPCIÓN: Memoria de programa (9 x 8 bits)
--              Formato: [ OpCode(4) | bit_vent(1) | bit_luz(1) | cod_tiempo(2) ]
LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
USE ieee.numeric_std.ALL;

ENTITY ROM IS
    PORT (
        address  : IN  STD_LOGIC_VECTOR(7 DOWNTO 0); -- Dirección proveniente del PC
        data_out : OUT STD_LOGIC_VECTOR(7 DOWNTO 0)  -- Instrucción leída hacia el IR
    );
END ROM;

ARCHITECTURE RTL OF ROM IS
    TYPE rom_array IS ARRAY (0 TO 8) OF STD_LOGIC_VECTOR(7 DOWNTO 0);
    CONSTANT ROM_CONTENT : rom_array := (
	 
        -- Modo Manual (cicla entre 0 y 1 mientras sw_modo = '0'; si es '1' salta a 2)
        0 => "00010000", -- MAN_1: ALU evalúa sw_modo -> escribe RAM[0] y RAM[1], avanza a 1
        1 => "00010000", -- MAN_2: ALU evalúa sw_modo -> escribe RAM[0] y RAM[1], vuelve a 0

        -- Modo Automático (7 pasos completos = 16 s sin interrupción; tiempo: 00=1s, 01=2s, 10=3s, 11=5s)
        2 => "00101001", -- Paso 1: Vent=1, Luz=0, espera 2 s ("01")
        3 => "00100000", -- Paso 2: Vent=0, Luz=0, espera 1 s ("00") -> Pausa
        4 => "00100101", -- Paso 3: Vent=0, Luz=1, espera 2 s ("01")
        5 => "00100001", -- Paso 4: Vent=0, Luz=0, espera 2 s ("01") -> Pausa
        6 => "00100100", -- Paso 5: Vent=0, Luz=1, espera 1 s ("00")
        7 => "00101011", -- Paso 6: Vent=1, Luz=0, espera 5 s ("11")
        8 => "00100010"  -- Paso 7: Vent=0, Luz=0, espera 3 s ("10") -> Pausa y vuelve a 0
    );
    SIGNAL addr_int : INTEGER RANGE 0 TO 8;
BEGIN
    addr_int <= TO_INTEGER(UNSIGNED(address(3 DOWNTO 0))) WHEN UNSIGNED(address) <= 8 ELSE 0; -- Protección en caso de fuera de rango.
    data_out <= ROM_CONTENT(addr_int);
	 
END RTL;
