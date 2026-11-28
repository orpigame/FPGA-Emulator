----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date:    19:36:55 03/24/2015 
-- Design Name: 
-- Module Name:    TxUnit - Behavioral 
-- Project Name: 
-- Target Devices: XC7A15T
-- Tool versions: 
-- Description:    Simple serial transmitter implementation.
--
-- Dependencies:   DEFINE.VHD
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments:
--
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all;

entity TxUnit is
    Port ( Clk   : in  STD_LOGIC;
           Rst   : in  STD_LOGIC;
           TopTx : in  STD_LOGIC;
           Load  : in  STD_LOGIC;
           Qin   : in  STD_LOGIC_VECTOR (7 downto 0);
           TX    : out STD_LOGIC;
           TDRE  : out STD_LOGIC
         );
end TxUnit;

architecture Behavioral of TxUnit is

-------------------------------------------------------------------------
-- State machine states
-------------------------------------------------------------------------
type liste_etat_seq_systeme is (IDLE, WAIT_TOP, SERIALIZATION);
signal STEP : liste_etat_seq_systeme;	

signal Cpt_Center : std_logic_vector(2 downto 0);  -- Tick pulse counter
signal Qout       : std_logic_vector(10 downto 0); -- Bit shift register

signal Cpt_Bit    : integer range 0 to 10; -- Bit counter

begin

-------------------------------------------
--            Serialization
-------------------------------------------
process(Clk, Rst, Load, Qin)
begin
  if (Rst=ACTIF) then
    Cpt_Bit <= 0;
    Qout    <= (others=>'1'); -- The line is held high
    TDRE    <= ACTIF;
    STEP    <= IDLE;
    
  elsif rising_edge(Clk) then
    -- Idle, waiting
    if (STEP=IDLE) then
      -- Wait for the pulse to start processing
      if (Load=ACTIF) then
        Cpt_Bit    <= 0;
        Cpt_Center <= "000";
        Qout       <= "11"&Qin&"1"; -- 2 STOP BITS + DATA + IDLE
        TDRE       <= INACTIF;      -- Transmitting
        STEP       <= WAIT_TOP;
      end if;
      
    -- Wait for the rising edge of the clock tick for synchronization
    elsif (STEP=WAIT_TOP) then
      if (TopTx = ACTIF) then 
        Qout(0) <= '0'; -- Send the START bit
        STEP    <= SERIALIZATION;
      end if;
      
    -- Serialization in progress
    else
      -- On each clock tick, the Cpt_Center vector is incremented
      if (TopTx = ACTIF) then 
          Cpt_Center <= Cpt_Center + 1;
        -- Wait for 8 clock ticks before sending a bit.
        if (Cpt_Center="111") then 
          if (Cpt_Bit=10) then -- All bits have been sent
            TDRE <= ACTIF; -- The transmit buffer is full
            STEP <= IDLE; 
          else          
            -- Increment the bit counter
            Cpt_Bit <= Cpt_Bit + 1;
          end if;
        end if;
      end if;
    end if;
  end if;
end process;

-- Data serialization
TX <= Qout(Cpt_Bit);

end Behavioral;

