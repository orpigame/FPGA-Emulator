----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date:    20:50:13 03/23/2015 
-- Design Name: 
-- Module Name:    RxUnit - Behavioral 
-- Project Name: 
-- Target Devices: XC7A15T
-- Tool versions: 
-- Description:    Implementation of a simple serial receiver. 
--                 The RX line is sampled 8 times based on the TopRx clock, and the value is stored in the middle of the time interval. 
--                 The line format is START + DATA + STOP + STOP. No parity is supported.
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
           RxOk  : out STD_LOGIC; 
           Qout  : out STD_LOGIC_VECTOR (7 downto 0)
         );
end RxUnit;

architecture Behavioral of RxUnit is

-------------------------------------------------------------------------
--		State list  
-------------------------------------------------------------------------
type liste_etat_seq_systeme is 	(WAIT_START, SHIFT_BIT, CHECK);
signal STEP : liste_etat_seq_systeme;	

signal trig_bit            : std_logic;
signal front_desc_rx       : std_logic;
signal front_start         : std_logic;
signal horloge_deserialise : std_logic;  -- f=8 times the flow rate on the line
signal sr_rx               : std_logic_vector(1 downto 0);
signal compteur            : std_logic_vector(2 downto 0);	
signal QShift              : std_logic_vector(9 downto 0); -- SHIFT bits register  

signal Cpt_Bit             : integer range 0 to 9; -- Bit counter

begin

--------------------------------------------------------
--                     Deserializer                   --
--------------------------------------------------------
process(Rst, Clk, front_desc_rx, trig_bit, STEP, Cpt_Bit)
begin
  -- Reset du module
  if (Rst=ACTIF) then
    RxOk <= INACTIF;
    STEP <= WAIT_START; 
  -- 
  elsif Rising_Edge(Clk) then
    -- Waiting for the start bit
    if (STEP=WAIT_START) then
      -- Waiting for falling edge, start bit is found
      if (front_desc_rx=ACTIF) then
        QShift  <= (others=>'0');
        Cpt_Bit <= 0;
        STEP    <= SHIFT_BIT;
      --
      else
        RxOk <= INACTIF;   
      end if;  

	-- Deserializing is started
    elsif (STEP=SHIFT_BIT) then
      -- Waiting for the Deserialized top signal
	  if (trig_bit=ACTIF) then	
        -- On empile les bits un par un et en commencant par le LSB
        QShift(Cpt_Bit) <= sr_rx(0);
        -- Stack the bits one by one and starting with the LSB     
        if (Cpt_Bit=9) then 
          STEP <= CHECK; 
        --
        else
          Cpt_Bit <= Cpt_Bit + 1;
        end if;
      end if;  

	-- Checking STEP <= CHECK
    else
      -- Un caractere est reeu
      RxOk <= ACTIF;      
      Qout <= QShift(8 downto 1);
      STEP <= WAIT_START;
    end if;
  end if;
end process;

-------------------------------------------
-- Generation of the serialization clock --
-------------------------------------------
process (Rst, Clk)
begin
  if (Rst=ACTIF) then
    horloge_deserialise <= INACTIF;
  --
  elsif rising_edge(Clk) then
	horloge_deserialise <= TopRx;
  end if;
end process;	

-------------------------------------------------------
--			RX channel sampling                      --
-- 		eight times faster than the actual flow rate --
-------------------------------------------------------
process (Rst, Clk, Rx)
begin
  if (Rst=ACTIF) then 
	sr_rx <= (others=>'1'); 
  --
  elsif rising_edge(Clk) then
	if (horloge_deserialise=ACTIF) then
	  sr_rx <= sr_rx(0) & RX;	 
	end if;
  end if;	
end process;

-- Waiting for falling edge to resynchronize the deserializer
front_desc_rx <= not (sr_rx(0)) and sr_rx(1);  
--resynchronize on edge of start bit only
front_start <= ACTIF when (front_desc_rx=ACTIF and STEP=WAIT_START) else 
               INACTIF;

-------------------------------------
-- clock pulse counter_deserialize --
-------------------------------------
process(Rst, Clk, front_start)
begin
  if (rst=ACTIF or front_start=ACTIF) then 
    compteur <= (others=>'0');	-- resync counter to read "center" of bit
  --
  elsif rising_edge(Clk) then  
    if (horloge_deserialise=ACTIF) then	
	  compteur <= compteur + '1';	-- 3-bit counter resets to 0 every 8 steps
	end if;	
  end if;		
end process;

-- counter at 3 = center of the bit => best chance of having correct data
trig_bit <= ACTIF when(compteur="011" and horloge_deserialise=ACTIF) else 
            INACTIF;
		

end Behavioral;

