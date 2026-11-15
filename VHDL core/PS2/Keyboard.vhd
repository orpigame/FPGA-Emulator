---------------------------------------------------------------------------
-- Author: D.LAURENS 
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
-- Emulation of the ALICE 32/90 matrix keyboard from a PS2 keyboard
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity Keyboard is
   port ( Clk      : in    std_logic; 
          Ps2_clk  : in    std_logic; 
          Ps2_data : in    std_logic; 
          Reset    : in    std_logic; 
          Rw       : in    std_logic; 
          Mode     : in    std_logic;    
          Key_cs   : in    std_logic; 
          PORTA    : in    std_logic_vector (7 downto 0); 
          SHIFT    : out   std_logic;
          KeyData  : out   std_logic_vector (5 downto 0) 
        );
end Keyboard;

architecture BEHAVIORAL of Keyboard is
   signal Ps2_Code    : std_logic_vector (7 downto 0);
   signal Ps2_New     : std_logic;
   signal SHIFT_DUMMY : std_logic;
   
begin
   SHIFT <= SHIFT_DUMMY;
   PS2_Kboard : entity work.ps2_keyboard
      port map (clk          => Clk,
                ps2_clk      => Ps2_clk,
                ps2_data     => Ps2_data,
                ps2_code     => Ps2_Code,
                ps2_code_new => Ps2_New
               );
   
   Decoder : entity work.KeyboardDecoder
      port map (Clk      => Clk,
                PORTA    => PORTA,
                ps2_code => Ps2_Code,
                ps2_new  => Ps2_New,
                Reset    => Reset,
                Rw       => Rw,
                Mode     => Mode, 
                Key_cs   => Key_cs,
                Data     => KeyData,
                SHIFT    => SHIFT_DUMMY
               );
   
end BEHAVIORAL;

