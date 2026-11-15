----------------------------------------------------------------------------------
-- Author: D.LAURENS 
-- 
-- Create Date:    11:30:44 03/03/2015 
-- Design Name: 
-- Module Name:    RAM64X8 - Behavioral 
-- Project Name: 
-- Target Devices: XC7A35T      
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

entity RAM64X8 is
    Port ( Clk     : in  STD_LOGIC;
           We      : in  STD_LOGIC;
           Q_in    : in  STD_LOGIC_VECTOR (7 downto 0);
           Address : in  STD_LOGIC_VECTOR (5 downto 0);
           Q_Out   : out STD_LOGIC_VECTOR (7 downto 0));
end RAM64X8;

architecture Behavioral of RAM64X8 is

----------------------------------------
--
-- Internal RAM64X2S Memory
--
----------------------------------------

component ram64x2s is
  port (
    wclk : in STD_LOGIC;
    we   : in STD_LOGIC;
    A0   : in STD_LOGIC;
    A1   : in STD_LOGIC;
    A2   : in STD_LOGIC;
    A3   : in STD_LOGIC;
    A4   : in STD_LOGIC;
    A5   : in STD_LOGIC;
    D0   : in STD_LOGIC;
    D1   : in STD_LOGIC;
    O0   : out STD_LOGIC;
    O1   : out STD_LOGIC
  ); 
end component;

begin

D0_D1_BANK1 : ram64x2s port map (
    wclk => Clk,
    we   => We,
    A0   => Address(0),
    A1   => Address(1),
    A2   => Address(2),
    A3   => Address(3),
    A4   => Address(4),
    A5   => Address(5),
    D0   => Q_in(0),
    D1   => Q_in(1),
    O0   => Q_Out(0),
    O1   => Q_Out(1)
  );
  
D2_D3_BANK1 : ram64x2s port map (
    wclk => Clk,
    we   => We,
    A0   => Address(0),
    A1   => Address(1),
    A2   => Address(2),
    A3   => Address(3),
    A4   => Address(4),
    A5   => Address(5),
    D0   => Q_in(2),
    D1   => Q_in(3),
    O0   => Q_Out(2),
    O1   => Q_Out(3)
  );
  
D4_D5_BANK1 : ram64x2s port map (
    wclk => Clk,
    we   => We,
    A0   => Address(0),
    A1   => Address(1),
    A2   => Address(2),
    A3   => Address(3),
    A4   => Address(4),
    A5   => Address(5),
    D0   => Q_in(4),
    D1   => Q_in(5),
    O0   => Q_Out(4),
    O1   => Q_Out(5)
  );
  
D6_D7_BANK1 : ram64x2s port map (
    wclk => Clk,
    we   => We,
    A0   => Address(0),
    A1   => Address(1),
    A2   => Address(2),
    A3   => Address(3),
    A4   => Address(4),
    A5   => Address(5),
    D0   => Q_in(6),
    D1   => Q_in(7),
    O0   => Q_Out(6),
    O1   => Q_Out(7)
  );


end Behavioral;

