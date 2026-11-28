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
          Reset    : in  std_logic;
          Ps2_clk  : in  std_logic; 
          Ps2_data : in  std_logic; 
          A0       : in  std_logic; 
          IO80W_n  : in  std_logic; 
          IOC0W_n  : in  std_logic; 
          IOE0R_n  : in  std_logic; 
          KeyData  : out std_logic_vector(7 downto 0)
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
   
   Decoder : entity work.KeyboardDecoder
      port map (Clk      => Clk,
                Reset    => Reset,
                IO80W_n  => IO80W_n,
                ps2_code => Ps2_Code,
                ps2_new  => Ps2_New,  
                A0       => A0,             
                IOC0W_n  => IOC0W_n,
                IOE0R_n  => IOE0R_n,
                KeyData  => KeyData
               );
end BEHAVIORAL;

