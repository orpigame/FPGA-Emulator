--------------------------------------------------------------------------------
-- Company:           
-- Engineer:       D.LAURENS
--
-- Create Date:    18:15:56 25/01/11
-- Design Name:    
-- Module Name:    Define - Behavioral
-- Project Name:   
-- Target Device:  XC3S500E
-- Tool versions:   
-- Description:
--
-- Dependencies:    
-- 
-- Revision:       1.0
-- Revision 0.01 - File Created
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;

PACKAGE DEFINE IS

-- Active-high signals
constant ACTIF    : std_logic := '1';
constant INACTIF  : std_logic := '0';

-- Active-low signals
constant nACTIF   : std_logic := '0';
constant nINACTIF : std_logic := '1';

-- Resolution type
constant LowResolution  : std_logic_vector(1 downto 0):="00";
constant HighResolution : std_logic_vector(1 downto 0):="01";
constant MX80           : std_logic_vector(1 downto 0):="10";

-- FPGA base frequency in hertz
constant MEGAHERTZ      : integer := 1000000;
constant FREQUENCE_BASE : integer := 50*MEGAHERTZ;

-- CPU frequencies for HECTOR I and HECTOR HR, HR+, HRX
constant H1Frequency : integer := 13; -- CPU frequency 50Mhz/2*(13+1) = 1.785Mhz instead of 1.781250Mhz
constant H2Frequency : integer := 4;  -- CPU frequency 50Mhz/2*(4+1) = 5Mhz.

-- Serial transmission rates
constant Debit_115200bits : integer :=(FREQUENCE_BASE/(8*115200))-1; -- 115200 baud
constant Debit_57600bits  : integer :=(FREQUENCE_BASE/(8*57600))-1;  -- 57600 baud
constant Debit_19200bits  : integer :=(FREQUENCE_BASE/(8*19200))-1;  -- 19200 baud
constant Debit_9600bits   : integer :=(FREQUENCE_BASE/(8*9600))-1;   -- 9600 baud

-- Timing for the IDLE mode of the PS2_Keyboard module
constant PS2_Freq         : integer := 10000; -- At 10Khz, the listening time is 100us.
constant PS2_TimeOut      : integer :=(FREQUENCE_BASE/PS2_Freq)-1;

-- SOFTWARE RESET key timing
constant FreqTempoInt     : integer := 9708; -- The interrupt duration is 103us:
constant TempoInt         : integer := (FREQUENCE_BASE/FreqTempoInt)-1; 

-- The low state lasts 10us for the nINT signal
constant f100000Hz : integer := 100000; -- 1/0.00001
constant T10us     : integer := (FREQUENCE_BASE/f100000Hz)-1; 

end DEFINE;
