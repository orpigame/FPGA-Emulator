--------------------------------------------------------------------------------
-- Company:           
-- Engineer:       D.LAURENS
--
-- Create Date:    18:15:56 25/01/11
-- Design Name:    
-- Module Name:    Define - Behavioral
-- Project Name:   
-- Target Device:  XC7A35T 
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

-- Active signals at '1'
constant ACTIF    : std_logic := '1';
constant INACTIF  : std_logic := '0';

-- Active signals at '0'
constant nACTIF   : std_logic := '0';
constant nINACTIF : std_logic := '1';

--FPGA base frequency in hertz
constant MEGAHERTZ      : integer := 1000000;
constant FREQUENCE_BASE : integer := 50*MEGAHERTZ;

-- Serial transmission speeds
constant Debit_115200bits : integer :=(FREQUENCE_BASE/(8*115200))-1; -- 115200 bauds 
constant Debit_57600bits  : integer :=(FREQUENCE_BASE/(8*57600))-1;  -- 57600 bauds 
constant Debit_19200bits  : integer :=(FREQUENCE_BASE/(8*19200))-1;  -- 19200 bauds 
constant Debit_9600bits   : integer :=(FREQUENCE_BASE/(8*9600))-1;   -- 9600 bauds 

-- Timeout for IDLE mode of the PS2_Keyboard module
constant PS2_Freq         : integer := 10000; -- For 10Khz, the listening time is 100us.
constant PS2_TimeOut      : integer :=(FREQUENCE_BASE/PS2_Freq)-1;

end DEFINE;
