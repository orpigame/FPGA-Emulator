----------------------------------------------------------------------------------
-- Author: Denis Laurens  
-- 
-- Create Date: 11.05.2025 12:23:47
-- Design Name: 
-- Module Name: Keyboard - Behavioral
-- Project Name: 
-- Target Devices: XC7A35T
-- Tool Versions: 
-- Description: 
-- 
-- Dependencies: 
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments:
-- 
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity Keyboard is
   port ( Clk      : in  std_logic; 
          Ps2_clk  : in  std_logic; 
          Ps2_data : in  std_logic; 
          Reset    : in  std_logic; 
          FIRE1    : in  std_logic; 
          FIRE2    : in  std_logic; 
          PA0_OE   : in  std_logic_vector(6 downto 0); 
          Column   : in  std_logic_vector(7 downto 0); 
          Row      : inout std_logic_vector(6 downto 0)
        );
end Keyboard;

architecture BEHAVIORAL of Keyboard is
   signal Ps2_New  : std_logic;
   signal Ps2_Code : std_logic_vector(7 downto 0);

begin
   PS2_Kboard : entity work.ps2_keyboard
      port map (clk          => Clk,
                ps2_clk      => Ps2_clk,
                ps2_data     => Ps2_data,
                ps2_code     => Ps2_Code,
                ps2_code_new => Ps2_New
                );
   
   KeyDecoder : entity work.KeyboardDecoder
      port map (Clk      => Clk,
                Column   => Column,
                ps2_code => Ps2_Code,
                ps2_new  => Ps2_New,
                Reset    => Reset,
                FIRE1    => FIRE1,
                FIRE2    => FIRE2,
                Row      => Row,
                PA0_OE   => PA0_OE
               );
end BEHAVIORAL;

