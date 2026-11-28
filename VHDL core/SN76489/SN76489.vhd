----------------------------------------------------------------------------------
-- Company: 
-- Author: Denis Laurens 
-- 
-- Create Date:    09:41:40 03/28/2025 
-- Design Name: 
-- Module Name:    SN76489 - Behavioral 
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
-- The output attenuation are not used but only to tuen off channel.
---------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_UNSIGNED.all;
use work.define.all;

entity SN76489 is
  port( clk          : in  std_logic;                      
        WE_n         : in  std_logic;   
        CE_n         : in  std_logic;   
        D            : in  std_logic_vector(7 downto 0);             
        Ready        : out std_logic;  
        A_OUT        : out std_logic               
       ); 
end SN76489;

architecture BEHAVIORAL of SN76489 is
signal clk_div16        : std_logic;
signal clk_div32        : std_logic;
signal LFSRClock        : std_logic;
signal RstRNG           : std_logic;
signal Deleyaed_Tone    : std_logic;
signal Fd_WE_n          : std_logic;
signal Freq1            : std_logic :='0';
signal Freq2            : std_logic :='0';
signal Freq3            : std_logic :='0';
signal Freq4            : std_logic :='0';
signal FB               : std_logic :='0';
signal C                : std_logic_vector(1 downto 0);
signal Channel          : std_logic_vector(1 downto 0); 
signal ShiftRate        : std_logic_vector(1 downto 0) :="00";
signal CntShiftRate     : std_logic_vector(1 downto 0) :="00";
signal Sr_WE_n          : std_logic_vector(1 downto 0) :="00";
signal SEL              : std_logic_vector(2 downto 0);  
signal Tone1Attenuation : std_logic_vector(3 downto 0);   
signal Tone2Attenuation : std_logic_vector(3 downto 0);  
signal Tone3Attenuation : std_logic_vector(3 downto 0); 
signal NoiseAttenuation : std_logic_vector(3 downto 0); 
signal CountDiv         : std_logic_vector(4 downto 0) :="11111";
signal Tone1Freq        : std_logic_vector(9 downto 0) :="0000000000";   
signal Tone2Freq        : std_logic_vector(9 downto 0) :="0000000000";   
signal Tone3Freq        : std_logic_vector(9 downto 0) :="0000000000";  
signal Cnt1Freq         : std_logic_vector(9 downto 0) :="0000000000";   
signal Cnt2Freq         : std_logic_vector(9 downto 0) :="0000000000";   
signal Cnt3Freq         : std_logic_vector(9 downto 0) :="0000000000";
signal m_RNG            : std_logic_vector(14 downto 0):="100000000000000";

-- Constant
constant Ch0            : std_logic_vector(1 downto 0) :="00"; 
constant Ch1            : std_logic_vector(1 downto 0) :="01";
constant Ch2            : std_logic_vector(1 downto 0) :="10";
constant Ch3            : std_logic_vector(1 downto 0) :="11";
constant R0             : std_logic_vector(2 downto 0) :="000";
constant R1             : std_logic_vector(2 downto 0) :="010";
constant R2             : std_logic_vector(2 downto 0) :="100";
constant R3             : std_logic_vector(2 downto 0) :="110";
constant R4             : std_logic_vector(2 downto 0) :="001";
constant R5             : std_logic_vector(2 downto 0) :="011";
constant R6             : std_logic_vector(2 downto 0) :="101";
constant R7             : std_logic_vector(2 downto 0) :="111";

constant feedbackmask   : std_logic_vector(14 downto 0):="100000000000000";

begin
------------------------- 
-- Shift register WE_n --
------------------------- 
process(Clk, WE_n)
begin
  if rising_edge(Clk) then
    Sr_WE_n <= Sr_WE_n(0)&WE_n;
  end if;
end process; 

-- Falling edge detection Sr_WE_n
Fd_WE_n <= ACTIF when(Sr_WE_n="10") else
           INACTIF;

--------------------------------------
--   Write parameters               --
--------------------------------------
process(Clk, CE_n, Fd_WE_n, SEL, Channel) 
begin
  if Rising_edge(Clk) then
    -- Waiting for We and CE low level
    if(CE_n=INACTIF and Fd_WE_n=ACTIF) then
      -- LatchData
      if(D(7)=ACTIF) then
        case SEL is
          -- Tone 1 Frequency
          when R0 =>
            Channel <= C;
            Tone1Freq(3 downto 0) <= D(3 downto 0);  
          
          -- Tone 2 Frequency
          when R1 =>
            Channel <= C;
            Tone2Freq(3 downto 0) <= D(3 downto 0);
           
          -- Tone 3 Frequency
          when R2 =>
            Channel <= C;
            Tone3Freq(3 downto 0) <= D(3 downto 0); 
          
          -- Noise Control        
          when R3 => 
            -- Reset seed noise
            RstRNG <= ACTIF;
            ShiftRate <= D(1 downto 0);
            FB        <= D(2);
           
          -- Tone 1 Attenuation
          when R4 =>  
            Tone1Attenuation <= D(3 downto 0);   
 
          -- Tone 2 Attenuation       
          when R5 =>  
            Tone2Attenuation <= D(3 downto 0);  

          -- Tone 3 Attenuation        
          when R6 =>  
            Tone3Attenuation <= D(3 downto 0);  
 
          -- Noise Attenuation       
          when others => 
            NoiseAttenuation <= D(3 downto 0); 
        end case;
        
      -- Data
      else
        case Channel is   
          -- Tone 1 Frequency
          when Ch0  =>
            Tone1Freq(9 downto 4) <= D(5 downto 0);  
          
          -- Tone 2 Frequency
          when Ch1  =>
            Tone2Freq(9 downto 4) <= D(5 downto 0);
           
          -- Tone 3 Frequency
          when Ch3  =>
            Tone3Freq(9 downto 4) <= D(5 downto 0); 
          
          -- Noise Control        
          when others => 
            NULL;
        end case;
      end if;
    --
    else
      RstRNG <= INACTIF;
    end if;
  end if;
end process;

-- REGISTER ADDRESS FIELD
SEL <= D(6 downto 4);

-- Channel
C <= D(6 downto 5);

-- READY 
Ready <= CE_n;

--Tone1Attenuation <= "1111";
--Tone2Attenuation <= "1111";
--Tone3Attenuation <= "1111";
--NoiseAttenuation <= "0000";

--Tone1Freq <= "0000000011";
--Tone2Freq <= "0000000001";
--Tone3Freq <= "0000000100";

--ShiftRate <= "00";
--fb <= '1';

---------------------------
-- Input Clock div by 16 --
-- Input Clock div by 32 --
------------------------ --
process(Clk) 
begin
  if rising_edge(Clk) then
    CountDiv <= CountDiv-1;
  end if;
end process;

-- Input clk divide by 16 used for the tone frequency
clk_div16 <= CountDiv(3);

-- Input clk divide by 32 used for the noise frequency
clk_div32 <= CountDiv(4);

-----------------------------------------------------------
--                   Tone 1 frequency                    --
--                                                       --
--                                                       --
--                        Input clock (Hz) (3579545)     --
--  Frequency (Hz) = ----------------------------------  --
--                     2 x register value x divider (16) --
-----------------------------------------------------------
process(clk_div16, Tone1Attenuation) 
begin
  if rising_edge(clk_div16) then
    -- No frequency when ToneAttenuation is x"F"
    if(Tone1Attenuation=x"F") then
      Freq1 <= INACTIF;
    -- Compare Frequency counter and frequency parameter
    elsif(Cnt1Freq=Tone1Freq) then
      -- Toggle output frequceny signal
      Freq1 <= not Freq1;
      -- Reset counter
      Cnt1Freq <= "0000000001";
    --
    else
      -- Increase counter
      Cnt1Freq <= Cnt1Freq + 1;
    end if;
  end if;
end process;

-----------------------------------------------------------
--                   Tone 2 frequency                    --
--                                                       --
--                                                       --
--                        Input clock (Hz) (3579545)     --
--  Frequency (Hz) = ----------------------------------  --
--                     2 x register value x divider (16) --
-----------------------------------------------------------
process(clk_div16, Tone2Attenuation) 
begin
  if rising_edge(clk_div16) then
    -- No frequency when ToneAttenuation is x"F"
    if(Tone2Attenuation=x"F") then
      Freq2 <= INACTIF;
    -- Compare Frequency counter and frequency parameter
    elsif(Cnt2Freq=Tone2Freq) then
      -- Toggle output frequceny signal
      Freq2 <= not Freq2;
      -- Reset counter
      Cnt2Freq <= "0000000001";
    --
    else
      -- Increase counter
      Cnt2Freq <= Cnt2Freq + 1;
    end if;
  end if;
end process;

-----------------------------------------------------------
--                   Tone 3 frequency                    --
--                                                       --
--                                                       --
--                        Input clock (Hz) (3579545)     --
--  Frequency (Hz) = ----------------------------------  --
--                     2 x register value x divider (16) --
-----------------------------------------------------------
process(clk_div16, Tone3Attenuation) 
begin
  if rising_edge(clk_div16) then
    -- No frequency when ToneAttenuation is x"F"
    if(Tone3Attenuation=x"F") then
      Freq3 <= INACTIF;
    -- Compare Frequency counter and frequency parameter
    elsif(Cnt3Freq=Tone3Freq) then
      -- Toggle output frequceny signal
      Freq3 <= not Freq3;
      -- Reset counter
      Cnt3Freq <= "0000000001";
    --
    else
      -- Increase counter
      Cnt3Freq <= Cnt3Freq + 1;
    end if;
  end if;
end process;

-----------------------------------------------------------
--                   Noise frequency                     --
--                                                       --
-- NFO NFl SHIFT RATE                                    --
--  0  0    N/512                                        --
--  0  0    NI1024                                       --
--  1  0    N/2048                                       --
--  1  1   Tcne Generator #3 Output                      --
-----------------------------------------------------------
process(clk_div32, NoiseAttenuation) 
begin
  if rising_edge(clk_div32) then
    -- No frequency when ToneAttenuation is x"F"
    if(NoiseAttenuation=x"F") then
      Freq4 <= INACTIF;
    -- Compare Frequency counter and frequency parameter
    elsif(CntShiftRate=ShiftRate) then
      -- Toggle output frequceny signal
      Freq4 <= not Freq4;
      -- Reset counter
      CntShiftRate <= (others=>'0');
    --
    else
      -- Increase counter
      CntShiftRate <= CntShiftRate + 1;
    end if;
  end if;
end process;

-- If ShiftRate="11" then frequency noise uses frequency tone 3 clock
LFSRClock <= Freq3 when(ShiftRate="11") else
             Freq4;
             
 -----------------------------------------------------------------------
--                           LFSR noise                               --
--                                                                    --
-- The input bit is determined by an XOR feedback network.            -- 
-- There are two types: an external network, where the XOR            --
-- gates are external to the shift register, and internal,            --
-- where they are between bits. Both are discussed below.             --
-- Certain bits are used as inputs to the XOR gates; these            --
-- are the "tapped" bits. An n-bit shift register can generate        --       
-- pseudo-random sequences with periodicity up to 2n - 1,             --  
-- depending on the tapped bits.                                      -- 
--                                                                    -- 
-- WHITE NOISE                                                        -- 
-- Colecovision, the tapped bits are bits 0 and 1 ($0003),            -- 
-- fed back into bit 14. For the Tandy 1000, the tapped bits          --  
-- are bits 0 and 4 ($0011), fed back into bit 14.                    -- 
--                                                                    -- 
-- PERIODIC NOISE                                                     -- 
-- For all variants, only bit 0 is tapped, ie. the output bit is      -- 
-- also the input bit. The effect of this is to output the contents   -- 
-- of the shift register in loop of the same length (16 bits for the  -- 
-- SMS (1 and 2), Genesis and Game Gear, 15 bits for SG-1000, OMV,    --
-- BBC Micro, SC-3000H, ColecoVision and Tandy 1000; other systems    --
-- need investigation).                                               -- 
--  (SN76489 - Development - SMS Power!                               --
------------------------------------------------------------------------
process(RstRNG, LFSRClock) 
begin
  if(RstRNG=ACTIF) then
    m_RNG <= feedbackmask;
  --
  elsif rising_edge(LFSRClock) then
    -- Shfi register
    m_RNG <= m_RNG(0)&m_RNG(14 downto 1);
    -- White noise
    if(FB=ACTIF) then
      m_RNG(14) <= m_RNG(0) xor m_RNG(1);
    end if;
  end if;
end process;

 -----------------------------------
--       AUDIO OUTPUT             --
--                                --
-- The three tome frequency and   --
-- noise are mixed to make only   --
-- one output.                    --
--                                --
-- The tone frequency are delayed --
-- to compensate the one cycle    --
-- noise delay process            --
------------------------------------
process(Clk) 
begin
  if rising_edge(Clk) then
    Deleyaed_Tone <= Freq1 or Freq2 or Freq3;
    A_OUT <= Deleyaed_Tone or m_RNG(0);
  end if;
end process;

end BEHAVIORAL;
