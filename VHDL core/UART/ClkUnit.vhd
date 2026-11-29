----------------------------------------------------------------------------------
-- Author: Denis Laurens  
-- 
-- Create Date:    22:13:30 03/24/2015 
-- Design Name: 
-- Module Name:    ClkUnit - Behavioral 
-- Project Name: 
-- Target Devices: XC7A15T
-- Tool versions: 
-- Description: 
--
-- Dependencies:   DEFINE.VHD
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments: 
--
-- Baud rate generator for the serialization/deserialization modules
-- Baudrate = "00"  --> 115200 bits/s
-- Baudrate = "01"  --> 57600 bits/s
-- Baudrate = "10"  --> 19200 bits/s
-- Baudrate = "11"  --> 9600 bits/s

----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all;

entity ClkUnit is
    Port ( Clk      : in  STD_LOGIC;
           Baudrate : in  STD_LOGIC_VECTOR(1 downto 0);
           Top      : out  STD_LOGIC
          );
end ClkUnit;

architecture Behavioral of ClkUnit is
-- Counter
signal cpt   : integer range 0 to Debit_9600bits; 
signal Debit : integer range 0 to Debit_9600bits;

begin

---------------------------------------------
-- Baud rate clock tick generation
---------------------------------------------
process(Clk)
begin
  if rising_edge(Clk) then
    if (cpt = Debit) then -- If the counter equals the baud rate value, the counter is reset
      cpt <= 0;
    else 
      cpt <= cpt + 1;
    end if;
  end if;
end process;

-- Generation of a one-Clk-cycle tick
Top <= ACTIF when (cpt = 1) else 
       INACTIF;

-- Baud rate selection
Debit <= Debit_115200bits when (Baudrate = "00") else 
         Debit_57600bits  when (Baudrate = "01") else
         Debit_19200bits  when (Baudrate = "10") else 
		 Debit_9600bits;

end Behavioral;

