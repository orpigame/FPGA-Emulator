---------------------------------------------------------------------------
-- Author:       D.LAURENS
-- 
-- Create Date:    14:49:30 05/19/2015 
-- Design Name: 
-- Module Name:    Keyboard - Behavioral 
-- Project Name: 
-- Target Devices: XC7A35T
-- Tool versions: 
-- Description: 
--
-- Dependencies: DEFINE.VHD 
--
-- Revision: 
-- Revision 1.00 - File Created
-- Additional Comments:
-- Emulation of the VG5000 matrix keyboard from a PS2 keyboard
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.ALL;
use ieee.numeric_std.ALL;
library UNISIM;
use UNISIM.Vcomponents.ALL;

entity Keyboard is
   port ( Clk        : in    std_logic; 
          Ps2_clk    : in    std_logic; 
          Ps2_data   : in    std_logic; 
          RD_n       : in    std_logic; 
          Reset      : in    std_logic; 
          A          : in    std_logic_vector (2 downto 0);
          Hard_Rst_n : out   std_logic; 
          KeyData    : out   std_logic_vector (7 downto 0));
end Keyboard;

architecture BEHAVIORAL of Keyboard is
signal Ps2_Code : std_logic_vector (7 downto 0);
signal Ps2_New  : std_logic;
   
begin
   XLXI_1 : entity work.ps2_keyboard
      port map (clk          => Clk,
                ps2_clk      => Ps2_clk,
                ps2_data     => Ps2_data,
                ps2_code     => Ps2_Code,
                ps2_code_new => Ps2_New
               );
   
   XLXI_4 : entity work.KeyboardDecoder
      port map (A          => A(2 downto 0),
                Clk        => Clk,
                ps2_code   => Ps2_Code,
                ps2_new    => Ps2_New,
                RD_n       => RD_n,
                Reset      => Reset,
                Data       => KeyData,
                Hard_Rst_n => Hard_Rst_n
               );
   
end BEHAVIORAL;
