----------------------------------------------------------------------------------
-- Author: D.LAURENS 
-- 
-- Create Date:    17:16:22 03/25/2015 
-- Design Name: 
-- Module Name:    UARTControler - Behavioral 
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
           Rw       : in  STD_LOGIC;
           TDRE     : in  STD_LOGIC;
           ORFE     : in  STD_LOGIC;
           RDRF     : in  STD_LOGIC;
           Addr     : in  STD_LOGIC_VECTOR(1 downto 0);
           Data_In  : in  STD_LOGIC_VECTOR(7 downto 0);
           QRx_In   : in  STD_LOGIC_VECTOR(7 downto 0);
           UART_Irq : out STD_LOGIC; 
           Load     : out STD_LOGIC;  
           EnTxOut  : out STD_LOGIC;
           EnRxIn   : out STD_LOGIC;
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
signal RAZ_TDRE : std_logic;
signal RAZ_RDRF : std_logic;
signal Irq_Tx   : std_logic;
signal Irq_Rx   : std_logic;

signal TDRE_flipflops     : std_logic_vector(1 downto 0);  
signal RDRF_flipflops     : std_logic_vector(1 downto 0); 
signal RAZ_RDRF_flipflops : std_logic_vector(1 downto 0); 
signal Load_flipflops     : std_logic_vector(1 downto 0); 

signal Int_Baudrate : std_logic_vector(1 downto 0);
signal StatReg      : Std_Logic_Vector(4 downto 0); -- status register

--             Command register $10
-----------+--------+--------+--------+--------+--------+--------+--------+
--  xxxx   | xxxx   |  xxxx  |  xxx   |   CC1  |  CC0   |   S1   |   S0   |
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
--
-- CC1..CC0 are not implemented
--
--

--             Status and control register $11
-----------+--------+--------+--------+--------+--------+--------+--------+
--  RDRF   | ORFE   |  TDRE  |  RIE   |   RE   |  TIE   |   TE   |   WU   |
-----------+--------+--------+--------+--------+--------+--------+--------+
-- WU   : Not implemented
-- TE   : enables the serial output (port2 bit 4) when bit 1 is set,
-- TIE  : enables the transmit interrupt when bit 2 is set,
-- RE   : enables the serial input (port2 bit 3) when bit 3 is set,
-- RIE  : enables the receive interrupt when bit 5 is set,
-- TDRE : Bit set, data has been transmitted,
-- ORFE : Bit set, START/STOP reception error or overrun,
-- RDRF : Bit set, data is available in the receive buffer.
-- The first 5 bits are read/write, while the last 3 bits
-- are write-only.

-- Timer control/status register bits
--
constant TRCSR_RDRF : integer := 7; -- Receive Data Register Full
constant TRCSR_ORFE : integer := 6; -- Over Run Framing Error
constant TRCSR_TDRE : integer := 5; -- Transmit Data Register Empty
constant TRCSR_RIE  : integer := 4; -- Receiver Interrupt Enable
constant TRCSR_RE   : integer := 3; -- Receiver Enable
constant TRCSR_TIE  : integer := 2; -- Transmit Interrupt Enable
constant TRCSR_TE   : integer := 1; -- Transmit Enable
constant TRCSR_WU   : integer := 0; -- Wake Up On Idle Line

--             Receive register $12
-----------+--------+--------+--------+--------+--------+--------+--------+
--    D7   |   D6   |   D5   |   D4   |   D3   |   D2   |   D1   |   D0   |
-----------+--------+--------+--------+--------+--------+--------+--------+
-- Serial data receive buffer

--             Transmit register $13
-----------+--------+--------+--------+--------+--------+--------+--------+
--    D7   |   D6   |   D5   |   D4   |   D3   |   D2   |   D1   |   D0   |
-----------+--------+--------+--------+--------+--------+--------+--------+
-- Serial data transmit buffer

begin
-----------------------------------------------------------------------------
-- Rx&Tx controller implementation, read side
-----------------------------------------------------------------------------
process(Cs, Rw, Addr, Int_Baudrate, StatReg, QRx_In, TDRE, RDRF, ORFE)
begin
  if (Cs=ACTIF) and (Rw=ACTIF) then
    -- Address $10, command register
    case Addr is
      when "00" =>
        Data_Out <= "000000"&Int_Baudrate;
        RAZ_RDRF <= INACTIF;
      
      -- Address $11, status register
      when "01" =>
        RAZ_RDRF <= INACTIF;
        -- Transmit signals
        Data_Out(TRCSR_TDRE) <= TDRE;
        -- Register read
        Data_Out(TRCSR_RIE downto TRCSR_WU) <= StatReg(TRCSR_RIE downto TRCSR_WU);
        -- Return RDRF and ORFE
        Data_Out(TRCSR_RDRF downto TRCSR_ORFE) <= RDRF&ORFE;
      
      -- Address $12, receive register
      when "10" =>
        -- Read the receive register if RDRF is ACTIVE
        if (RDRF=ACTIF) then
          -- Clear the RDRF and ORFE status
          RAZ_RDRF <= ACTIF;
          Data_Out <= QRx_In;
        --
        else
          Data_Out <= x"FF";
          RAZ_RDRF <= INACTIF;      
        end if; 
        
      -- Address $13, transmit register
      when others =>
        Data_Out <= x"FF";
        RAZ_RDRF <= INACTIF;
    end case;
  --
  else
    Data_Out <= x"FF";
    RAZ_RDRF <= INACTIF; 
  end if;
end process;

-----------------------------------------------------------------------------
-- Rx&Tx controller implementation, write side
-----------------------------------------------------------------------------
process(Clk, Rst, Cs, Rw, Addr, Data_In, TDRE)
begin
  if (Rst=ACTIF) then
    -- By default the status register is $20, BIT5 set
    StatReg      <= "00000";
    -- The baud rate is 0 by default
    Int_Baudrate <= "00";
    -- Set the transmit signal to INACTIVE
    RAZ_TDRE     <= ACTIF;
  --
  elsif Rising_edge(Clk) then 
    if(Cs=ACTIF) then
      -- Read BIT5 of the register
      if(Addr="01") and (Rw=ACTIF) then
        -- Transmit signals
        RAZ_TDRE <= TDRE;
      -- 
      elsif(Rw=INACTIF) then
        -- Address $10, command register
        case Addr is
          when "00" =>
            Int_Baudrate <= Data_In(1 downto 0);
          
          -- Address $11, status register
          when "01" =>
            -- Update the StatReg register
            StatReg(TRCSR_TIE) <= Data_In(TRCSR_TIE);
            StatReg(TRCSR_RIE) <= Data_In(TRCSR_RIE);
            -- Enable the Rx&Tx modules
            EnTxOut           <= Data_In(TRCSR_TE); 
            StatReg(TRCSR_TE) <= Data_In(TRCSR_TE);  
            EnRxIn            <= Data_In(TRCSR_RE);
            StatReg(TRCSR_RE) <= Data_In(TRCSR_RE); 
         
          -- Address $12, receive register
          when "10" =>
            RAZ_TDRE <= RAZ_TDRE;
           
          when others =>     
            -- A character can be transmitted if RAZ_TDRE and TDRE are ACTIVE
            if (RAZ_TDRE=ACTIF) and (TDRE=ACTIF) then -- Transmit command
              RAZ_TDRE <= INACTIF;
              QTx_Out  <= Data_In; 
            end if;     
        end case;
      end if;
    end if;  
  end if;
end process;

-----------------------------------------------------------------------------
-- Transmit/receive IRQ management
-----------------------------------------------------------------------------
process(Clk, Rst, RDRF, TDRE, RAZ_TDRE)
begin
  if(Rst=ACTIF) then
    TDRE_flipflops     <= "00";
    RDRF_flipflops     <= "00";
    RAZ_RDRF_flipflops <= "00";
    Load_flipflops     <= "11";
  --
  elsif Rising_edge(Clk) then 
    -- Synchronization and storage of the current and n-1 states of TDRE
    TDRE_flipflops(0) <= TDRE;
    TDRE_flipflops(1) <= TDRE_flipflops(0);  
    
    -- Synchronization and storage of the current and n-1 states of RDRF
    RDRF_flipflops(0) <= RDRF;
    RDRF_flipflops(1) <= RDRF_flipflops(0);  
    
    -- Synchronization and storage of the current and n-1 states of Load
    Load_flipflops(0) <= RAZ_TDRE;
    Load_flipflops(1) <= Load_flipflops(0);
    
    -- Synchronization and storage of the current and n-1 states of RAZ_RDRF
    RAZ_RDRF_flipflops(0) <= RAZ_RDRF;
    RAZ_RDRF_flipflops(1) <= RAZ_RDRF_flipflops(0);
  end if;
end process;

-- Wait for the falling edge of RAZ_TDRE
Load <= ACTIF when (Load_flipflops="10") else 
        INACTIF;

-- Wait for the rising edge of RAZ_RDRF
RAZ <= ACTIF when (RAZ_RDRF_flipflops="01") else 
       INACTIF;

-- Wait for the rising edge of TDRE
Irq_Tx <= ACTIF when (TDRE_flipflops="01" and StatReg(2)=ACTIF) else 
          INACTIF; 

-- Wait for the rising edge of RDRF
Irq_Rx <= ACTIF when (RDRF_flipflops="01" and StatReg(4)=ACTIF) else 
          INACTIF; 

-- Logical OR for the IRQ management
UART_Irq <= Irq_Tx or Irq_Rx;

Baudrate <= Int_Baudrate;

end Behavioral;

