----------------------------------------------------------------------------------
-- Author: D.LAURENS 
-- 
-- Create Date:    11:01:07 03/23/2015 
-- Design Name: 
-- Module Name:    InternalDecoder - Behavioral 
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
-- MC6801/03 address decoder
----------------------------------------------------------------------------------
library IEEE;
use ieee.std_logic_1164.all;
use work.define.all;

entity InternalDecoder is
    Port ( RW           : in  STD_LOGIC;
           vma          : in  STD_LOGIC;
           Q_In_Low     : in STD_LOGIC_VECTOR(7 downto 0);
           Q_In_High    : in STD_LOGIC_VECTOR(7 downto 0);
           UART_Q_In    : in STD_LOGIC_VECTOR(7 downto 0);
           Timer_Q_In   : in STD_LOGIC_VECTOR(7 downto 0);
           IOPORT_Q_In  : in STD_LOGIC_VECTOR(7 downto 0);
           Data_In      : in STD_LOGIC_VECTOR(7 downto 0);
           Address      : in STD_LOGIC_VECTOR(15 downto 0);          
           We_Low       : out STD_LOGIC;
           We_High      : out STD_LOGIC;
           UART_CS      : out STD_LOGIC;
           TIMER_CS     : out STD_LOGIC;
           IOPORT_CS    : out STD_LOGIC;
           Data_Out_Int : out STD_LOGIC_VECTOR(7 downto 0)
         );
end InternalDecoder;

architecture Behavioral of InternalDecoder is

signal BANK0_CS : std_logic;
signal BANK1_CS : std_logic;

begin
-------------------------------------------------------------------------
--
--                    Internal Memory decoder
--
-- Peripheral addressing is organized as follows:
-- $00FF - $0080 --> 128-byte internal RAM
-- $0013 - $0010 --> UART management registers
-- $0008 - $000E --> TIMER management registers
-- $0000 - $0003 --> I/O PORT management registers (PORT1 and PORT2)
--
-------------------------------------------------------------------------
process(Address, vma, Q_In_Low, Q_In_High, UART_Q_In, Timer_Q_In, IOPORT_Q_In, Data_In)
variable BankAddress : std_logic_vector(1 downto 0);
begin

  BankAddress := Address(7 downto 6);
  
  -- Addresses $00FF - $0000 are dedicated to the management
  -- of the internal peripherals.
  if (Address(15 downto 8) = "00000000") then
    -- Management of addresses $003F -- $0000
    if (Address(7 downto 6) = "00") then
      -- Internal RAM disabled
      BANK0_CS <= INACTIF;
      BANK1_CS <= INACTIF;
      -- Address $0000 is the data direction register of I/O port 1
      -- Address $0001 is the data direction register of I/O port 2
      -- Address $0002 is I/O port 1
      -- Address $0003 is I/O port 2
      if (Address(5 downto 2) = "0000") then
        Data_Out_Int <= IOPORT_Q_In;
        IOPORT_CS    <= vma;      
        UART_CS      <= INACTIF;
        TIMER_CS     <= INACTIF;
      -- Addresses $0008 -- $000E are used for the TIMER registers
      elsif (Address(5 downto 0) > "000111" and Address(5 downto 0) < "001111") then
        Data_Out_Int <= Timer_Q_In;
        TIMER_CS     <= vma;
        UART_CS      <= INACTIF;
        IOPORT_CS    <= INACTIF;
      -- Addresses $0010 -- $0013 are used for the UART registers
      elsif (Address(5 downto 0) >"001111" and Address(5 downto 0) < "010100") then
        Data_Out_Int <= UART_Q_In;
        UART_CS      <= vma;
        TIMER_CS     <= INACTIF;
        IOPORT_CS    <= INACTIF;
      -- Addresses $0014 -- $001F are out of range
      elsif (Address(5 downto 0) >"010011" and Address(5 downto 0) < "100000") then
        Data_Out_Int <= x"FF";
        UART_CS      <= INACTIF;
        TIMER_CS     <= INACTIF;
        IOPORT_CS    <= INACTIF;
      -- The addresses are mirrored in the $0020 -- $003F address range
      else
        Data_Out_Int <= Address(7 downto 0);
        UART_CS      <= INACTIF;
        TIMER_CS     <= INACTIF;
        IOPORT_CS    <= INACTIF;
      end if;
    -- Internal RAM management
    -- Management of BANK0 and BANK1 of the internal RAM
    -- Bit 7 set indicates a BANK0 or BANK1 location.
    -- 10000000 --> #$80 BANK0
    -- 10111111 --> #$BF BANK0
    -- 11000000 --> #$C0 BANK1
    -- 11111111 --> #$FF BANK1
    else
      UART_CS   <= INACTIF;
      TIMER_CS  <= INACTIF;
      IOPORT_CS <= INACTIF;
      case BankAddress is 
        -- The addresses are mirrored in the $0040 -- $007F address range
        when "01" => 
          -- Internal RAM disabled
          BANK0_CS     <= INACTIF;
          BANK1_CS     <= INACTIF;
          Data_Out_Int <= Address(7 downto 0);
        -- BANK1 management ($00C0 - $00FF)
        when "11" => 
          Data_Out_Int <= Q_In_High;
          BANK1_CS     <= vma;
          BANK0_CS     <= INACTIF;
        -- BANK0 management ($0080 - $00BF)
        when "10" => 
          Data_Out_Int <= Q_In_Low;
          BANK0_CS     <= vma;
          BANK1_CS     <= INACTIF;
        -- Out of range
        when others =>
          Data_Out_Int <= x"FF";
          BANK0_CS     <= INACTIF;
          BANK1_CS     <= INACTIF;      
      end case;
    end if;
  -- Addresses $FFFF - $0100 are free for use
  else
    Data_Out_Int <= Data_In;
    BANK0_CS     <= INACTIF;
    BANK1_CS     <= INACTIF;
    UART_CS      <= INACTIF;
    TIMER_CS     <= INACTIF;
    IOPORT_CS    <= INACTIF;
  end if;
end process;

----------------------------------------------------------------------
--
-- Internal RAM read/write signal management
--
----------------------------------------------------------------------
process(BANK0_CS, BANK1_CS, RW)
begin
  We_Low  <= BANK0_CS and (not RW);
  We_High <= BANK1_CS and (not RW);
end process;

end Behavioral;

