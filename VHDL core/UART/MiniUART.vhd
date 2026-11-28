----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date: 03.11.2016 10:57:06
-- Design Name: 
-- Module Name: MiniUART - Behavioral
-- Project Name: 
-- Target Devices: XC7A15T
-- Tool Versions: 
-- Description: 
-- 
-- Dependencies: 
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments:
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all;

entity MiniUART is
   port ( Clk      : in  std_logic; 
          Rst      : in  std_logic; 
          RX       : in  std_logic; 
          RxOk     : out std_logic; 
          QRx      : out std_logic_vector(7 downto 0)   
         );
end MiniUART;

architecture BEHAVIORAL of MiniUART is
signal Top : std_logic;  

begin
   Receiver : entity work.RxUnit
      port map (Clk   => Clk,
                Rst   => Rst,
                RX    => Rx,
                TopRx => Top,
                Qout  => QRx,
                RxOk  => RxOk
               );
   
   BaudGen : entity work.ClkUnit
      port map (Clk => Clk,
                Top => Top
               );

end BEHAVIORAL;
