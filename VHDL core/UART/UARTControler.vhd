----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date:    17:16:22 03/25/2015 
-- Design Name: 
-- Module Name:    UARTControler - Behavioral 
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
-- UART management
-- 
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all;

entity UARTControler is
    Port ( Clk      : in  STD_LOGIC;
           Rst      : in  STD_LOGIC;
           Cs       : in  STD_LOGIC;
           Rw_n     : in  STD_LOGIC;
           Rd_n     : in  STD_LOGIC;
           TDRE     : in  STD_LOGIC;
           ORFE     : in  STD_LOGIC;
           RDRF     : in  STD_LOGIC;
           Addr     : in  STD_LOGIC_VECTOR(1 downto 0);
           Data_In  : in  STD_LOGIC_VECTOR(7 downto 0);
           QRx_In   : in  STD_LOGIC_VECTOR(7 downto 0);
           Load     : out STD_LOGIC;  
           RAZ      : out STD_LOGIC;
           Baudrate : out STD_LOGIC_VECTOR(1 downto 0);
           QTx_Out  : out STD_LOGIC_VECTOR(7 downto 0);
           Data_Out : out STD_LOGIC_VECTOR(7 downto 0) 
         );
end UARTControler;

architecture Behavioral of UARTControler is

-----------------------------------------------------------------------------
-- Signals
-----------------------------------------------------------------------------
signal RAZ_TDRE       : std_logic;
signal FmCS           : std_logic;

signal Delayed_RDRF   : std_logic := INACTIF;
signal Enable_RDRF    : std_logic := INACTIF;

signal Cs_flipflops   : std_logic_vector(1 downto 0);  
signal Load_flipflops : std_logic_vector(1 downto 0); 

signal Int_Baudrate   : std_logic_vector(1 downto 0);

--             Command register $00
-----------+--------+--------+--------+--------+--------+--------+--------+
--  xxxx   | xxxx   |  xxxx  |  xxx   |   xxx  |  xxx   |   S1   |   S0   |
-----------+--------+--------+--------+--------+--------+--------+--------+
-- This register controls the operation of the transmitter and the receiver.
-- Bits S1..S0 are used to control the serial line baud rate.
----+------+-------+
--  |   0  |   0   |   BaudRate = 115200Bits
----+------+-------+
--  |  0   |   1   |   BaudRate = 57600Bits
----+------+-------+
--  |  1   |   0   |   BaudRate = 19200Bits
----+------+-------+
--  |   1  |   1   |   BaudRate = 9600Bits
----+------+-------+

--             Status and control register $01
-----------+--------+--------+--------+--------+--------+--------+--------+
--  RDRF   | ORFE   |  TDRE  |  xxx   |   xxx  |  xxx   |   xxx  |   xxx  |
-----------+--------+--------+--------+--------+--------+--------+--------+
-- TDRE : Bit set, data has been transmitted,
-- ORFE : Bit set, START/STOP reception error or overrun,
-- RDRF : Bit set, data is available in the receive buffer.
-- The flags are write-only.

-- Timer control/status register bits
--
constant TRCSR_RDRF : integer := 7; -- Receive Data Register Full
constant TRCSR_ORFE : integer := 6; -- Over Run Framing Error
constant TRCSR_TDRE : integer := 5; -- Transmit Data Register Empty

--             Receive register $02
-----------+--------+--------+--------+--------+--------+--------+--------+
--    D7   |   D6   |   D5   |   D4   |   D3   |   D2   |   D1   |   D0   |
-----------+--------+--------+--------+--------+--------+--------+--------+
-- Serial data receive buffer

--             Transmit register $03
-----------+--------+--------+--------+--------+--------+--------+--------+
--    D7   |   D6   |   D5   |   D4   |   D3   |   D2   |   D1   |   D0   |
-----------+--------+--------+--------+--------+--------+--------+--------+
-- Serial data transmit buffer

begin
-----------------------------------------------------------------------------
-- Rx&Tx controller implementation, read side
-----------------------------------------------------------------------------
process(Clk, Cs, Rd_n, Addr, Int_Baudrate, QRx_In, TDRE, RDRF, ORFE, Enable_RDRF, Delayed_RDRF)
begin
  -- Wait for the rising edge
  if rising_edge(Clk) then
    -- This routine clears the RDRF signal,
	-- then drives the Delayed_RDRF signal high
	-- to signal the presence of a byte.
	-- This mechanism is important because it ensures
	-- proper handling of the RDRF flag.
    if (RDRF=ACTIF) then
	   -- A byte has been received
	   Enable_RDRF <= ACTIF;
      -- Request to clear the RDRF status
      RAZ         <= ACTIF;	
    -- No byte received
	else
	  -- If the Enable_RDRF flag is set, a byte is present:
      -- the Delayed_RDRF flag is driven high
      if (Enable_RDRF=ACTIF) then
        Delayed_RDRF <= ACTIF;
		Enable_RDRF  <= INACTIF;
      end if;
		-- Clear the receive buffer clear-request flag
      RAZ <= INACTIF;	
    end if;	  
  
    -- Check for a read request
    if (Cs=ACTIF) and (Rd_n=INACTIF) then
      -- Address $10, command register
      if (Addr = "00") then
        Data_Out <= "000000"&Int_Baudrate;
      
      -- Address $11, status register
      elsif (Addr = "01") then
        -- Transmit signals
        Data_Out(TRCSR_TDRE) <= TDRE;
        -- Return the delayed RDRF signal
	    Data_Out(TRCSR_RDRF) <= Delayed_RDRF;
        -- Return the ORFE signal
	    Data_Out(TRCSR_ORFE) <= ORFE;
      
      -- Address $12, receive register
      elsif (Addr = "10") then
        -- Read the receive register if Delayed_RDRF is ACTIVE
        if (Delayed_RDRF=ACTIF) then
          -- Clear the byte-present flag
          Delayed_RDRF <= INACTIF;
		  -- Fetch the data
          Data_Out     <= QRx_In;
        end if; 
        
      -- Address $13, transmit register
      else
        Data_Out <= (others=>'0');
      end if;
    else
      Data_Out <= (others=>'0');
    end if;
  end if;
end process;

-----------------------------------------------------------------------------
-- Rx&Tx controller implementation, write side
-----------------------------------------------------------------------------
process(Clk, Rst, FmCS, Rw_n, Addr, Data_In, TDRE)
begin
  if (Rst=ACTIF) then
    -- The baud rate is 0 by default
    Int_Baudrate <= "00";
    -- Set the transmit signal to INACTIVE
    RAZ_TDRE <= ACTIF;
  elsif Rising_edge(Clk) then 
    -- Clear the RAZ_TDRE signal
    RAZ_TDRE <= INACTIF;
    -- Wait for the rising edge of CS
    if (FmCS=ACTIF) and (Rw_n=INACTIF) then
      -- Address $10, command register
      if (Addr="00") then
        Int_Baudrate <= Data_In(1 downto 0);
       
      -- Address $13, a character can be transmitted if TDRE is ACTIVE
      elsif (Addr="11") then
        -- A character can be transmitted if TDRE is ACTIVE
        RAZ_TDRE <= ACTIF;
        QTx_Out  <= Data_In; 
      
      --
      else
        Int_Baudrate <= Int_Baudrate;
      end if;
    end if;  
  end if;
end process;

-----------------------------------------------------------------------------
-- Transmit/receive IRQ management
-----------------------------------------------------------------------------
process(Clk, Rst, RAZ_TDRE, Cs)
begin
  if (Rst=ACTIF) then
    Cs_flipflops   <= "00";
    Load_flipflops <= "00";

  elsif Rising_edge(Clk) then 
    -- Synchronization and storage of the current and n-1 states of the Cs signal
    Cs_flipflops(0) <= Cs;
    Cs_flipflops(1) <= Cs_flipflops(0);  
    
    -- Synchronization and storage of the current and n-1 states of Load
    Load_flipflops(0) <= RAZ_TDRE;
    Load_flipflops(1) <= Load_flipflops(0);
  end if;
end process;

-- Wait for the falling edge of RAZ_TDRE
Load <= ACTIF when (Load_flipflops = "01") else 
        INACTIF;

-- Wait for the rising edge of the FmCS chip select
FmCS <= ACTIF when (Cs_flipflops = "01") else 
        INACTIF; 

Baudrate <= Int_Baudrate;

end Behavioral;

