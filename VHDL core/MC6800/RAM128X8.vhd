---------------------------------------------------------------------------------
-- Author: D.LAURENS 
-- 
-- Create Date:    10:57:01 02/04/2011 
-- Design Name: 
-- Module Name:    clk_1Mbit - Behavioral 
-- Target Device:  XC7A35T
-- Tool versions:   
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
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all;

entity RAM128X8 is
   port ( Clk        : in    std_logic;
          We_High    : in    std_logic; 
          We_Low     : in    std_logic; 
          Address    : in    std_logic_vector (5 downto 0); 
          Q_In       : in    std_logic_vector (7 downto 0); 
          Q_Out_High : out   std_logic_vector (7 downto 0); 
          Q_Out_Low  : out   std_logic_vector (7 downto 0));
end RAM128X8;

architecture BEHAVIORAL of RAM128X8 is
   -- BLOCKRAM 64x8
   component RAM64X8
      port ( Clk     : in    std_logic; 
             We      : in    std_logic; 
             Address : in    std_logic_vector (5 downto 0); 
             Q_in    : in    std_logic_vector (7 downto 0); 
             Q_Out   : out   std_logic_vector (7 downto 0));
   end component;
   
begin
   LOWRAM : RAM64X8
      port map (Address => Address,
                Clk     => Clk,
                Q_in    => Q_In,
                We      => We_Low,
                Q_Out   => Q_Out_Low
               );
   
   HIGHRAM : RAM64X8
      port map (Address => Address,
                Clk     => Clk,
                Q_in    => Q_In,
                We      => We_High,
                Q_Out   => Q_Out_High
               );
   
end BEHAVIORAL;