----------------------------------------------------------------------------------
-- Author: D.LAURENS 
-- 
-- Create Date:    14:20:42 01/07/2026 
-- Design Name: 
-- Module Name:    AddressDecoder - Behavioral 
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
-- External peripheral Address decoder :
-- RAMDBG     --> $2E00 - $2FFF
-- RAM        --> $3000 - $AFFF
-- EF9345     --> $BF20 - $BF2F
-- KEYBOARD   --> $BFFF
-- SOUND      --> $BFFF
-- ROM        --> $FFFF - $C000 
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.define.all; 

entity AddressDecoder is
    Port ( RW          : in  STD_LOGIC;
           vma         : in  STD_LOGIC;
           QKeyboard   : in  STD_LOGIC_VECTOR(5 downto 0);
           QEF9345     : in  STD_LOGIC_VECTOR(7 downto 0); 
           QramDBG     : in  STD_LOGIC_VECTOR(7 downto 0);           
           Qram        : in  STD_LOGIC_VECTOR(7 downto 0);
           Qrom        : in  STD_LOGIC_VECTOR(7 downto 0);
           Address     : in  STD_LOGIC_VECTOR(15 downto 0); 
           EF9345_cs_n : out STD_LOGIC;
           Sound_Cs    : out STD_LOGIC;
           Key_CS      : out STD_LOGIC;
           RAM_CS      : out STD_LOGIC;
           Data_Out    : out STD_LOGIC_VECTOR(7 downto 0)
         );
end AddressDecoder;

architecture Behavioral of AddressDecoder is

signal i : integer range 0 to 5;

begin

i <= 0 when(Address>x"BFFF") else
     1 when(Address=x"BFFF") else
     2 when(Address>x"BF1F" and Address<x"BF30") else
     3 when(Address>x"2FFF" and Address<x"B000") else
     4 when(Address>x"2DFF" and Address<x"3000") else
     5;

--------------------------------------------------------------------------
--                                                                      --
--                         Address decoder                              --
--                                                                      --                                                                    
--                                                                      --
-- $FFFF - $C000 --> 16 KB external ROM                                 --
-- $BFFF         --> Read register used for keyboard and                --
--                   audio (bit 7) management                           --
-- $BF20 - $BF2F --> EF9345 VDU register                                --
-- $3000 - $AFFF --> 32 KB internal RAM                                 --
-- $2E00 - $2FFF --> 512-byte debug monitor RAM                         --
--                                                                      --
--------------------------------------------------------------------------
process(i, vma, RW, Qram, Qrom, QKeyboard, QEF9345, QramDBG)   
begin
  case i is
    -- ROM addressing ($C000 - $FFFF) --> 16,384 addressable bytes
    when 0 => 
      Data_Out    <= Qrom;
      EF9345_cs_n <= ACTIF;
      RAM_CS      <= INACTIF;
      Sound_Cs    <= INACTIF;
      Key_cs      <= INACTIF;
    
    -- Address $BFFF: audio and keyboard management register
    when 1 =>
      EF9345_cs_n <= ACTIF;
      RAM_CS      <= INACTIF;

      -- Keyboard reading
      if (RW=ACTIF) then
        Data_Out <= "11"&QKeyboard;
        Key_cs   <= ACTIF;
        Sound_Cs <= INACTIF;
      -- Sound 
      else
        Sound_Cs <= ACTIF;
        Key_cs   <= INACTIF;
        Data_Out <= x"FF";    
      end if;
       
    -- EF9345 ($BF20 - $BF2F)
    when 2 =>  
      Data_Out    <= QEF9345;
      EF9345_cs_n <= INACTIF;
      RAM_CS      <= INACTIF;
      Sound_Cs    <= INACTIF;
      Key_cs      <= INACTIF;
    
    -- Memory RAM ($3000 - $AFFF) --> 32KB
    when 3 =>  
      Data_Out    <= Qram;
      RAM_CS      <= VMA and (not RW);
      EF9345_cs_n <= ACTIF;
      Key_cs      <= INACTIF;
      Sound_Cs    <= INACTIF;
    
    -- DEBUG memory RAM ($2E00 - $2FFF)
    when 4 =>  
      Data_Out    <= QramDBG;
      EF9345_cs_n <= ACTIF;
      RAM_CS      <= INACTIF;
      Sound_Cs    <= INACTIF;
      Key_cs      <= INACTIF;
    
    -- Others 
    when others =>
      Data_Out    <= x"FF";
      EF9345_cs_n <= ACTIF;
      RAM_CS      <= INACTIF;
      Sound_Cs    <= INACTIF;
      Key_cs      <= INACTIF;
  end case;
end process;

end Behavioral;

