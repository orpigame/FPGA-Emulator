----------------------------------------------------------------------------------
-- Author: Denis Laurens  
-- 
-- Create Date:    22:13:30 02/06/2025 
-- Design Name: 
-- Module Name:    ClkUnit - Behavioral 
-- Project Name: 
-- Target Devices: XC7A35T
-- Tool versions: 
-- Description: 
--
-- Dependencies:   DEFINE.VHD
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments: 

----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all;

entity ClkUnit is
    Port ( Clk : in  STD_LOGIC;
           Top : out  STD_LOGIC
          );
end ClkUnit;

architecture Behavioral of ClkUnit is
-- Compteur
signal Counter : integer range 0 to Debit_115200bits; 

begin

-------------------------
--  Make the baud rate --
-------------------------
process(Clk, Counter)
begin
  if rising_edge(Clk) then
    if (Counter=Debit_115200bits) then  
      Counter <= 0;
    else 
      Counter <= Counter + 1;
    end if;
  end if;
end process;

-- Top when counter=1
Top <= ACTIF when(Counter=1) else 
       INACTIF;

end Behavioral;

