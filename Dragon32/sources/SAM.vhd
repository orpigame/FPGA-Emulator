----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date:    14:20:42 04/25/2025 
-- Design Name: 
-- Module Name:    SAM - Behavioral 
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
-- Video management
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all; 

Library UNISIM;
use UNISIM.vcomponents.all;

entity SAM is
    Port ( Clk       : in  STD_LOGIC;
           RW        : in  STD_LOGIC;
           VMA       : in  STD_LOGIC;
           HS_n      : in  STD_LOGIC;
           DA0       : in  STD_LOGIC;
           Address   : in  STD_LOGIC_VECTOR(15 downto 0); 
           E         : out STD_LOGIC;
           Vclk      : out STD_LOGIC;
           s0        : out STD_LOGIC;
           s1        : out STD_LOGIC;
           s2        : out STD_LOGIC;
           Addr_Out  : out STD_LOGIC_VECTOR(15 downto 0)
         );
end SAM;

architecture Behavioral of SAM is

signal Offset_Update    : std_logic;
signal Speed_Update     : std_logic;
signal VDG_Update       : std_logic;
signal F0               : std_logic :='0';
signal F1               : std_logic :='0';
signal F2               : std_logic :='0';
signal F3               : std_logic :='0';
signal F4               : std_logic :='0';
signal F5               : std_logic :='0';
signal F6               : std_logic :='0';
signal R0               : std_logic :='0';
signal R1               : std_logic :='0';
signal VDG0             : std_logic :='0';
signal VDG1             : std_logic :='0';
signal VDG2             : std_logic :='0';
signal State            : std_logic :='0';
signal Go               : std_logic :='0';
signal Fm               : std_logic;
signal Fd               : std_logic;
signal launchtimer      : std_logic;
signal TopSync          : std_logic:='0';
signal TypeSync         : std_logic:='0';
signal sr_Fm            : std_logic_vector(1 downto 0);
signal sr_Fd            : std_logic_vector(1 downto 0);
signal SAM_Mode         : std_logic_vector(2 downto 0);
signal SubOffset        : std_logic_vector(3 downto 0);
signal VDU_Address      : std_logic_vector(12 downto 0):="0000000000000";
signal Pending          : std_logic_vector(12 downto 0);
signal LineOffset       : std_logic_vector(12 downto 0);
signal Offset           : std_logic_vector(15 downto 0);
signal horizontalCnt    : integer range 0 to 383:=0;  
signal SyncTimer        : integer range 0 to 499:=0; -- Counter timer of 10µs
signal LineCounter      : integer range 0 to 23:=0;  
signal C_LineCounter    : integer range 0 to 23:=0;  

-- Cnt CPU Clock
signal ClkCpu           : std_logic :='0';
signal FastAccess       : std_logic;
signal SpeedCmp         : integer range 0 to 27:=0;
signal CntCpuClk        : integer range 0 to 27:=0;

signal S_Value          : std_logic_vector(2 downto 0);

-- alias
alias QuartetAddress    : std_logic_vector(3 downto 0) is Address(3 downto 0);
alias UpperAddress      : std_logic_vector(7 downto 0) is Address(15 downto 8);
alias Loweraddress      : std_logic_vector(7 downto 0) is Address(7 downto 0);

-- Constant
constant VDG0_Border    : std_logic_vector(15 downto 0) := x"FFC0";
constant VDG2_Border    : std_logic_vector(15 downto 0) := x"FFC5";

constant F6_Border      : std_logic_vector(15 downto 0) := x"FFD3";
constant F0_Border      : std_logic_vector(15 downto 0) := x"FFC6";

constant R1_Border      : std_logic_vector(15 downto 0) := x"FFD9";
constant R0_Border      : std_logic_vector(15 downto 0) := x"FFD6";

-- VDG MODE
constant VDG0_CLEAR_BIT : std_logic_vector(3 downto 0) := "0000";
constant VDG0_SET_BIT   : std_logic_vector(3 downto 0) := "0001";
constant VDG1_CLEAR_BIT : std_logic_vector(3 downto 0) := "0010";
constant VDG1_SET_BIT   : std_logic_vector(3 downto 0) := "0011";
constant VDG2_CLEAR_BIT : std_logic_vector(3 downto 0) := "0100";
constant VDG2_SET_BIT   : std_logic_vector(3 downto 0) := "0101";

-- PAGE OFFSET
constant F0_CLEAR_BIT   : std_logic_vector(3 downto 0) := x"0";
constant F0_SET_BIT     : std_logic_vector(3 downto 0) := x"1";
constant F1_CLEAR_BIT   : std_logic_vector(3 downto 0) := x"2";
constant F1_SET_BIT     : std_logic_vector(3 downto 0) := x"3";
constant F2_CLEAR_BIT   : std_logic_vector(3 downto 0) := x"4";
constant F2_SET_BIT     : std_logic_vector(3 downto 0) := x"5";
constant F3_CLEAR_BIT   : std_logic_vector(3 downto 0) := x"6";
constant F3_SET_BIT     : std_logic_vector(3 downto 0) := x"7";
constant F4_CLEAR_BIT   : std_logic_vector(3 downto 0) := x"8";
constant F4_SET_BIT     : std_logic_vector(3 downto 0) := x"9";
constant F5_CLEAR_BIT   : std_logic_vector(3 downto 0) := x"A";
constant F5_SET_BIT     : std_logic_vector(3 downto 0) := x"B";
constant F6_CLEAR_BIT   : std_logic_vector(3 downto 0) := x"C";
constant F6_SET_BIT     : std_logic_vector(3 downto 0) := x"D";

-- MPU RATE
constant R1_SET_BIT     : std_logic_vector(3 downto 0) := x"9";
constant R1_CLEAR_BIT   : std_logic_vector(3 downto 0) := x"8";
constant R0_SET_BIT     : std_logic_vector(3 downto 0) := x"7";
constant R0_CLEAR_BIT   : std_logic_vector(3 downto 0) := x"6";
constant LowSpeed       : integer range 0 to 27 :=27;
constant HighSpeed      : integer range 0 to 13 :=13;

-- MAPPING 
constant Ad_FF          : std_logic_vector(7 downto 0) := x"FF";
constant Ad_E0          : std_logic_vector(7 downto 0) := x"E0";
constant Ad_DF          : std_logic_vector(7 downto 0) := x"DF";
constant Ad_60          : std_logic_vector(7 downto 0) := x"60";

-- I/O 2
constant Ad_5F          : std_logic_vector(7 downto 0) := x"5F";
constant Ad_40          : std_logic_vector(7 downto 0) := x"40";

-- I/O 1
constant Ad_3F          : std_logic_vector(7 downto 0) := x"3F";
constant Ad_20          : std_logic_vector(7 downto 0) := x"20";

-- I/O 0 SLOW
constant Ad_1F          : std_logic_vector(7 downto 0) := x"1F";
constant Ad_00          : std_logic_vector(7 downto 0) := x"00";

-- 0xC000h..0xFE00h
constant Ad_FE          : std_logic_vector(7 downto 0) := x"FE";
constant Ad_C0          : std_logic_vector(7 downto 0) := x"C0";

-- 0xA000h..0xBFFFh
constant Ad_BF          : std_logic_vector(7 downto 0) := x"BF";
constant Ad_A0          : std_logic_vector(7 downto 0) := x"A0";

-- 0x8000h..0x9FFFh
constant Ad_9F          : std_logic_vector(7 downto 0) := x"9F";
constant Ad_80          : std_logic_vector(7 downto 0) := x"80";

-- 0x0000h..0x7FFFh
constant Ad_7F          : std_logic_vector(7 downto 0) := x"7F";

-- VDU
constant Semigraphics    : std_logic_vector(2 downto 0):="000";
constant Fullgraphics_1C : std_logic_vector(2 downto 0):="001";
constant Fullgraphics_1R : std_logic_vector(2 downto 0):="001";
constant Fullgraphics_2C : std_logic_vector(2 downto 0):="010";
constant Fullgraphics_2R : std_logic_vector(2 downto 0):="011";
constant Fullgraphics_3C : std_logic_vector(2 downto 0):="100";
constant Fullgraphics_3R : std_logic_vector(2 downto 0):="101";
constant Fullgraphics_6C : std_logic_vector(2 downto 0):="110";
constant Fullgraphics_6R : std_logic_vector(2 downto 0):="110";

constant Minus_32        : std_logic_vector(12 downto 0) := "0000000100000";
constant Minus_16        : std_logic_vector(12 downto 0) := "0000000010000";

-- Number of lines according to the mode
constant Line_24        : integer := 23; 
constant Line_6         : integer := 5;
constant Line_4         : integer := 3;
constant Line_2         : integer := 1; 
constant Line_0         : integer := 0; 

begin

-- VDG clock: on the real Dragon, the SAM feeds the VDG with a 3.58 MHz clock
-- that never stops, whatever the R1/R0 mode. The VDG therefore keeps
-- generating its syncs, and the field IRQ (FS on CB1 of PIA0) keeps coming
-- even in fast mode. Vclk is thus no longer gated (the former BUFGCE froze
-- the picture and the field IRQ as soon as R0 or R1 was set).
Vclk <= Clk;

---------------------------------------------------------------------
--                                                                 --
--                          MPU RATE                               --
--                                                                 --
-- Selection MPU clock 0.9Mhz/1.8Mhz                               --
--                                                                 --
--  | R1 | R0 |                                                    --
--  | 0  | 0  | : 0.9Mhz only refresh                              --
--  | 0  | 1  | : 0.9Mhz*1.8Mhz transparent                        --
--  | 1  | 0  | : 1.8Mhz only                                      --
--  | 1  | 1  | : 1.8Mhz only                                      --
---------------------------------------------------------------------
process(Clk, rw, Speed_Update, QuartetAddress)
begin
  if Rising_Edge(Clk) then
    -- Wait low RW state
    if(Speed_Update=ACTIF) and (rw=INACTIF) then
      -- R1_SET_BIT
      if(QuartetAddress=R1_SET_BIT) then
        R1 <= ACTIF;
     
      -- R1_CLEAR_BIT
      elsif(QuartetAddress=R1_CLEAR_BIT) then
        R1 <= INACTIF;  
        
      -- R0_SET_BIT
      elsif(QuartetAddress=R0_SET_BIT) then
        R0 <= ACTIF;
     
      -- R0_CLEAR_BIT
      else
        R0 <= INACTIF; 
      end if;     
    end if;
  end if;  
end process;

-- SPEED RATE
-- R1R0=01 "address-dependent" mode (POKE 65495,0): as on the real SAM, only
-- the accesses that do not touch the dynamic RAM run at 1.8 MHz:
--   * slow : RAM $0000-$7FFF and I/O 0 $FF00-$FF1F (PIA0);
--   * fast : ROM $8000-$FEFF, $FF20-$FFFF (PIA1, I/O 2, SAM registers,
--     vectors) and the 6809 dead cycles (VMA=0, address $FFFF).
-- The length of each E cycle thus follows the address it carries. The cpu09
-- only changes its address on the rising edge of E; the address is stable
-- long before the counter reaches HighSpeed (13 cycles at 50 MHz), so both
-- half-periods of a given cycle have the same length and a glitch on Address
-- at the start of the cycle has no effect.
FastAccess <= ACTIF   when(VMA=INACTIF) else
              INACTIF when(Address(15)='0') else          -- RAM
              INACTIF when(UpperAddress=Ad_FF and LowerAddress<=Ad_1F) else -- I/O 0
              ACTIF;

SpeedCmp <= HighSpeed when(R1=ACTIF) else
            HighSpeed when(R0=ACTIF and FastAccess=ACTIF) else
            LowSpeed;


---------------------------------
--     Clock 0.89Mhz/1.8Mhz    --
---------------------------------
process(Clk)
begin
  if Rising_Edge(Clk) then
    -- ">=" rather than "=": if SpeedCmp drops from 27 to 13 while the counter
    -- is already above 13, the equality would never be met and the counter
    -- would leave its range (error in simulation, 5-bit wrap-around in hardware).
    if(CntCpuClk>=SpeedCmp) then
      CntCpuClk <= 0;
      -- Toggle Cpu clock
      ClkCpu    <= not ClkCpu;
    --  
    else
      -- Increase counter
      CntCpuClk <= CntCpuClk + 1;
    end if;
  end if;
end process;

E <= ClkCpu;

---------------------------------------------------------------------
--                                                                 --
--                          VDG MODE                               --
--                                                                 --
-- Mode VDG :                                                      --
-- $ffc0/ffc1 VFG mode VDG0                                        --
-- $ffc2/ffc3 VFG mode VDG1                                        --
-- $ffc4/ffc5 VFG mode VDG2                                        --
--                                                                 --
-- VDG MEM MODE.....BIT PATTERN.... BYTES                          --
-- 0                   0 0 0         512                           --
-- 1                   0 0 1        1024                           --
-- 2                   0 1 0        2048                           --
-- 3                   0 1 1        1536                           --
-- 4                   1 0 0        3072                           --
-- 5                   1 0 1        3072                           --
-- 6                   1 1 0        6144                           --
---------------------------------------------------------------------
process(Clk, rw, VDG_Update)
begin   
  if Rising_Edge(Clk) then
    -- Wait low RW state
    if(VDG_Update=ACTIF) and (rw=INACTIF) then
      case QuartetAddress is
        -- VDG0_CLEAR_BIT
        when VDG0_CLEAR_BIT => VDG0 <= INACTIF;
        -- VDG0_SET_BIT
        when VDG0_SET_BIT   => VDG0 <= ACTIF;
        -- VDG1_CLEAR_BIT
        when VDG1_CLEAR_BIT => VDG1 <= INACTIF;
        -- VDG1_SET_BIT
        when VDG1_SET_BIT   => VDG1 <= ACTIF;
        -- VDG2_CLEAR_BIT
        when VDG2_CLEAR_BIT => VDG2 <= INACTIF;
        -- VDG2_SET_BIT
        when others         => VDG2 <= ACTIF;
      end case;
    end if;
  end if;
end process;

---------------------------------------------------------------------
--                                                                 --
--                          OFFSET VDU                             --
--                                                                 --
-- Computation of the VDU offset according to the memory range:    --
-- $ffc6/ffc7 SAM Display Offset bit F0                            --
-- $ffc8/ffc9 SAM Display Offset bit F1                            --
-- $ffca/ffcb SAM Display Offset bit F2                            --
-- $ffcc/ffcd SAM Display Offset bit F3                            --                          
-- $ffce/ffcf SAM Display Offset bit F4                            -- 
-- $ffd0/ffd1 SAM Display Offset bit F5                            -- 
-- $ffd2/ffd3 SAM Display Offset bit F6                            --
--                                                                 --
-- An odd address clears the bit, an even address sets it to 1     --
-- When a bit is 1, the offset is multiplied by 512                --
---------------------------------------------------------------------
process(Clk, rw, Offset_Update)
begin   
  if Rising_Edge(Clk) then
    -- Wait low RW state
    if(Offset_Update=ACTIF) and (rw=INACTIF) then
      -- F0_CLEAR_BIT
      if(SubOffset=F0_CLEAR_BIT) then
        F0 <= INACTIF;
     
      -- F0_SET_BIT
      elsif(SubOffset=F0_SET_BIT) then
        F0 <= ACTIF;  
        
      -- F1_CLEAR_BIT
      elsif(SubOffset=F1_CLEAR_BIT) then
        F1 <= INACTIF;
     
      -- F1_SET_BIT
      elsif(SubOffset=F1_SET_BIT) then
        F1 <= ACTIF;     
        
      -- F2_CLEAR_BIT
      elsif(SubOffset=F2_CLEAR_BIT) then
        F2 <= INACTIF;
     
      -- F2_SET_BIT
      elsif(SubOffset=F2_SET_BIT) then
        F2 <= ACTIF;  
        
      -- F3_CLEAR_BIT
      elsif(SubOffset=F3_CLEAR_BIT) then
        F3 <= INACTIF;
     
      -- F3_SET_BIT
      elsif(SubOffset=F3_SET_BIT) then
        F3 <= ACTIF;   
        
      -- F4_CLEAR_BIT
      elsif(SubOffset=F4_CLEAR_BIT) then
        F4 <= INACTIF;
     
      -- F4_SET_BIT
      elsif(SubOffset=F4_SET_BIT) then
        F4 <= ACTIF;  
        
      -- F5_CLEAR_BIT
      elsif(SubOffset=F5_CLEAR_BIT) then
        F5 <= INACTIF;
     
      -- F5_SET_BIT
      elsif(SubOffset=F5_SET_BIT) then
        F5 <= ACTIF;  
        
      -- F6_CLEAR_BIT
      elsif(SubOffset=F6_CLEAR_BIT) then
        F6 <= INACTIF;
     
      -- F6_SET_BIT
      else
        F6 <= ACTIF;  
      end if;
    end if;
  end if;
end process;

------------------------------
-- HS_n edge syncronization --
------------------------------
-- HS_n is HSYNC_n and VSYNC_n from the VDU, registered on the 50 MHz clock in
-- Top_Level: a single input carries both syncs, as the HS pin of the real SAM.
-- This process tells them apart by measuring the length of the low pulse:
--
--   * falling edge of HS_n (Fd): SyncTimer is cleared and started, TypeSync
--     is set to INACTIF (horizontal sync assumed);
--   * the timer counts up to 499, i.e. 500 cycles = 10 us at 50 MHz. If HS_n
--     is still low by then, the pulse is a vertical sync and TypeSync goes
--     ACTIF. A VGA horizontal sync lasts 96 pixels x 40 ns = 3.84 us and never
--     reaches the limit; the vertical sync (2 lines = 63.6 us, the horizontal
--     pulses being masked by the AND) always does;
--   * rising edge of HS_n (Fm): end of the pulse. TopSync is set for one clock
--     cycle and the timer is stopped. TypeSync keeps its value, so the video
--     address process (next one) knows on TopSync which sync has just ended.
--
-- The end of the pulse is used rather than its start: at that point the type
-- of sync is known, and on the VGA timing the rising edge of HSYNC falls in
-- the back porch, well after the last byte of the line has been fetched.
-- sr_Fm and sr_Fd are two identical 2-bit shift registers sampling HS_n;
-- Fm / Fd decode their "01" / "10" patterns.
process(Clk, LaunchTimer, Fd, Fm)
begin   
  if Rising_Edge(Clk) then
    sr_Fm <= sr_Fm(0)&HS_n;
    sr_Fd <= sr_Fd(0)&HS_n;
    
    -- Timer on
    if(LaunchTimer=ACTIF) then
      if(SyncTimer=499) then
        TypeSync <= ACTIF; -- Vertical sync
      --
      else
        SyncTimer <= SyncTimer + 1;
      end if;
    end if;
    
    -- Start timer
    if(Fd=ACTIF) then
      LaunchTimer <= ACTIF;
      TypeSync    <= INACTIF; -- Horizontal sync
      SyncTimer   <= 0;
    end if;
    
    -- Stop timer
    if(Fm=ACTIF) then
      TopSync     <= ACTIF;
      LaunchTimer <= INACTIF;
    --
    else
      TopSync <= INACTIF;
    end if;
  end if;
end process;

-- Rising edge
Fm <= ACTIF when(sr_Fm="01") else
      INACTIF;
      
-- Falling edge
Fd <= ACTIF when(sr_Fd="10") else
      INACTIF;
      
      
---------------------------
-- Video address counter --
---------------------------
-- Video address counter. VDU_Address is the SAM copy of the address the VDG
-- is reading; it only advances when the VDG asks for a byte (DA0) and is
-- rewound or cleared on the syncs (TopSync / TypeSync, previous process).
--
-- Between syncs (TopSync INACTIF), DA0 follower:
--   DA0 is bit 0 of the VDG own address counter, so it changes level once per
--   byte fetched. State holds the last level seen on DA0; every change
--   (0->1 or 1->0) increments VDU_Address by one byte. Go is set on the first
--   rising edge of DA0 after a vertical sync, i.e. at the first byte of the
--   first displayed line: the horizontal syncs of the top border are ignored
--   until then. The increment is also anticipated by Pending (see Addr_Out),
--   which removes the one-cycle delay of this register.
--
-- On the end of a vertical sync (TopSync and TypeSync ACTIF):
--   VDU_Address, horizontalCnt and LineCounter are cleared and Go is reset:
--   the next frame starts at the beginning of the video page (Offset is added
--   on Addr_Out).
--
-- On the end of a horizontal sync (TopSync ACTIF, TypeSync INACTIF, Go ACTIF):
--   during the line, DA0 has advanced VDU_Address by one full data row
--   (LineOffset bytes: 32, or 16 in the 16-byte modes). The same data row is
--   displayed on C_LineCounter+1 VGA lines (24 in text mode, 6, 4 or 2 in the
--   graphic modes, the VDU doubling every VDG line):
--     * LineCounter < C_LineCounter: the row is not finished, VDU_Address is
--       rewound by LineOffset to read the same bytes again on the next line;
--     * LineCounter = C_LineCounter: last line of the row, VDU_Address is left
--       as is and already points to the next row; LineCounter restarts at 0.
--   horizontalCnt counts the displayed VGA lines; once it reaches 383
--   (192 VDG lines x 2 = 384 lines), the horizontal syncs of the bottom border
--   no longer rewind the address.
--   State is cleared on every TopSync: each data row holds an even number of
--   bytes, so DA0 is low again at the end of the line.
process(Clk, TopSync, DA0)
begin   
  if Rising_Edge(Clk) then
    if(TopSync=ACTIF) then
      State <= INACTIF;
      -- Vertical synch, reset VDU_Address
      if(TypeSync=ACTIF) then
        Go            <= INACTIF;
        VDU_Address   <= (others=>'0');
        horizontalCnt <= 0;
        LineCounter   <= 0;
      -- Horizontal synch
      elsif(Go=ACTIF) then
        if(horizontalCnt=383) then
          LineCounter <= 0;
        --
        else
          if(LineCounter=C_LineCounter) then
            LineCounter <= 0;
          --
          else
            VDU_Address <= VDU_Address - LineOffset;
            LineCounter <= LineCounter + 1;
          end if;
          horizontalCnt <= horizontalCnt + 1;
        end if;
      end if;
    -- DA0 pin managing
    else
      if(State=INACTIF) then
        if(DA0=ACTIF) then
          Go          <= ACTIF;
          VDU_Address <= VDU_Address + 1;
          State       <= ACTIF;
        end if;
       -- Low level
       else
         if(DA0=INACTIF) then
           VDU_Address <= VDU_Address + 1;
           State       <= INACTIF;
        end if;      
       end if;  
    end if;
  end if;
end process;

---------------------------
-- Offset line selection --
---------------------------
process(SAM_Mode)
begin
  case SAM_Mode is
    when Semigraphics    => LineOffset <= Minus_32;
    when Fullgraphics_1C => LineOffset <= Minus_16;    
    when Fullgraphics_2C => LineOffset <= Minus_32; 
    when Fullgraphics_2R => LineOffset <= Minus_16;    
    when Fullgraphics_3C => LineOffset <= Minus_32; 
    when Fullgraphics_3R => LineOffset <= Minus_16; 
    when Fullgraphics_6C => LineOffset <= Minus_32;
    when others =>          LineOffset <= Minus_16; 
  end case;
end process;

---------------------------
-- LineCounter selection --             
---------------------------
process(SAM_Mode)
begin
  case SAM_Mode is
    when Semigraphics    => C_LineCounter <= Line_24;
    when Fullgraphics_1C => C_LineCounter <= Line_6;    
    when Fullgraphics_2C => C_LineCounter <= Line_6; 
    -- Number of VGA lines per data line: the VDU doubles every VDG line,
    -- so 2 x (VDG repeat count) VGA lines are needed.
    --   2R, 3C     : each VDG line repeated twice -> 4 VGA lines
    --   3R, 6C, 6R : no repeat                    -> 2 VGA lines
    when Fullgraphics_2R => C_LineCounter <= Line_4;
    when Fullgraphics_3C => C_LineCounter <= Line_4;
    when Fullgraphics_3R => C_LineCounter <= Line_2;
    when Fullgraphics_6C => C_LineCounter <= Line_2;
    when others =>          C_LineCounter <= Line_0; 
  end case;
end process;

-------------------------------------------------
--                                             --
--             MEMORY MAP TYPE #0              --
--                                             --
-------------------------------------------------
process(vma, Address, UpperAddress, LowerAddress)   
begin
  -- Valid memory address
  if(vma=ACTIF) then 
    -- 0xFF00h..0xFFFFh
    if(UpperAddress>Ad_FE) then
      -- 0xFFE0h..0xFFFFh
      if(LowerAddress>Ad_DF) then
        S_Value <="010"; -- s=2
      -- 0xFF60h..0xFFDFh
      elsif(LowerAddress>Ad_5F) then 
        S_Value <="111"; -- s=7  
      -- 0xFF40h..0xFF5Fh (I/O 2)
      elsif(LowerAddress>Ad_3F) then 
        S_Value <="110"; -- s=6       
       -- 0xFF20h..0xFF3Fh (I/O 1)
      elsif(LowerAddress>Ad_1F) then 
        S_Value <="101"; -- s=5  
       -- 0xFF00h..0xFF1Fh (I/O 0 SLOW)
      else
        S_Value <="100"; -- s=4       
      end if;         
    ----------------------------
    --       Memory area      --
    ----------------------------
    -- 0xC000h..0xFEFFh
    elsif(UpperAddress>Ad_BF) then
      S_Value <="011"; -- s=3  
    -- 0xA000h..0xBFFFh (ROM)
    elsif(UpperAddress>Ad_9F) then
      S_Value <="010"; -- s=2  
    -- 0x8000h..0x9FFFh (ROM)
    elsif(UpperAddress>Ad_7F) then
      S_Value <="001"; -- s=1 
    -- 0x0000h..0x7FFFh (RAM)
    else
      S_Value <="000"; -- s=0      
    end if;
  --
  else 
    S_Value <="000"; -- s=0 
  end if;
end process;

-- VDG mode update
VDG_Update <= ACTIF when(Address>=VDG0_Border and Address<=VDG2_Border and VMA=ACTIF) else 
              INACTIF; 

-- Offset flag update
Offset_Update <= ACTIF when(Address>=F0_Border and Address<=F6_Border and VMA=ACTIF) else 
                 INACTIF;
                 
                 
-- Speed flag update
Speed_Update <= ACTIF when(Address>=R0_Border and Address<=R1_Border and VMA=ACTIF) else 
                INACTIF;

-- VDG Mode
SAM_Mode <= VDG2&VDG1&VDG0;
         
-- Subtract the base offset address
SubOffset <= x"A"+Address(3 downto 0);

-- Offset output
Offset <= F6 & F5 & F4 & F3 & F2 & F1 & F0 & "000000000";

-- Pending increment: DA0 has changed level but the VDU_Address register has
-- not taken it into account yet (State holds the last level seen on DA0).
-- Adding it here removes the one-cycle delay of the register: the BRAM gets
-- the new address on the same edge as before the SAM, when the VDG addressed
-- the RAM directly. On the next edge VDU_Address becomes n+1 and Pending
-- falls back to 0: the address never jumps twice.
Pending <= "000000000000" & (DA0 xor State);

-- VDU Offset address
-- R1=1 mode (1.8 MHz everywhere): the real SAM no longer has a half-cycle
-- reserved for video and permanently drives the 6809 address to the RAM. The
-- VDG therefore reads whatever the CPU addresses and the screen shows data
-- unrelated to the video page, as on the real machine. The video counter
-- keeps following DA0: the picture is correct again as soon as slow mode
-- is restored.
-- R1R0=00 and 01 modes: video is served normally.
Addr_Out <= Address when(R1=ACTIF) else
            ("000"&(VDU_Address+Pending))+Offset;

-- s2&s1&s1
s0 <= S_Value(0);
s1 <= S_Value(1);
s2 <= S_Value(2);

end Behavioral;

