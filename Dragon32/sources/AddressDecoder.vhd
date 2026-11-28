----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date:    14:20:42 04/06/2025 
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
-- Address decoding for the external peripherals:
-- RESET_VECTOR  --> $FFFF - $FFF2
-- PIA1          --> $FF23 - $FF20 : VDU command, Sound, RS232, Printer,...
-- PIA0          --> $FF03 - $FF00 : Keyboard,...
-- ROM           --> $BFFF - $8000
-- RAM           --> $0000 - $7FFF
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all; 

entity AddressDecoder is
    Port ( RW          : in STD_LOGIC;
           vma         : in STD_LOGIC;
           S           : in STD_LOGIC_VECTOR(2 downto 0);
           QDEBUG      : in STD_LOGIC_VECTOR(7 downto 0);
           QUART       : in STD_LOGIC_VECTOR(7 downto 0);
           Qram        : in STD_LOGIC_VECTOR(7 downto 0);
           Qrom        : in STD_LOGIC_VECTOR(7 downto 0);
           QPIA0       : in STD_LOGIC_VECTOR(7 downto 0);
           QPIA1       : in STD_LOGIC_VECTOR(7 downto 0);
           Address     : in STD_LOGIC_VECTOR(15 downto 0); 
           Wr_Ram      : out STD_LOGIC;
           UART_CS     : out STD_LOGIC;
           P0          : out STD_LOGIC;
           P1          : out STD_LOGIC;
           Data_Out    : out STD_LOGIC_VECTOR(7 downto 0)
         );
end AddressDecoder;

architecture Behavioral of AddressDecoder is

constant S0         : std_logic_vector(2 downto 0):="000";
constant S1         : std_logic_vector(2 downto 0):="001";
constant S2         : std_logic_vector(2 downto 0):="010";
constant S3         : std_logic_vector(2 downto 0):="011";
constant S4         : std_logic_vector(2 downto 0):="100";
constant S5         : std_logic_vector(2 downto 0):="101";
constant S6         : std_logic_vector(2 downto 0):="110";
constant S7         : std_logic_vector(2 downto 0):="111";

constant START_UART : std_logic_vector(15 downto 0) := x"FFEC";
constant END_UART   : std_logic_vector(15 downto 0) := x"FFEF";

begin

---------------------------------------------------------------------------------------
--                                                                                   --
--                          Interface decoder                                        --
-- Address decoding for the external peripherals:                                    --
-- RESET_VECTOR  --> $FFFF - $FFF2                                                   --
-- UART          --> $FFEC - $FFEF                                                   --
-- PIA1          --> $FF23 - $FF20 : VDU command, Sound, RS232, Printer,...          --
-- PIA0          --> $FF03 - $FF00 : Keyboard,...                                    --
-- ROM DEBUG     --> $C000 - $C0AD                                                   --
-- ROM           --> $BFFF - $8000                                                   --
-- RAM           --> $0000 - $7FFF                                                   --
--                                                                                   --
---------------------------------------------------------------------------------------
process(vma, S, Address, RW, QDEBUG, Qram, QUART, Qrom, QPIA0, QPIA1)   
begin
   if(vma=ACTIF) then
     case S is 
       -- Address $0000..$7FFF RAM
       when S0 => 
         Data_Out    <= Qram;
         Wr_Ram      <= not RW;
         P0          <= INACTIF;
         P1          <= INACTIF;
         UART_CS     <= INACTIF;
  
       -- Mapped VECTOR address to $BFFFh..$BFFF2 (S2) 
       -- Address $A000..$BFFF ROM (S2)  
       -- Address $8000..$9FFF ROM (S1)
       when S1|S2 =>
         -- Address range ($FFEC - $FFEF)
         -- Serial link management
         -- $EC : Command register
         -- $ED : Status and control register
         -- $EE : Receive register
         -- $EF : Transmit register      
         if(Address>=START_UART and Address<=END_UART) then
           Data_Out    <= QUART;
           Wr_Ram      <= INACTIF;
           P0          <= INACTIF;
           P1          <= INACTIF;
           UART_CS     <= ACTIF;
         --
         else
           Data_Out    <= Qrom;
           UART_CS     <= INACTIF;
         end if;
         Wr_Ram <= INACTIF;
         P0     <= INACTIF;
         P1     <= INACTIF;
 
       -- Address range ($C000 - $C0AD)
       -- Debug ROM
       when S3 =>
         Data_Out    <= QDEBUG;
         Wr_Ram      <= INACTIF;
         P0          <= INACTIF;
         P1          <= INACTIF;
         UART_CS     <= INACTIF;

       -- Address $FF03 - $FF00 PIA0
       when S4 =>
         Data_Out    <= QPIA0;
         Wr_Ram      <= INACTIF;
         P0          <= ACTIF;
         P1          <= INACTIF;
         UART_CS     <= INACTIF;
        
       -- Address $FF23 - $FF20 PIA1
       when S5 => 
         Data_Out    <= QPIA1;
         Wr_Ram      <= INACTIF;
         P0          <= INACTIF;
         P1          <= ACTIF;
         UART_CS     <= INACTIF;
      
       -- Nothing
       when others => 
         Data_Out    <= x"FF";
         Wr_Ram      <= INACTIF; 
         P0          <= INACTIF;
         P1          <= INACTIF; 
         UART_CS     <= INACTIF; 
     end case;
   --
   else
     Data_Out    <= x"FF";
     Wr_Ram      <= INACTIF; 
     P0          <= INACTIF;
     P1          <= INACTIF; 
     UART_CS     <= INACTIF;  
   end if;
end process;

end Behavioral;

