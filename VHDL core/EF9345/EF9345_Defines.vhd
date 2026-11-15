----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date:    16:02:07 05/28/2015 
-- Design Name: 
-- Module Name:    EF9345_Defines - Behavioral 
-- Project Name: 
-- Target Devices: XC7A35T
-- Tool versions: 
-- Description:
--
-- Dependencies: 
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments: 
--
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;

PACKAGE EF9345_Defines IS

-- Active-high signals
constant ACTIF    : std_logic := '1';
constant INACTIF  : std_logic := '0';

-- FPGA base frequency in hertz
constant MEGAHERTZ      : integer := 1000000;
constant FREQUENCE_BASE : integer := 130*MEGAHERTZ;

-- Maximum number of characters per line in 40-column mode
constant NbrOfHorChar40 : integer :=40; 
-- Maximum number of characters per line in 80-column mode
constant NbrOfHorChar80 : integer :=80;
-- Maximum number of lines: 25.
constant NbrOfVerChar   : integer :=25;
-- Line zoom
-- A zoom factor of 3 is applied to the displayed lines
constant NbrOfLineZoom  : integer :=3;
-- Number of pixels per line for the 40/80-column display modes
-- 960 pixels are used so that the characters align perfectly
-- in both modes.
-- 40-column mode => 40*8=320 pixels
-- 80-column mode => 80*6=480 pixels
-- This gives a ratio of 1.5 between the two modes; to compensate for it,
-- the number of pixels is multiplied by 3 in 40-column mode and by 2 in
-- 80-column mode.
constant NbrOfPixelPerLine  : integer := 6*NbrOfHorChar80*2; 

-- Position of the graphics window on the screen.
-- The top vertical position is defined by YTopWindow and the
-- horizontal one by XTopWindow. The XBottomWindow and YBottomWindow signals
-- give a graphics window size of 960 x 500.
constant XTopWindow      : integer :=2+(NbrOfLineZoom*10)-1;
constant YTopWindow      : integer :=9;
constant XBottomWindow   : integer :=NbrOfPixelPerLine+XTopWindow-1;
constant YBottomWindow   : integer :=NbrOfLineZoom*10*NbrOfVerChar+YTopWindow;

-- Anticipation of the first character of a line
constant XStarDisplay    : integer :=XTopWindow-8;

-- Position of the screen border.
-- The top vertical position is defined by YTopBorder and the
-- horizontal one by XTopBorder, together with XBottomBorder and YBottomBorder.
-- The screen border has a fixed size of 25 pixels.
--constant YTopBorder      : integer := YTopWindow-(NbrOfBorderZoom*10);
--constant YBottomBorder   : integer := YBottomWindow+(NbrOfBorderZoom*10);
constant XTopBorder      : integer := XTopWindow-(NbrOfLineZoom*10);
constant XBottomBorder   : integer := XBottomWindow+(NbrOfLineZoom*10);
constant YTopBorder      : integer := YTopWindow-9;
constant YBottomBorder   : integer := YBottomWindow+9;

-- Service line, S flag of the PAT register
constant SMaintenanceLine : integer :=YTopWindow+(NbrOfLineZoom*10);  

-- Constants for the Ub and Lb flags of the PAT register
constant LbBorderDisplay : integer :=SMaintenanceLine+(12*NbrOfLineZoom*10); -- The margin covers 12+1 lines
constant UbBorderDisplay : integer :=YBottomWindow-(12*NbrOfLineZoom*10); -- The margin covers 12+1 lines

-- Constant for bit 0 of the TGS register (number of lines per frame).
-- TGS0 = 0 : 625-line standard, the bulk is displayed for 240 TV lines (24 rows).
-- TGS0 = 1 : 525-line standard, the bulk is displayed for 200 TV lines (20 rows).
-- With TGS0 = 1, bulk rows 21 to 24 (v = 639 to 758) are displayed in the margin color.
constant TGS0BorderDisplay : integer :=SMaintenanceLine+(20*NbrOfLineZoom*10); -- 639

constant h_Count_Max : integer :=1343; 
constant v_Count_Max : integer :=805; 


-- Timing constants for the synchronization signals
-- Resolution 1024*768, 60Hz refresh rate, 65Mhz pixel clock
--
-- Horizontal synchronization signals
--
--  _______________________________________________                      _______________
-- |                                               |____________________|
--                  H_VIDEO         H_FRONT_PORCH     H_HORIZ_SYNC        H_BACK_PORCH

constant H_FRONT_PORCH : integer := 24;
constant H_HORIZ_SYNC  : integer := H_FRONT_PORCH + 136;
constant H_BACK_PORCH  : integer := H_HORIZ_SYNC + 160;
-- H_VIDEO is the number of visible pixels: h_Count 0 to 1023 is visible, the
-- front porch is 1024 to 1047, the sync pulse 1048 to 1183 and the back porch
-- 1184 to 1343 (VESA XGA 60 Hz timing). With 1023, the sync started one pixel early.
constant H_VIDEO       : integer := 1024;
--
-- Vertical synchronization signals
--
--  _______________________________________________                      _______________
-- |                                               |____________________|
--                  V_VIDEO         V_FRONT_PORCH     V_HORIZ_SYNC        V_BACK_PORCH
--
constant V_FRONT_PORCH : integer := 3;
constant V_HORIZ_SYNC  : integer := V_FRONT_PORCH + 6;
constant V_BACK_PORCH  : integer := V_HORIZ_SYNC + 29;
-- V_VIDEO is the number of visible lines: v_Count 0 to 767 is visible, the
-- front porch is 768 to 770, the sync pulse 771 to 776 and the back porch
-- 777 to 805 (VESA XGA 60 Hz timing). With 767, the sync started one line early.
constant V_VIDEO       : integer := 768;

-- ASN
constant ASN_2X        : std_logic_vector(3 downto 0) := "0010";

-- Register address definitions
constant AddressR0     : std_logic_vector(2 downto 0) := "000";
constant AddressR1     : std_logic_vector(2 downto 0) := "001";
constant AddressR2     : std_logic_vector(2 downto 0) := "010";
constant AddressR3     : std_logic_vector(2 downto 0) := "011";
constant AddressR4     : std_logic_vector(2 downto 0) := "100";
constant AddressR5     : std_logic_vector(2 downto 0) := "101";
constant AddressR6     : std_logic_vector(2 downto 0) := "110";
constant AddressR7     : std_logic_vector(2 downto 0) := "111";

-- Command definitions
constant CMD_TGS       : std_logic_vector(2 downto 0) := "001";
constant CMD_MAT       : std_logic_vector(2 downto 0) := "010";
constant CMD_PAT       : std_logic_vector(2 downto 0) := "011";
constant CMD_DOR       : std_logic_vector(2 downto 0) := "100";
constant CMD_ROR       : std_logic_vector(2 downto 0) := "111";

constant CMD_NOP       : std_logic_vector(3 downto 0) := "1001";
constant CMD_CLF       : std_logic_vector(5 downto 0) := "000001";
constant CMD_INY       : std_logic_vector(7 downto 0) := "10110000";

constant CLF           : std_logic := INACTIF;
constant KRF           : std_logic := INACTIF;
constant KRG           : std_logic := ACTIF;
constant CMD_VSM       : std_logic_vector(1 downto 0) := "10";
constant CMD_VRM       : std_logic_vector(1 downto 0) := "01";
constant CMD_MVB       : std_logic_vector(1 downto 0) := "01";
constant CMD_MVD       : std_logic_vector(1 downto 0) := "10";
constant CMD_COPY      : std_logic_vector(1 downto 0) := "11";
constant CMD_IND       : std_logic_vector(3 downto 0) := "1000";
constant CMD_KRF       : std_logic_vector(3 downto 0) := "0000";
constant CMD_KRL       : std_logic_vector(3 downto 0) := "0101";
constant CMD_OCT       : std_logic_vector(3 downto 0) := "0011";

constant CMD_CLF_i     : std_logic_vector(2 downto 0) := "000";
constant CMD_KRF_i     : std_logic_vector(2 downto 0) := "001";
constant CMD_KRL_i     : std_logic_vector(2 downto 0) := "010";
constant CMD_OCT_i     : std_logic_vector(2 downto 0) := "011";
constant CMD_COPY_i    : std_logic_vector(2 downto 0) := "100";



-- The copy commands (MVB/MVD/MVT) under the no-stop condition run until a new
-- command aborts them (datasheet, page 36): there is no transfer count limit.

-- Operating mode definitions
constant LongMode40  : std_logic_vector(2 downto 0) := "000";
constant VarMode40   : std_logic_vector(2 downto 0) := "001";
constant ShortMode40 : std_logic_vector(2 downto 0) := "100";
constant LongMode80  : std_logic_vector(2 downto 0) := "011";
constant ShortMode80 : std_logic_vector(2 downto 0) := "010";

-- 16KB
constant Block0      : std_logic_vector(3 downto 0) := "0000";
constant Block1      : std_logic_vector(3 downto 0) := "0001";
constant Block2      : std_logic_vector(3 downto 0) := "0010";
constant Block3      : std_logic_vector(3 downto 0) := "0011";
constant Block4      : std_logic_vector(3 downto 0) := "0100";
constant Block5      : std_logic_vector(3 downto 0) := "0101";
constant Block6      : std_logic_vector(3 downto 0) := "0110";
constant Block7      : std_logic_vector(3 downto 0) := "0111";


constant PointerR6R7 : std_logic := INACTIF; 
constant PointerR4R5 : std_logic := ACTIF; 

constant EvenRow     : std_logic := INACTIF; 
constant OddRow      : std_logic := ACTIF; 

constant EvenColumn  : std_logic := INACTIF; 
constant OddColumn   : std_logic := ACTIF; 

-- Value to subtract to return to the start of the RAM line
constant FirstVRAMAdress : std_logic_vector(9 downto 0) := "0000100111";
-- Multiplication constant 40
constant forty : std_logic_vector(5 downto 0) := "101000";
-- Constant 999
constant NineHundredNinetyNine : std_logic_vector(9 downto 0) := "1111100111";
-- Null address value
constant ZeroValue       : std_logic_vector(9 downto 0) := "0000000000";
-- Null value of the character double-height array
constant ZeroValueFlgTab : std_logic_vector(39 downto 0) := "0000000000000000000000000000000000000000";

-- Timing for the EF9345 character blinking
constant BlinkTempo : integer :=(FREQUENCE_BASE-1)/2; -- About 1s

-- CONSTANT DECLARATIONS FOR THE CharactersDecoder.vhd MODULE
constant G0             : std_logic_vector(2 downto 0):="000";
constant G0Underlining  : std_logic_vector(2 downto 0):="001";
constant G10            : std_logic_vector(2 downto 0):="010";
constant G11            : std_logic_vector(2 downto 0):="011";
constant G20            : std_logic_vector(2 downto 0):="100";
constant G20Underlining : std_logic_vector(2 downto 0):="101";
constant G21            : std_logic_vector(2 downto 0):="110";
constant G21Underlining : std_logic_vector(2 downto 0):="111";
constant Underlining    : std_logic :=ACTIF;

-- Blink masking
constant BlinkMask40 : std_logic_vector(7 downto 0):=x"00";
constant BlinkMask80 : std_logic_vector(7 downto 0):=x"FF";

-- Cursor type
constant FixedComplemented : std_logic :=INACTIF; -- Steady cursor, complements the character
constant FixedUnderlined   : std_logic :=ACTIF;   -- Steady cursor, underlines the character
constant CursorBlinking    : std_logic :=ACTIF;   -- Blinking cursor, complements the character
constant CursorNotBlink    : std_logic :=INACTIF; -- Steady cursor


constant G0_Address   : std_logic_vector(10 downto 0):="00000000000"; -- $000
constant G10_Address  : std_logic_vector(10 downto 0):="10100000000"; -- $500
constant G11_Address  : std_logic_vector(8 downto 0):="000000000"; -- $000;
constant G20_LAddress : std_logic_vector(8 downto 0):="101000000"; -- $140
constant G20_HAddress : std_logic_vector(8 downto 0):="101101000"; -- $168
constant Mask_Address : std_logic_vector(8 downto 0):="110010000"; -- $190

constant Bichrome     : std_logic_vector(1 downto 0):="10";
constant Quadrichrome : std_logic_vector(1 downto 0):="11";

constant UserG0Bichrome  : std_logic:='0';
constant UserG10Bichrome : std_logic_vector(1 downto 0):="10";
constant UserG11Bichrome : std_logic_vector(1 downto 0):="11";

constant HighResolution  : std_logic:='0'; -- High-resolution quadrichrome mode
constant LowResolution   : std_logic:='1'; -- Low-resolution quadrichrome mode

constant FourFirstSlices : std_logic:='0'; -- Use of the first 4 buffer addresses
constant FourLasttSlices : std_logic:='1'; -- Use of the last 4 buffer addresses

-- Color definitions for quadrichrome characters
constant C0 : std_logic_vector(1 downto 0):="00";  
constant C1 : std_logic_vector(1 downto 0):="01"; 
constant C2 : std_logic_vector(1 downto 0):="10"; 
constant C3 : std_logic_vector(1 downto 0):="11"; 

-- Color definitions
constant BlackColour   : std_logic_vector(2 downto 0) := "000";
constant RedColour     : std_logic_vector(2 downto 0) := "001";
constant GreenColour   : std_logic_vector(2 downto 0) := "010";
constant YellowColour  : std_logic_vector(2 downto 0) := "011";
constant BlueColour    : std_logic_vector(2 downto 0) := "100";
constant MagentaColour : std_logic_vector(2 downto 0) := "101";
constant CyanColour    : std_logic_vector(2 downto 0) := "110";
constant WhiteColour   : std_logic_vector(2 downto 0) := "111";

-- MCU Type
constant Motorola      : std_logic:='0';
constant Intel         : std_logic:='1';



end EF9345_Defines;
