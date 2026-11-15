----------------------------------------------------------------------------------
-- Author: D.LAURENS 
-- 
-- Create Date:    10:36:05 03/23/2015 
-- Design Name: 
-- Module Name:    CPU_Internal_Clock - Behavioral 
-- Project Name: 
-- Target Devices: XC7A35T
-- Tool versions: 
-- Description: 
--
-- Dependencies: DEFINE.VHD
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments: 
--
-- Generation of the operating frequency for the MCU module.
-- The desired frequency is defined by the McuFrequency constant
-- located in the define.vhd file.
-- This frequency corresponds to the MCU E signal.
----------------------------------------------------------------------------------
library IEEE;
use ieee.std_logic_1164.all;
use IEEE.STD_LOGIC_UNSIGNED.ALL;

entity CPU_Internal_Clock is
   Port ( Clk      : in  STD_LOGIC;
          E        : out STD_LOGIC
         );
end CPU_Internal_Clock;

architecture Behavioral of CPU_Internal_Clock is

-- Clock Divisor
signal Clk1Mhz       : std_logic:='1';
signal Cnt_Clock_1m  : integer range 0 to 15:=0;

begin
-- Clock 1Mhz              
process(Clk)
begin
  if Rising_edge(Clk) then
    -- Increment the Cnt_Clock counter
    if(Cnt_Clock_1m=15) then
      Clk1Mhz      <= not Clk1Mhz;
      Cnt_Clock_1m <= 0;
    --
    else
	  Cnt_Clock_1m <= Cnt_Clock_1m + 1;
	  end if;
  end if;
end process;

E <= Clk1Mhz; -- Clk1Mh

end Behavioral;

