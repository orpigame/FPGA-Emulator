----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date: 26.01.2017 22:30:29
-- Design Name: 
-- Module Name: Basys3Converter - Behavioral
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
--
-- Adapter for the RED, GREEN, BLUE signals output by the VDU to the DIGILENT
-- BASYS 3 board.
--
-- Each RED, GREEN and BLUE component has 16 levels; they are
-- encoded on 4 bits, each of which drives a resistor forming
-- a voltage divider.
--
-- Ex: for the RED channel
--
--                          
--                    _____                   
--       RED0    ____|     |________________  
--                   |_____|                | 
--                     4k                   | 
--                    _____                 | 
--       RED1    ____|     |________________|
--                   |_____|                |
--                     2k                   |____________________
--                    _____                 |                    |
--       RED2    ____|     |________________|                   _|_
--                   |_____|                |                  |   |
--                     1k                   |                  |   | 75
--                    _____                 |                  |_ _|
--       RED3    ____|     |________________|                    |                    
--                   |_____|                                     |
--                     510                                       |
--                                                             __|___
--                                                             
--  
-- The component voltage range is 0v..0.7v, with 0v corresponding to black and 0.7v
-- to maximum intensity.
--
-- When RED0, RED1, RED2 and RED3 are at a high logic level, the intensity is maximum:
-- the equivalent parallel resistance is 269 ohm, which gives with the voltage divider
-- (75/(75+269))*3.3= 0.72v.
--
-- Half-tone management
-- When RED1/RED2 are at a high logic level and RED0/RED3 at a low logic level,
-- the equivalent resistance is 612 ohm, i.e. a voltage of 0.36v at the VGA connector.
--
------------------------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all;

entity Basys3Converter is
   port ( HalfTone : in    std_logic; 
          RED      : in    std_logic; 
          GREEN    : in    std_logic; 
          BLUE     : in    std_logic;
          RGB      : out   std_logic_vector(11 downto 0) 
        );
end Basys3Converter;

architecture Behavioral of Basys3Converter is
begin
-- RED
RGB(3 downto 0)  <= RED&RED&RED&RED when(HalfTone=INACTIF) else         ---- Maximum brightness
                    INACTIF&RED&RED&INACTIF;                            ---- RGB half-tone management
-- GREEN                  
RGB(7 downto 4)  <= GREEN&GREEN&GREEN&GREEN when(HalfTone=INACTIF) else ---- Maximum brightness
                    INACTIF&GREEN&GREEN&INACTIF;                        ---- RGB half-tone management
-- BLUE
RGB(11 downto 8) <= BLUE&BLUE&BLUE&BLUE when(HalfTone=INACTIF) else     ---- Maximum brightness
                    INACTIF&BLUE&BLUE&INACTIF;                          ---- RGB half-tone management

end Behavioral;
