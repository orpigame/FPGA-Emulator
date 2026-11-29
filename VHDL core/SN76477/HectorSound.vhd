----------------------------------------------------------------------------------
-- Author: Denis Laurens
--
-- Create Date: 29.11.2026
-- Design Name:
-- Module Name: HectorSound - Behavioral
-- Project Name: MICRONIQUE Hector emulation
-- Target Devices: XC7A35T
-- Tool Versions: Vivado 2024.1
-- Description: Sound section of the Micronique Hector computers: SN76477
--              with its switched components, 1-bit sound, 1-bit output
--              for a passive buzzer.
--
-- Dependencies: SN76477.vhd
--
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments:
--
-- ********************************************************************************************************************
--               Reminder: sound section of the Hector (schematic "HECTOR HRX - AUDIO")
-- ********************************************************************************************************************
-- Two 74LS259 addressable latches hold 16 control bits Au0..Au15 (the "audio
-- bus"). They are enabled by a memory write at 0x2000 or 0x2800; A11 selects
-- the upper half (C input), A1..A0 the output, D7 is the data of the first
-- latch (Au0..Au7) and D6 the data of the second one (Au8..Au15):
--
--   write 0x2000+n : Au(n)   <= D7, Au(8+n)  <= D6      n = 0..3
--   write 0x2800+n : Au(4+n) <= D7, Au(12+n) <= D6
--
-- The control bits switch SN76477 components:
--
--   Au0  A/D capacitor      0.47 uF   (+1 uF when Au0=1, 7406)
--   Au1  SLF capacitor      0.1 uF    (+1 uF when Au1=1)
--   Au2  VCO capacitor      47 nF     (+0.47 uF when Au2=1)
--   Au3  noise filter cap.  390 pF    (+0.47 uF when Au3=1)
--   Au4  noise filter res.  330 k     (// 100 k when Au4=0, 1N4148)
--   Au5  amplitude          100 k to ground, 150 k + diode from Au5 (see below)
--   Au6  envelope select 1  (pin 1)
--   Au7  envelope select 2  (pin 28)
--   Au8  attack resistor    180 k     (// 39 k when Au8=0)
--   Au9  decay resistor     680 k     (// 180 k when Au9=0)
--   Au10 SLF resistor       180 k     (// 47 k when Au10=0)
--   Au11 VCO resistor       1 M       (// 240 k when Au11=0)
--   Au12 VCO select         (pin 22)
--   Au13 one-shot capacitor (pin 23, driven high: the one-shot ends)
--   Au14 system inhibit     (pin 9, '1' = no sound)
--   Au15 VCO control        15 k -> 10 k // 1 uF -> pin 16, and 10 k -> pitch (pin 19)
--
-- Noise clock resistor: 47 k (fixed). Feedback resistor: 100 k.
-- Mixer select A, B, C: bits 2, 0, 1 of the 0x3000 write (as measured on a
-- HRX by MAME).
--
-- Au15 drives the VCO control through an RC filter (15 k // 10 k, 1 uF:
-- 6 ms): the high level of the latch gives about 1.41 V at pin 16 (MAME), and
-- the pitch input receives the same voltage, so the VCO duty cycle is 50 %.
--
-- Au5 (hypothesis, the scan is hard to read): Au5=1 feeds current into the
-- amplitude pin and lowers the volume; it is modelled as an amplitude
-- resistor of 250 k instead of 100 k.
--
-- 1-bit sound: bit 7 of the colour register B (0x1800) drives a 7406 that
-- pulls the 10 k / 10 k divider feeding the loudspeaker: level 2.5 V when the
-- bit is 0, 0 V when it is 1.
--
-- Output: the SN76477 output and the 1-bit sound are summed, high-pass
-- filtered at 19 Hz (the coupling capacitors of the loudspeaker), then turned
-- into a 1-bit density-modulated signal (first-order sigma-delta) at 50 MHz
-- for the passive buzzer on Tone.
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity HectorSound is
   port ( Rst     : in  std_logic;
          Clk     : in  std_logic;                       -- 50 MHz
          A       : in  std_logic_vector(15 downto 0);   -- Z80 address bus
          DO      : in  std_logic_vector(7 downto 0);    -- Z80 data out
          MREQ_n  : in  std_logic;
          WR_n    : in  std_logic;
          Wr_IO   : in  std_logic;                       -- write at 0x3000
          WrColB  : in  std_logic;                       -- write at 0x1800
          Tone    : out std_logic;                       -- buzzer output
          Sample  : out signed(15 downto 0)              -- audio sample (simulation)
        );
end HectorSound;

architecture Behavioral of HectorSound is

constant ACTIF   : std_logic := '1';
constant INACTIF : std_logic := '0';

constant CLK_PER_TICK : integer := 50;      -- 50 MHz / 50 = 1 MHz sample rate
constant SAMPLE_RATE  : real    := 1.0E6;
constant VOLT         : real    := 250.0E6; -- 1 LSB = 4 nV (as SN76477)

-- Step per sample (4 nV units) for a rate in V/s
function step(rate : real) return integer is
begin
  return integer(rate / SAMPLE_RATE * VOLT);
end function;

function par(r1, r2 : real) return real is
begin
  return r1 * r2 / (r1 + r2);
end function;

-- Switched components (schematic "HECTOR HRX - AUDIO")
constant C_AD_0  : real := 0.47E-6;                constant C_AD_1  : real := 1.47E-6;
constant C_SLF_0 : real := 0.1E-6;                 constant C_SLF_1 : real := 1.1E-6;
constant C_VCO_0 : real := 47.0E-9;                constant C_VCO_1 : real := 517.0E-9;
constant C_NF_0  : real := 390.0E-12;              constant C_NF_1  : real := 470.39E-9;
constant R_NF_0  : real := par(330.0E3, 100.0E3);  constant R_NF_1  : real := 330.0E3;
constant R_A_0   : real := par(180.0E3, 39.0E3);   constant R_A_1   : real := 180.0E3;
constant R_D_0   : real := par(680.0E3, 180.0E3);  constant R_D_1   : real := 680.0E3;
constant R_SLF_0 : real := par(180.0E3, 47.0E3);   constant R_SLF_1 : real := 180.0E3;
constant R_VCO_0 : real := par(1.0E6, 240.0E3);    constant R_VCO_1 : real := 1.0E6;

-- Noise clock, 47 k: f = 339.1E6 * R^-0.8849 (MAME fit) = 24 888 Hz
constant NOISE_FREQ : integer := 24888;

-- Step tables, index = control bits (resistor bit & capacitor bit)
type steps_t is array (0 to 3) of integer;

function slf_steps(chg : boolean) return steps_t is
  variable t : steps_t;
  variable r, c : real;
begin
  for i in 0 to 3 loop
    if (i / 2) = 0 then 
      r := R_SLF_0; 
    --
    else 
      r := R_SLF_1; 
    end if;
    
    if (i mod 2) = 0 then 
      c := C_SLF_0; 
    --
    else 
      c := C_SLF_1; 
    end if;
    
    if chg then 
      t(i) := step(2.04 / (0.5885 * r * c + 0.001300));
    --
    else       
      t(i) := step(2.04 / (0.5413 * r * c + 0.001343)); 
    end if;
  end loop;
  return t;
end function;

function vco_steps return steps_t is
  variable t : steps_t;
  variable r, c : real;
begin
  for i in 0 to 3 loop
    if (i / 2) = 0 then 
      r := R_VCO_0; 
    --
    else 
      r := R_VCO_1; 
    end if;
   
    if (i mod 2) = 0 then
      c := C_VCO_0; 
    --
    else 
      c := C_VCO_1; 
    end if;
    t(i) := step(0.64 * 2.0 * 2.39 / (r * c));      -- duty cycle 50 %
  end loop;
  return t;
end function;

function nf_steps(chg : boolean) return steps_t is
  variable t : steps_t;
  variable r, c : real;
begin
  for i in 0 to 3 loop
    if (i / 2) = 0 then 
      r := R_NF_0; 
    --
    else 
      r := R_NF_1; 
    end if;
    
    if (i mod 2) = 0 then 
      c := C_NF_0; 
    --
    else 
      c := C_NF_1; 
    end if;
    if chg then 
      t(i) := step(5.0 / (0.1571 * r * c + 0.00001430));
    --
    else        
      t(i) := step(5.0 / (0.1331 * r * c + 0.00001734)); 
    end if;
  end loop;
  return t;
end function;

function ad_steps(chg : boolean) return steps_t is
  variable t : steps_t;
  variable r, c : real;
begin
  for i in 0 to 3 loop
    if chg then
      if (i / 2) = 0 then 
        r := R_A_0; 
      --
      else 
        r := R_A_1; 
      end if;
    --
    else
      if (i / 2) = 0 then 
        r := R_D_0; 
      --
      else 
        r := R_D_1; 
      end if;
    end if;
    
    if (i mod 2) = 0 then 
      c := C_AD_0; 
    --
    else 
      c := C_AD_1; 
    end if;
    t(i) := step(4.44 / (r * c));
  end loop;
  return t;
end function;

constant SLF_CHG : steps_t := slf_steps(true);
constant SLF_DIS : steps_t := slf_steps(false);
constant VCO_STP : steps_t := vco_steps;
constant NF_CHG  : steps_t := nf_steps(true);
constant NF_DIS  : steps_t := nf_steps(false);
constant AD_CHG  : steps_t := ad_steps(true);
constant AD_DIS  : steps_t := ad_steps(false);

-- VCO control voltage: Au15 high gives 1.41 V, RC filter of 6 ms
constant VCTRL_HIGH : integer := integer(1.41 * VOLT);
constant VCTRL_K    : integer := integer(2.0**24 / (6.0E-3 * SAMPLE_RATE)); -- 2^24 / (tau*fs)

-- Audio bus and registers
signal Au       : std_logic_vector(15 downto 0) := x"4000"; -- Au14=1: inhibited
signal Mixer    : std_logic_vector(2 downto 0)  := "000";   -- bits 2..0 of 0x3000
signal Bit1     : std_logic := '1';                         -- bit 7 of 0x1800
signal SndWr    : std_logic;

signal TickCnt  : integer range 0 to CLK_PER_TICK-1;
signal Tick     : std_logic;
signal VcoCtrl  : integer range 0 to 1250000000;
signal VoutMv   : integer range 0 to 4095;

-- Output chain
signal Xprev    : integer;
signal Hpf      : integer;
signal Smp      : unsigned(15 downto 0) := x"8000";
signal Acc      : unsigned(16 downto 0) := (others=>'0');

-- Component selection
signal SelSlf, SelVco, SelNf, SelA, SelD : integer range 0 to 3;
signal SlfChg, SlfDis, VcoStp, NfChg, NfDis, AdChg, AdDis : integer;
signal MixerSel : std_logic_vector(2 downto 0);
signal EnvSel   : std_logic_vector(1 downto 0);

begin

------------------------------------------------------------------
-- Write decoding: memory write in 0x2000..0x2FFF (74LS259 enable)
------------------------------------------------------------------
SndWr <= ACTIF when (MREQ_n=INACTIF and WR_n=INACTIF and A(15 downto 12)="0010") else
         INACTIF;

process(Clk, Rst)
  variable n : integer range 0 to 7;
begin
  if (Rst=ACTIF) then
    Au    <= x"4000";
    Mixer <= "000";
    Bit1  <= ACTIF;
  --
  elsif rising_edge(Clk) then
    -- 74LS259: A11 = C, A1..A0 = B..A, D7 first latch, D6 second latch
    if (SndWr=ACTIF) then
      n := to_integer(unsigned(A(11) & A(1 downto 0)));
      Au(n)     <= DO(7);
      Au(8 + n) <= DO(6);
    end if;
    -- Mixer select, bits 2..0 of the 0x3000 write
    if (Wr_IO=ACTIF) then
      Mixer <= DO(2 downto 0);
    end if;
    -- 1-bit sound, bit 7 of the colour register B
    if (WrColB=ACTIF) then
      Bit1 <= DO(7);
    end if;
  end if;
end process;

------------------------------------------------------------------
-- Sample tick (1 MHz) and VCO control voltage (RC filter of Au15)
------------------------------------------------------------------
process(Clk, Rst)
  variable target : integer;
  variable diff   : signed(31 downto 0);
  variable prod   : signed(47 downto 0);
begin
  if (Rst=ACTIF) then
    TickCnt <= 0;
    Tick    <= INACTIF;
    VcoCtrl <= 0;
  --
  elsif rising_edge(Clk) then
    if (TickCnt=CLK_PER_TICK-1) then
      TickCnt <= 0;
      Tick    <= ACTIF;
    --
    else
      TickCnt <= TickCnt + 1;
      Tick    <= INACTIF;
    end if;

    if (Tick=ACTIF) then
      if (Au(15)=ACTIF) then 
        target := VCTRL_HIGH; 
      --
      else 
        target := 0; 
      end if;
      diff := to_signed(target - VcoCtrl, 32);
      prod := diff * to_signed(VCTRL_K, 16);
      VcoCtrl <= VcoCtrl + to_integer(prod(47 downto 24));
    end if;
  end if;
end process;

-- Component selection: index = resistor bit * 2 + capacitor bit
SelSlf <= to_integer(unsigned'(Au(10) & Au(1)));
SelVco <= to_integer(unsigned'(Au(11) & Au(2)));
SelNf  <= to_integer(unsigned'(Au(4)  & Au(3)));
SelA   <= to_integer(unsigned'(Au(8)  & Au(0)));
SelD   <= to_integer(unsigned'(Au(9)  & Au(0)));

-- Mixer select of the chip: C, B, A = bits 1, 0, 2 of the 0x3000 write
MixerSel <= Mixer(1) & Mixer(0) & Mixer(2);
-- Envelope select: E2 = Au7, E1 = Au6
EnvSel   <= Au(7) & Au(6);

SlfChg <= SLF_CHG(SelSlf);
SlfDis <= SLF_DIS(SelSlf);
VcoStp <= VCO_STP(SelVco);
NfChg  <= NF_CHG(SelNf);
NfDis  <= NF_DIS(SelNf);
AdChg  <= AD_CHG(SelA);
AdDis  <= AD_DIS(SelD);

Chip : entity work.SN76477
  port map ( Rst        => Rst,
             Clk        => Clk,
             Tick       => Tick,
             Inhibit    => Au(14),
             MixerSel   => MixerSel,
             EnvSel     => EnvSel,
             VcoSel     => Au(12),
             OneShotEnd => Au(13),
             VcoCtrl    => VcoCtrl,
             SlfChg     => SlfChg,
             SlfDis     => SlfDis,
             VcoChg     => VcoStp,
             VcoDis     => VcoStp,
             NfChg      => NfChg,
             NfDis      => NfDis,
             AdChg      => AdChg,
             AdDis      => AdDis,
             NoiseInc   => NOISE_FREQ,
             AmpSel     => Au(5),
             VoutMv     => VoutMv
           );

------------------------------------------------------------------
-- Output: sum, 19 Hz high-pass, sigma-delta for the buzzer
------------------------------------------------------------------
process(Clk, Rst)
  variable x, d, s : integer;
begin
  if (Rst=ACTIF) then
    Xprev <= 0;
    Hpf   <= 0;
    Smp   <= x"8000";
    Acc   <= (others=>'0');
  --
  elsif rising_edge(Clk) then
    if (Tick=ACTIF) then
      -- Sum in microvolts: SN76477 output + 1-bit sound (2.5 V when bit 7 = 0)
      x := VoutMv * 1000;
      if (Bit1=INACTIF) then
        x := x + 2500000;
      end if;
      -- First-order high-pass: y = (y + x - x_prev) * (1 - 2^-13), fc = 19 Hz
      d := Hpf + x - Xprev;
      Hpf   <= d - to_integer(shift_right(to_signed(d, 32), 13));
      Xprev <= x;
      -- 16-bit unsigned sample, 1 LSB = 128 uV, centre 0x8000
      s := 32768 + to_integer(shift_right(to_signed(d, 32), 7));
      if (s > 65535) then 
        s := 65535; 
      --
      elsif (s < 0) then 
        s := 0; 
      end if;
      Smp <= to_unsigned(s, 16);
    end if;
    -- First-order sigma-delta at 50 MHz
    Acc <= ('0' & Acc(15 downto 0)) + ('0' & Smp);
  end if;
end process;

Tone   <= Acc(16);
Sample <= signed(Smp xor x"8000");

end Behavioral;
