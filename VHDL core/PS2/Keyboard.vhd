---------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date:    14:49:30 05/19/2015 
-- Design Name: 
-- Module Name:    Keyboard - Behavioral 
-- Project Name: 
-- Target Devices: XC7A15T
-- Tool versions: 
-- Description: 
--
-- Dependencies: DEFINE.VHD 
--
-- Revision: 
-- Revision 1.00 - File Created
-- Additional Comments:
-- Emulation du clavier matriciel de l'Hector � partir d'un clavier PS2
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.ALL;
use ieee.numeric_std.ALL;
library UNISIM;
use UNISIM.Vcomponents.ALL;

entity Keyboard is
   port ( Address    : in  std_logic_vector (2 downto 0); 
          Clk        : in  std_logic; 
          Ps2_clk    : in  std_logic; 
          Ps2_data   : in  std_logic; 
          RD_n       : in  std_logic; 
          Reset      : in  std_logic; 
          ResetCPU   : out std_logic; 
          Pot        : out std_logic_vector(3 downto 0); 
          Fire       : out std_logic_vector(1 downto 0);
          QJoystick  : out std_logic_vector(7 downto 0);
          KeyData    : out std_logic_vector(7 downto 0)
         );
end Keyboard;

architecture BEHAVIORAL of Keyboard is
signal Ps2_Code : std_logic_vector (7 downto 0);
signal Ps2_New  : std_logic;
   
begin
   PS2 : entity work.ps2_keyboard
      port map (clk          => Clk,
                ps2_clk      => Ps2_clk,
                ps2_data     => Ps2_data,
                ps2_code     => Ps2_Code,
                ps2_code_new => Ps2_New
                );
   
   DECODER : entity work.FR_KeyboardDecode
      port map (A          => Address,
                Clk        => Clk,
                ps2_code   => Ps2_Code,
                ps2_new    => Ps2_New,
                RD_n       => RD_n,
                Reset      => Reset,
                ResetCPU   => ResetCPU,
                Pot        => Pot,
                Fire       => Fire,
                Data       => KeyData,
                QJoystick  => QJoystick
               );
   
end BEHAVIORAL;
