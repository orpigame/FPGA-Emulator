----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date:    20:50:13 03/23/2015 
-- Design Name: 
-- Module Name:    RxUnit - Behavioral 
-- Project Name: 
-- Target Devices: XC7A15T
-- Tool versions: 
-- Description:    Simple serial receiver implementation. The RX line
--                 is sampled 8 times per bit using the TopRx clock,
--                 and the value is stored in the middle of the bit period.
--                 The line format is START + DATA + STOP + STOP.
--                 No parity is handled.
--
-- Dependencies:   DEFINE.VHD
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments: 
--
-- 
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all;

entity RxUnit is
    Port ( Clk   : in  STD_LOGIC;
           Rst   : in  STD_LOGIC;
           TopRx : in  STD_LOGIC;
           RX    : in  STD_LOGIC;
           ORFE  : out STD_LOGIC; 
           RDRF  : out STD_LOGIC; 
           Qout  : out STD_LOGIC_VECTOR (7 downto 0)
         );
end RxUnit;

architecture Behavioral of RxUnit is

-------------------------------------------------------------------------
-- State machine states
-------------------------------------------------------------------------
type liste_etat_seq_systeme is 	(WAIT_START, SHIFT_BIT, CHECK);
signal STEP : liste_etat_seq_systeme;	

signal trig_bit            : std_logic;
signal front_desc_rx       : std_logic;
signal front_start         : std_logic;
signal horloge_deserialise : std_logic;  -- f = 8 times the line baud rate
signal sr_rx               : std_logic_vector(1 downto 0);
signal Overflow            : std_logic_vector(1 downto 0);  -- Overflow counter
signal compteur            : std_logic_vector(2 downto 0);	
signal QShift              : std_logic_vector(10 downto 0); -- Bit shift register

signal Cpt_Bit             : integer range 0 to 10; -- Bit counter

begin

------------------------------------------------------------------------
--                            Deserialization                         --
------------------------------------------------------------------------
process(Rst, Clk, front_desc_rx, trig_bit, STEP, Cpt_Bit, Overflow)
begin
  -- Module reset
  if (Rst=ACTIF) then
    ORFE      <= INACTIF;    
    RDRF      <= INACTIF;
    Overflow  <= (others=>'0');
    STEP      <= WAIT_START; 
  -- 
  elsif Rising_Edge(Clk) then
    -- Wait for the start bit
    if (STEP=WAIT_START) then
      -- Detection of the falling edge indicating the start bit
      if (front_desc_rx=ACTIF) then
        ORFE      <= INACTIF;  
        Overflow  <= (others=>'0');
        QShift    <= (others=>'0');
        Cpt_Bit   <= 0;
        STEP      <= SHIFT_BIT;
      --
      else
        RDRF <= INACTIF;   
      end if;  

	-- Start of the deserialization
    elsif (STEP=SHIFT_BIT) then
      -- Wait for the deserialization tick
	  if (trig_bit=ACTIF) then	
        -- Shift the bits in one by one, starting with the LSB
        QShift(Cpt_Bit) <=sr_rx(0);
        -- All bits have been received, exit
        if (Cpt_Bit=10) then 
          -- Overflow management
          if (Overflow(1)=INACTIF) then
            Overflow <= Overflow + 1;
          end if;
          STEP <= CHECK; 
        else
          Cpt_Bit <= Cpt_Bit + 1;
        end if;
      end if;  

	-- Check, STEP <= CHECK
    else
      -- If Overflow(1) is ACTIVE, an OVERFLOW
      -- occurred: the receive buffer was not emptied
      -- fast enough.
      if (Overflow(1)=ACTIF) then
        ORFE <= ACTIF;
      else
        -- Data format check:
        -- the last two bits must be 1,
        -- corresponding to the 2 STOP bits.
        -- The first bit must be 0, corresponding to START.
        ORFE <= not(QShift(9)) or not(QShift(10)) or (QShift(0)); 
      end if;        
      -- A character has been received
      RDRF <= ACTIF;      
      Qout <= QShift(8 downto 1);
      STEP <= WAIT_START;
    end if;
  end if;
end process;

-------------------------------------------------------
-- Serial clock generation
-------------------------------------------------------
process (Rst, Clk)
begin
  if (Rst=ACTIF) then
    horloge_deserialise <= INACTIF;
  elsif rising_edge(Clk) then
	horloge_deserialise <= TopRx;
  end if;
end process;	

-------------------------------------------------------
-- RX line sampling
-- eight times faster than the actual baud rate
-------------------------------------------------------
process (Rst, Clk, Rx)
begin
  if (Rst=ACTIF) then 
	sr_rx <= (others=>'1');-- Idle at 1
  elsif rising_edge(Clk) then
	if horloge_deserialise='1' then
	  sr_rx <= sr_rx(0) & RX;	-- Shift register for start detection
	end if;
  end if;	
end process;

-- Falling edge search to resynchronize the deserializer
front_desc_rx <= not (sr_rx(0)) and sr_rx(1);  
-- Resynchronization on the start bit edge only
front_start <= ACTIF when (front_desc_rx=ACTIF and STEP=WAIT_START) else 
               INACTIF;

-------------------------------------------------------
-- Pulse counter of horloge_deserialise
-------------------------------------------------------
-- Only Rst clears the counter asynchronously. front_start is decoded from
-- sr_rx and STEP, so it is applied synchronously: a LUT driving the CLR pins
-- could glitch and clear the counter in the middle of a character (Vivado
-- methodology check LUTAR-1). front_start lasts until STEP leaves
-- WAIT_START, so the counter is still at 0 when the deserialization starts.
process(Rst, Clk)
begin
  if (rst=ACTIF) then
    compteur <= (others=>'0');
  elsif rising_edge(Clk) then
    -- Counter resynchronization to read at the "center" of the bit
    if (front_start=ACTIF) then
      compteur <= (others=>'0');
    elsif (horloge_deserialise=ACTIF) then
	  compteur <= compteur + '1';	-- 3-bit counter wraps to 0 every 8 steps
	end if;	
  end if;		
end process;

-- Counter at 3 = center of the bit => best chance of reading correct data
trig_bit <= ACTIF when(compteur="011" and horloge_deserialise=ACTIF) else 
            INACTIF;
		

end Behavioral;

