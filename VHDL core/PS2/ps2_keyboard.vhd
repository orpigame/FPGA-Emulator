----------------------------------------------------------------------------------
-- Company: 
-- Author: Denis Laurens 
-- 
-- Create Date:    09:41:40 03/28/2015 
-- Design Name: 
-- Module Name:    ps2_keyboard - Behavioral 
-- Project Name: 
-- Target Devices: XC7A15T 
-- Tool versions: 
-- Description: 
--
-- Dependencies: DEFINE.VHD  
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments: 
--
-- Deserialization of PS/2 keyboard data.
-- The data is available on the ps2_code vector on the rising edge of the
-- ps2_new_code signal.
-- 
-- COMMUNICATION PROTOCOL
-- Communication is synchronous serial, so there are 2 lines, one for
-- the clock (CLK) and the other for the data (Data).
-- Transmission uses 8-bit words, preceded by a
-- START bit (0) and followed by an odd parity bit and a STOP bit (1);
-- the message therefore consists of 11 bits; the transmission clock has a period of 100 us.
-- When the keyboard sends data, it is valid on a falling edge
--
-- PS2 CLK
--_____       ____      ____      ____      ____      ____      ____      ____      ____      ____      ____      ________ 
--     |     |    |    |    |    |    |    |    |    |    |    |    |    |    |    |    |    |    |    |    |    |            
--     |____ |    |____|    |____|    |____|    |____|    |____|    |____|    |____|    |____|    |____|    |____|
--
-- PS2 DATA             
--_____         ____      ____      ____      ____      ____      ____       ____      ____       ____       ______________           
--     |       | D0 |    | D1 |    | D2 |    | D3 |    | D4 |    | D5 |     | D6 |    | D7 |     |    |     |      
--     |_______|    |____|    |____|    |____|    |____|    |____|    |_____|    |____|    |____ |    |____ |    
--     START BIT                                                                                 PARITY        STOP BIT
------------------------------------------------------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_UNSIGNED.all;
use work.define.all;

entity ps2_keyboard is
  port( clk          : in  std_logic;                      
        ps2_clk      : in  std_logic;                     -- PS/2 keyboard clock
        ps2_data     : in  std_logic;                     -- PS/2 keyboard data
        ps2_code_new : out std_logic;                     -- Flag indicating new data
        ps2_code     : out std_logic_vector(7 downto 0)   -- Scancode
       ); 
end ps2_keyboard;

architecture BEHAVIORAL of ps2_keyboard is
signal Error         : std_logic;                     -- Parity, start and stop bit consistency signal
signal StartBitFound : std_logic;
signal RstCptBit     : std_logic;
--signal ErrorStartBit : std_logic;
signal STEP          : std_logic;
signal flipflops     : std_logic_vector(3 downto 0);  -- Input flip-flops
signal ps2_word      : std_logic_vector(10 downto 0); -- Shift register for the deserialized bits

signal CPtBits       : integer range 0 to 11 :=0;
signal CptTimeout    : integer range 0 to PS2_TimeOut;

begin

   PS2_Clk_PULLUP : entity work.PULLUP
     port map ( O => ps2_clk -- Pullup output (connect directly to top-level port)
              );

   PS2_DATA_PULLUP : entity work.PULLUP
     port map ( O => ps2_data -- Pullup output (connect directly to top-level port)
              );

-- Keyboard clock synchronization
-- The vector depth is 4 in order to avoid possible glitches
-- that could corrupt the data deserialization.
process(Clk, ps2_clk) 
begin
  if rising_edge(Clk) then
    flipflops <= flipflops(2 downto 0)&ps2_clk;
  end if;
end process;

-- Keyboard data deserialization
-- on a falling edge of the clock.
process(RstCptBit, Clk, flipflops)
begin
  -- Rst
  if(RstCptBit=ACTIF) then
    CPtBits <= 0;
  -- Rising edge
  elsif rising_edge(Clk) then
    -- Falling edge of ps2_clk
    if (flipflops = "1000") then
      -- Bit deserialization
      ps2_word <= ps2_data & ps2_word(10 downto 1); 
      CPtBits  <= CPtBits + 1; 
    end if;    
  end if;
end process;

-- Start bit search
StartBitFound <= ACTIF when(CPtBits=1 and ps2_data=INACTIF) else
                 INACTIF;
                 
---- Start bit error
--ErrorStartBit <= ACTIF when(CPtBits=1 and ps2_data=ACTIF) else
--                 INACTIF;
    
-- Parity, START and STOP consistency check.
Error <= not (not ps2_word(0) and ps2_word(10) and (ps2_word(9) xor ps2_word(8) xor
                  ps2_word(7) xor ps2_word(6) xor ps2_word(5) xor ps2_word(4) xor 
                  ps2_word(3) xor ps2_word(2) xor ps2_word(1)));  

-- Determination of the key ScanCode in ps2_code_new.
-- Generation of a one-Clk-period pulse indicating
-- a new key.
process(Clk, Error, flipflops, StartBitFound, CptTimeout)
begin 
  if rising_edge(clk) then  
    -- Wait start bit
    if(STEP=INACTIF) then
	  ps2_code_new <= INACTIF;
	  RstCptBit    <= INACTIF;
	  CptTimeout   <= 0;
	  
	  -- Wait for the start bit
      if(StartBitFound=ACTIF) then  
        STEP <= ACTIF;
      end if;
      
    -- Wait for the end of the data serialization
    else
      -- Check for a possible timeout on the line
      if (flipflops = "1000") then
        CptTimeout <= 0;
	  -- A key has been found, ps2_code_new is reset
	  elsif (CPtBits=11) then
	    -- Error check
	    if (Error = INACTIF) then
	      -- No error, the scancode is available
		  ps2_code_new <= ACTIF;
          RstCptBit    <= ACTIF;		  
		  ps2_code     <= ps2_word(8 downto 1); 
	    end if;	
	    STEP  <= INACTIF;
	  -- Timeout check
	  else
	    -- Timeout reached?
	    if(CptTimeout=PS2_TimeOut) then
	      RstCptBit  <= ACTIF;
	      STEP       <= INACTIF;
	    -- Cpt count
	    else
	      CptTimeout <= CptTimeout + 1;
	    end if;  
      end if;
    end if;
  end if;
end process;
  
end BEHAVIORAL;
