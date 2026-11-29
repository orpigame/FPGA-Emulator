----------------------------------------------------------------------------------
-- Author: Denis Laurens
--
-- Create Date: 29.11.2026
-- Design Name:
-- Module Name: SN76477 - Behavioral
-- Project Name: MICRONIQUE Hector emulation
-- Target Devices: XC7A35T
-- Tool Versions: Vivado 2024.1
-- Description: Behavioural model of the Texas Instruments SN76477 complex
--              sound generator.
--
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments:
--
-- ********************************************************************************************************************
--                                   Reminder: operation of the SN76477
-- ********************************************************************************************************************
-- The SN76477 is an analog chip: every timing comes from an external capacitor
-- charged or discharged by a current set by an external resistor. This model
-- follows the measured behavioural model of MAME (src/devices/sound/sn76477.cpp):
-- each capacitor is an integrator whose voltage moves by a fixed step per sample,
-- between two thresholds. The steps are computed by the caller (see HectorSound)
-- from the resistor and capacitor values, and are passed as integer inputs.
--
-- Voltages are integers, 1 LSB = 4 nV (250_000_000 LSB per volt), updated once
-- per sample when Tick is active (1 MHz in HectorSound). A sample is computed
-- in 8 clock cycles (sequencer Step), one add and compare per cycle.
--
--   SLF   : capacitor between 0.33 V and 2.37 V, square output SlfFF.
--   VCO   : capacitor between 0.33 V and a ceiling = control voltage + 0.35 V,
--           control voltage = external pin 16 (VcoSel=0) or SLF capacitor
--           (VcoSel=1). Higher voltage -> lower frequency. Square output VcoFF,
--           AltFF toggles on each rising edge of VcoFF.
--   Noise : 31-bit LFSR clocked by the noise clock, filtered by an RC low-pass
--           with hysteresis (3.35 V / 0.74 V).
--   Mixer : logical AND of the selected generators (datasheet table 2).
--   Envelope (datasheet table 3) drives the attack/decay capacitor (0..4.44 V);
--           the output amplitude follows the A/D voltage through the measured
--           gain tables of MAME (out_pos_gain / out_neg_gain).
--   Inhibit: high = no sound (output at the 2.57 V centre level); a high-to-low
--           edge restarts the A/D capacitor at 0 V and triggers the one-shot.
--
--   Mixer (A + 2B + 4C) : 0 VCO, 1 SLF, 2 noise, 3 VCO.noise, 4 SLF.noise,
--                         5 SLF.VCO.noise, 6 SLF.VCO, 7 inhibit
--   Envelope (E1 + 2E2) : 0 VCO, 1 one-shot, 2 mixer only, 3 VCO alternating
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity SN76477 is
   port ( Rst         : in  std_logic;
          Clk         : in  std_logic;
          Tick        : in  std_logic;                     -- one sample (1 us)
          -- Control inputs (logic levels of the chip pins)
          Inhibit     : in  std_logic;                     -- pin 9, '1' = no sound
          MixerSel    : in  std_logic_vector(2 downto 0);  -- C (pin 27), B (pin 25), A (pin 26)
          EnvSel      : in  std_logic_vector(1 downto 0);  -- E2 (pin 28), E1 (pin 1)
          VcoSel      : in  std_logic;                     -- pin 22, '1' = SLF controls the VCO
          OneShotEnd  : in  std_logic;                     -- pin 23 driven high: one-shot ends
          VcoCtrl     : in  integer range 0 to 1250000000; -- pin 16 voltage (4 nV units)
          -- Capacitor steps per sample (4 nV units), computed from R and C
          SlfChg      : in  integer;
          SlfDis      : in  integer;
          VcoChg      : in  integer;
          VcoDis      : in  integer;
          NfChg       : in  integer;
          NfDis       : in  integer;
          AdChg       : in  integer;
          AdDis       : in  integer;
          NoiseInc    : in  integer;                       -- noise clock frequency (Hz)
          AmpSel      : in  std_logic;                     -- selects the amplitude table
          -- Output voltage at pin 13, in millivolts (715..3510, centre 2570)
          VoutMv      : out integer range 0 to 4095
        );
end SN76477;

architecture Behavioral of SN76477 is

constant ACTIF   : std_logic := '1';
constant INACTIF : std_logic := '0';

-- 1 volt in internal units (1 LSB = 4 nV)
constant VOLT : real := 250.0E6;
function V(x : real) return integer is
begin
  return integer(x * VOLT);
end function;

constant SAMPLE_RATE : integer := 1000000;          -- Tick frequency (Hz)

-- Thresholds (MAME sn76477.cpp)
constant SLF_MIN    : integer := V(0.33);
constant SLF_MAX    : integer := V(2.37);
constant VCO_MIN    : integer := V(0.33);
constant VCO_TO_SLF : integer := V(0.35);
constant VCO_GATE   : integer := V(2.72);          -- above: VCO saturated, no sound
-- The datasheet limits the VCO range to about 10:1: the ceiling never goes
-- below 0.33 V + 2.39 V / 10.
constant VCO_CEIL_MIN : integer := V(0.33 + 0.239);
constant NF_MAX     : integer := V(5.0);
constant NF_HIGH    : integer := V(3.35);
constant NF_LOW     : integer := V(0.74);
constant AD_MAX     : integer := V(4.44);
constant AD_RECIP   : integer := 43980;            -- round(2^40 / V(0.1))

-- Output levels, in millivolts, indexed by (A/D voltage * 10) = 0..44
-- out = 2.57 V + centre_to_peak * gain, clipped to 3.51 V / 0.715 V.
-- centre_to_peak = 3.818 * Rf / Ra + 0.03 (Rf = 100 k on the Hector).
type gain_t  is array (0 to 44) of real;
type level_t is array (0 to 44) of integer range 0 to 4095;

constant POS_GAIN : gain_t := (
  0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.01,
  0.03, 0.11, 0.15, 0.19, 0.21, 0.23, 0.26, 0.29, 0.31, 0.33,
  0.36, 0.38, 0.41, 0.43, 0.46, 0.49, 0.52, 0.54, 0.57, 0.60,
  0.62, 0.65, 0.68, 0.70, 0.73, 0.76, 0.80, 0.82, 0.84, 0.87,
  0.90, 0.93, 0.96, 0.98, 1.00);
constant NEG_GAIN : gain_t := (
  0.00,  0.00,  0.00,  0.00,  0.00,  0.00,  0.00,  0.00,  0.00, -0.01,
 -0.02, -0.09, -0.13, -0.15, -0.17, -0.19, -0.22, -0.24, -0.26, -0.28,
 -0.30, -0.32, -0.34, -0.37, -0.39, -0.41, -0.44, -0.46, -0.48, -0.51,
 -0.53, -0.56, -0.58, -0.60, -0.62, -0.65, -0.67, -0.69, -0.72, -0.74,
 -0.76, -0.78, -0.81, -0.84, -0.85);

function levels(gain : gain_t; ra : real) return level_t is
  variable r  : level_t;
  variable c2p, u : real;
begin
  c2p := 3.818 * 100.0E3 / ra + 0.03;
  for i in 0 to 44 loop
    u := 2.57 + c2p * gain(i);
    if u > 3.51  then 
      u := 3.51;  
    end if;
    
    if u < 0.715 then 
      u := 0.715; 
    end if;
    r(i) := integer(u * 1000.0);
  end loop;
  return r;
end function;

-- Amplitude resistor: 100 k (AmpSel='0') or 250 k (AmpSel='1'), see HectorSound
constant LVL_POS_0 : level_t := levels(POS_GAIN, 100.0E3);
constant LVL_NEG_0 : level_t := levels(NEG_GAIN, 100.0E3);
constant LVL_POS_1 : level_t := levels(POS_GAIN, 250.0E3);
constant LVL_NEG_1 : level_t := levels(NEG_GAIN, 250.0E3);
constant CENTRE_MV : integer := 2570;

-- Capacitor voltages
signal SlfCap : integer range 0 to 1250000000;
signal VcoCap : integer range 0 to 1250000000;
signal NfCap  : integer range 0 to 1250000000;
signal AdCap  : integer range 0 to 1250000000;
signal Ceil   : integer range 0 to 1250000000;  -- VCO ceiling of the sample

-- Flip-flops
signal SlfFF      : std_logic;
signal VcoFF      : std_logic;
signal AltFF      : std_logic;
signal NoiseBit   : std_logic;
signal NoiseFilt  : std_logic;
signal OneShotFF  : std_logic;
signal InhibitOld : std_logic;
signal AdReset    : std_logic;                    -- inhibit 1 -> 0 seen
signal Gate       : std_logic;                    -- envelope of the sample
signal Mix        : std_logic;                    -- mixer output of the sample
signal Idx        : integer range 0 to 44;        -- A/D voltage * 10

-- Noise generator
signal Rng       : std_logic_vector(30 downto 0);
signal NoiseAcc  : integer range 0 to 2*SAMPLE_RATE;

-- Sequencer: one sample is computed in 8 steps, one per clock cycle, so
-- that each step holds a single add and compare (timing at 50 MHz).
signal Step : integer range 0 to 8;

begin

process(Clk, Rst)
  variable fb   : std_logic;
  variable prod : unsigned(46 downto 0);
begin
  if (Rst=ACTIF) then
    SlfCap     <= SLF_MIN;
    VcoCap     <= VCO_MIN;
    NfCap      <= 0;
    AdCap      <= 0;
    Ceil       <= VCO_CEIL_MIN;
    SlfFF      <= INACTIF;
    VcoFF      <= INACTIF;
    AltFF      <= INACTIF;
    NoiseBit   <= INACTIF;
    NoiseFilt  <= INACTIF;
    OneShotFF  <= INACTIF;
    InhibitOld <= ACTIF;
    AdReset    <= INACTIF;
    Gate       <= INACTIF;
    Mix        <= INACTIF;
    Idx        <= 0;
    Rng        <= (others=>'0');
    NoiseAcc   <= 0;
    Step       <= 8;
    VoutMv     <= CENTRE_MV;

  elsif rising_edge(Clk) then
    case Step is
      ------------------------------------------------------------------
      -- Step 0: inhibit edge, one-shot, SLF
      ------------------------------------------------------------------
      when 0 =>
        -- Inhibit high-to-low: A/D capacitor restarts at 0, one-shot triggered
        if (InhibitOld=ACTIF and Inhibit=INACTIF) then
          AdReset <= ACTIF;
          if (OneShotEnd=INACTIF) then
            OneShotFF <= ACTIF;
          end if;
        --
        elsif (OneShotEnd=ACTIF) then
          -- No timing resistor on the Hector: the one-shot ends when pin 23 is high
          OneShotFF <= INACTIF;
        end if;
        InhibitOld <= Inhibit;

        -- SLF: relaxation oscillator with hysteresis
        if (SlfFF=INACTIF) then
          if (SlfCap + SlfChg >= SLF_MAX) then
            SlfCap <= SLF_MAX;
            SlfFF  <= ACTIF;
          --
          else
            SlfCap <= SlfCap + SlfChg;
          end if;
        --
        else
          if (SlfCap - SlfDis <= SLF_MIN) then
            SlfCap <= SLF_MIN;
            SlfFF  <= INACTIF;
          --
          else
            SlfCap <= SlfCap - SlfDis;
          end if;
        end if;
        Step <= 1;

      ------------------------------------------------------------------
      -- Step 1: VCO ceiling from the control voltage (pin 16 or SLF)
      ------------------------------------------------------------------
      when 1 =>
        if (VcoSel=ACTIF) then
          Ceil <= SlfCap + VCO_TO_SLF;
        --
        elsif (VcoCtrl + VCO_TO_SLF < VCO_CEIL_MIN) then
          Ceil <= VCO_CEIL_MIN;
        --
        else
          Ceil <= VcoCtrl + VCO_TO_SLF;
        end if;
        Step <= 2;

      ------------------------------------------------------------------
      -- Step 2: VCO capacitor
      ------------------------------------------------------------------
      when 2 =>
        if (VcoFF=INACTIF) then
          if (VcoCap + VcoChg >= Ceil) then
            VcoCap <= Ceil;
            VcoFF  <= ACTIF;
            AltFF  <= not AltFF;        -- rising edge of the VCO output
          --
          else
            VcoCap <= VcoCap + VcoChg;
          end if;
        --
        else
          if (VcoCap - VcoDis <= VCO_MIN) then
            VcoCap <= VCO_MIN;
            VcoFF  <= INACTIF;
          --
          else
            VcoCap <= VcoCap - VcoDis;
          end if;
        end if;
        Step <= 3;

      ------------------------------------------------------------------
      -- Step 3: noise clock and 31-bit LFSR (feedback bit 28 xor bit 0)
      ------------------------------------------------------------------
      when 3 =>
        if (NoiseAcc + NoiseInc >= SAMPLE_RATE) then
          NoiseAcc <= NoiseAcc + NoiseInc - SAMPLE_RATE;
          fb := Rng(28) xor Rng(0);
          if (Rng(28)='0' and Rng(4 downto 0)="00000") then
            fb := '1';
          end if;
          Rng      <= fb & Rng(30 downto 1);
          NoiseBit <= fb;
        --
        else
          NoiseAcc <= NoiseAcc + NoiseInc;
        end if;
        Step <= 4;

      ------------------------------------------------------------------
      -- Step 4: noise filter (RC low-pass with hysteresis)
      ------------------------------------------------------------------
      when 4 =>
        if (NoiseBit=ACTIF) then
          if (NfCap + NfChg >= NF_MAX) then 
            NfCap <= NF_MAX; 
          --
          else NfCap <= NfCap + NfChg; 
          end if;
          
          if (NfCap + NfChg >= NF_HIGH) then
            NoiseFilt <= INACTIF;
          --
          elsif (NfCap + NfChg <= NF_LOW) then
            NoiseFilt <= ACTIF;
          end if;
        --
        else
          if (NfCap - NfDis <= 0) then 
            NfCap <= 0; 
          --
          else NfCap <= NfCap - NfDis; 
          end if;
          
          if (NfCap - NfDis <= NF_LOW) then
            NoiseFilt <= ACTIF;
          --
          elsif (NfCap - NfDis >= NF_HIGH) then
            NoiseFilt <= INACTIF;
          end if;
        end if;
        -- Envelope select
        case EnvSel is
          when "00"   => Gate <= VcoFF;              -- VCO
          when "01"   => Gate <= OneShotFF;          -- one-shot
          when "10"   => Gate <= ACTIF;              -- mixer only
          when others => Gate <= VcoFF and AltFF;    -- VCO alternating cycles
        end case;
        Step <= 5;

      ------------------------------------------------------------------
      -- Step 5: attack / decay capacitor
      ------------------------------------------------------------------
      when 5 =>
        if (AdReset=ACTIF) then
          AdCap   <= 0;
          AdReset <= INACTIF;
        --
        elsif (Gate=ACTIF) then
          if (AdCap + AdChg >= AD_MAX) then 
            AdCap <= AD_MAX; 
          --
          else AdCap <= AdCap + AdChg; 
          end if;
        --
        else
          if (AdCap - AdDis <= 0) then 
            AdCap <= 0; 
          --
          else AdCap <= AdCap - AdDis; 
          end if;
        end if;
        -- Mixer (logical AND of the selected generators)
        case MixerSel is
          when "000"  => Mix <= VcoFF;
          when "001"  => Mix <= SlfFF;
          when "010"  => Mix <= NoiseFilt;
          when "011"  => Mix <= VcoFF and NoiseFilt;
          when "100"  => Mix <= SlfFF and NoiseFilt;
          when "101"  => Mix <= VcoFF and SlfFF and NoiseFilt;
          when "110"  => Mix <= VcoFF and SlfFF;
          when others => Mix <= INACTIF;
        end case;
        Step <= 6;

      ------------------------------------------------------------------
      -- Step 6: index of the gain tables = A/D voltage * 10
      -- (a / 25_000_000 computed as a * round(2^40 / 25e6) / 2^40)
      ------------------------------------------------------------------
      when 6 =>
        prod := to_unsigned(AdCap, 31) * to_unsigned(AD_RECIP, 16);
        if (to_integer(prod(46 downto 40)) > 44) then
          Idx <= 44;
        --
        else
          Idx <= to_integer(prod(46 downto 40));
        end if;
        Step <= 7;

      ------------------------------------------------------------------
      -- Step 7: output amplifier
      ------------------------------------------------------------------
      when 7 =>
        if (Inhibit=INACTIF and VcoCap <= VCO_GATE and MixerSel/="111") then
          if (Mix=ACTIF) then
            if (AmpSel=INACTIF) then 
              VoutMv <= LVL_POS_0(Idx); 
            --
            else VoutMv <= LVL_POS_1(Idx); 
            end if;
          --
          else
            if (AmpSel=INACTIF) then 
              VoutMv <= LVL_NEG_0(Idx); 
            --
            else VoutMv <= LVL_NEG_1(Idx); 
            end if;
          end if;
        else
          VoutMv <= CENTRE_MV;
        end if;
        Step <= 8;

      ------------------------------------------------------------------
      -- Idle: wait for the next sample
      ------------------------------------------------------------------
      when others =>
        if (Tick=ACTIF) then
          Step <= 0;
        end if;
    end case;
  end if;
end process;

end Behavioral;
