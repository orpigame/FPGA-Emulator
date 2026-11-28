--------------------------------------------------------------------------------
-- Company:           
-- Engineer:       D.LAURENS
--
-- Create Date:    18:15:56 25/01/11
-- Design Name:    
-- Module Name:    TMS9928A_CONSTANT - Behavioral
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

PACKAGE TMS9928A_CONSTANT IS

constant ACTIF                : std_logic :='1';
constant INACTIF              : std_logic :='0';

-- 
constant MEGAHERTZ            : integer := 1000000;
constant FREQUENCE_BASE       : integer := 50*MEGAHERTZ; -- Entry clock


----------------------- Screen Definition ---------------------
-- Pixels per character X/Y
constant NbrOfPixelPerChar: integer := 8;
-- Maximum number of characters on a line: 32
constant NbrOfHorChar: integer := 32;
-- Maximum number of lines: 24
constant NbrOfVerChar: integer := 24;
-- Backdrop X: 1 character + 32 characters + 1 character
constant NbrOfHorCharBackDrop: integer := 1;
-- Backdrop Y: 3 characters + 24 characters + 3 characters
constant NbrOfVerCharBackDrop: integer := 2;
-- Zoom factor X/Y allows you to double the number of pixels per character
constant PixelZoom: integer := 2;
-- Number of pixels for the border
constant NbrBorderPixel : integer := 2;

-- Calculation of the total number of pixels for displaying border+backdrop+character
constant NbrofHorMaxPixel     : integer := NbrOfPixelPerChar*(2*NbrOfHorCharBackDrop + NbrOfHorChar);
constant NbrofVerMaxPixel     : integer := NbrOfPixelPerChar*(2*NbrOfVerCharBackDrop + NbrOfVerChar);
-- On applique le zoom
constant NbrofHorMaxPixelZoom : integer := (PixelZoom*NbrofHorMaxPixel) + (2*NbrBorderPixel);
constant NbrofVerMaxPixelZoom : integer := (PixelZoom*NbrofVerMaxPixel) + (2*NbrBorderPixel);

-- Defines the position of the graphics window on the screen.
-- The vertical top position is defined by YTopWindow and the horizontal position by XTopWindow. 
-- The XBottomWindow and YBottomWindow signals
-- allow the graphics window to be sized to 256 x 192.
constant XLeft                : integer := (640-NbrofHorMaxPixelZoom)/2;
constant YUp                  : integer := (480-NbrofVerMaxPixelZoom)/2; 
constant XRight               : integer := NbrofHorMaxPixelZoom + XLeft - 1;
constant YDown                : integer := NbrofVerMaxPixelZoom + YUp - 1;

-- Position border
constant FirstPixLeftBorder   : integer := XLeft;
constant LastPixLeftBorder    : integer := XLeft+NbrBorderPixel - 1;
constant FirstPixRightBorder  : integer := XRight-NbrBorderPixel + 1;
constant LastPixRightBorder   : integer := XRight;

constant FirstPixUpBorder     : integer := YUp;
constant LastPixUpBorder      : integer := YUp+NbrBorderPixel - 1;
constant FirstPixDownBorder   : integer := YDown-NbrBorderPixel + 1;
constant LastPixDownBorder    : integer := YDown;

-- Position backdrop
constant FirstPixLeftBack     : integer := LastPixLeftBorder + 1;
constant LastPixLeftBack      : integer := FirstPixLeftBack + (2*NbrOfPixelPerChar*NbrOfHorCharBackDrop) - 1;
constant FirstPixRightBack    : integer := FirstPixRightBorder - (2*NbrOfPixelPerChar*NbrOfHorCharBackDrop);
constant LastPixRightBack     : integer := FirstPixRightBorder - 1;

constant FirstPixUpBack       : integer := LastPixUpBorder + 1;
constant LastPixUpBack        : integer := FirstPixUpBack + (2*NbrOfPixelPerChar*NbrOfVerCharBackDrop) - 1;
constant FirstPixDownBack     : integer := FirstPixDownBorder - (2*NbrOfPixelPerChar*NbrOfVerCharBackDrop);
constant LastPixDownBack      : integer := FirstPixDownBorder - 1;

-- Position du display
constant LeftPixDisplay       : integer := LastPixLeftBack + 1;
constant RightPixDisplay      : integer := FirstPixRightBack - 1;
constant UpPixDisplay         : integer := LastPixUpBack + 1;
constant DownPixDisplay       : integer := FirstPixDownBack - 1;

-- Left-16
constant XLeftMoins16         : integer := XLeft-16; 

constant h_Count_Max          : integer :=799;
constant v_Count_Max          : integer :=524;

-- Time constants for synchronization signals
-- 640*480 resolution, 60Hz refresh rate, 25MHz pixel
--
-- Horizontal synchronization signals
--
--  _______________________________________________                      _______________
-- |                                               |____________________|
--                  H_VIDEO         H_FRONT_PORCH     H_HORIZ_SYNC        H_BACK_PORCH
--
constant H_FRONT_PORCH        : integer := 16;
constant H_HORIZ_SYNC         : integer := H_FRONT_PORCH + 96;
constant H_BACK_PORCH         : integer := H_HORIZ_SYNC + 48;
constant H_INCREMENT          : integer := 698;
constant H_VIDEO              : integer := 640;
--
-- Signals for vertical synchronization
--
--  _______________________________________________                      _______________
-- |                                               |____________________|
--                  V_VIDEO         V_FRONT_PORCH     V_HORIZ_SYNC        V_BACK_PORCH
--
constant V_FRONT_PORCH        : integer := 10;
constant V_HORIZ_SYNC         : integer := V_FRONT_PORCH + 2;
constant V_BACK_PORCH         : integer := V_HORIZ_SYNC + 33;
constant V_VIDEO              : integer := 480;

-- TMS9928A

-- Registers
constant R0                   : std_logic_vector(2 downto 0):="000";
constant R1                   : std_logic_vector(2 downto 0):="001";
constant R2                   : std_logic_vector(2 downto 0):="010";
constant R3                   : std_logic_vector(2 downto 0):="011";
constant R4                   : std_logic_vector(2 downto 0):="100";
constant R5                   : std_logic_vector(2 downto 0):="101";
constant R6                   : std_logic_vector(2 downto 0):="110";
constant R7                   : std_logic_vector(2 downto 0):="111";

-- Colors identifiant
constant TRANSPARENT          : std_logic_vector(3 downto 0):= x"0";
constant BLACK                : std_logic_vector(3 downto 0):= x"1";
constant MEDIUM_GREEN         : std_logic_vector(3 downto 0):= x"2";
constant LIGHT_GREEN          : std_logic_vector(3 downto 0):= x"3";
constant DARK_BLUE            : std_logic_vector(3 downto 0):= x"4";
constant LIGHT_BLUE           : std_logic_vector(3 downto 0):= x"5";
constant DARK_RED             : std_logic_vector(3 downto 0):= x"6";
constant CYAN                 : std_logic_vector(3 downto 0):= x"7";
constant MEDIUM_RED           : std_logic_vector(3 downto 0):= x"8";
constant LIGHT_RED            : std_logic_vector(3 downto 0):= x"9";
constant DARK_YELLOW          : std_logic_vector(3 downto 0):= x"A";
constant LIGHT_YELLOW         : std_logic_vector(3 downto 0):= x"B";
constant DARK_GREEN           : std_logic_vector(3 downto 0):= x"C";
constant MAGENTA              : std_logic_vector(3 downto 0):= x"D";
constant GRAY                 : std_logic_vector(3 downto 0):= x"E";
constant WHITE                : std_logic_vector(3 downto 0):= x"F";

-- Colors RGB (R G B, 4 bits each): TMS9928A palette as measured on the
-- chip (values used by MAME), rounded from 8 to 4 bits.
-- Former values: dark red A32, medium red F44, light red F86, dark green 070,
-- medium green 5C0, light green 9E5, dark blue 25D, light blue 39E,
-- dark yellow FF3, light yellow FF9, magenta E6A, cyan 0FF, gray 777.
constant BlackColour          : std_logic_vector(11 downto 0) := x"000";

constant DarkRedColour        : std_logic_vector(11 downto 0) := x"C55";
constant MediumRedColour      : std_logic_vector(11 downto 0) := x"F55";
constant LightkRedColour      : std_logic_vector(11 downto 0) := x"F77";

constant DarkGreenColour      : std_logic_vector(11 downto 0) := x"2A3";
constant MediumGreenColour    : std_logic_vector(11 downto 0) := x"2C4";
constant LightGreenColour     : std_logic_vector(11 downto 0) := x"6D7";

constant DrakBlueColour       : std_logic_vector(11 downto 0) := x"55E";
constant LightBlueColour      : std_logic_vector(11 downto 0) := x"77F";

constant DarkYellowColour     : std_logic_vector(11 downto 0) := x"CB5";
constant LightYellowColour    : std_logic_vector(11 downto 0) := x"EC8";

constant MagentaColour        : std_logic_vector(11 downto 0) := x"C5B";
constant CyanColour           : std_logic_vector(11 downto 0) := x"4EE";
constant WhiteColour          : std_logic_vector(11 downto 0) := x"FFF";
constant TransparentColour    : std_logic_vector(11 downto 0) := x"000";
constant GrayColour           : std_logic_vector(11 downto 0) := x"CCC";

constant C_31                 : std_logic_vector(5 downto 0)  := "011111";
constant C_39                 : std_logic_vector(5 downto 0)  := "100111";
constant C_32                 : std_logic_vector(10 downto 0) := "00000100000";
constant C_40                 : std_logic_vector(10 downto 0) := "00000101000";
constant C_799                : std_logic_vector(10 downto 0) := "01100011111";
constant C_999                : std_logic_vector(10 downto 0) := "01111100111";

-- Mode, bits M3 M2 M1. Names follow the TI numbering: mode 1 = text (M1),
-- mode 2 = Graphic II (M3), mode 3 = multicolor (M2)
constant GraphicI             : std_logic_vector(2 downto 0)  := "000";
constant Texte                : std_logic_vector(2 downto 0)  := "001";
constant Multicolor           : std_logic_vector(2 downto 0)  := "010";
constant Bogus3               : std_logic_vector(2 downto 0)  := "011"; -- M1+M2
constant GraphicII            : std_logic_vector(2 downto 0)  := "100";
constant M1_2                 : std_logic_vector(2 downto 0)  := "101"; -- M1+M3
constant M2_3                 : std_logic_vector(2 downto 0)  := "110"; -- M2+M3
constant Bogus7               : std_logic_vector(2 downto 0)  := "111";

end TMS9928A_CONSTANT;
