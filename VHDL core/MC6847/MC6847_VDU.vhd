----------------------------------------------------------------------------------
-- Author: D Laurens  
-- 
-- Create Date:    09:37:14 11/29/2014 
-- Design Name: 
-- Module Name:    MC6847_VDU - Behavioral 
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
-- Emulation of the MC6847 circuit in all its modes.
-- The hToggle and vToggle signals double the character size.
-- To keep the original size, simply change the state of these signals.
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;

entity MC6847_VDU is
    Port ( Clock    : in  std_logic;
           an_g     : in  std_logic;
           an_s     : in  std_logic;
           intn_ext : in  std_logic;
           css      : in  std_logic;
           inv_Char : in  std_logic;
           gm0      : in  std_logic;
           gm1      : in  std_logic;
           gm2      : in  std_logic;			  
		   RomData  : in  std_logic_vector(7 downto 0);
           RamData  : in  std_logic_vector(7 downto 0);
	       RomAddr  : out std_logic_vector(8 downto 0);
           RamAddr  : out std_logic_vector(12 downto 0);
           h_sync_n : out std_logic;
           v_sync_n : out std_logic;
           red      : out std_logic;
           green    : out std_logic;
           blue     : out std_logic
         );
end MC6847_VDU;

architecture Behavioral of MC6847_VDU is

------------ CONSTANTS ---------------------
constant ACTIF   : std_logic :='1';
constant INACTIF : std_logic :='0';

-- Pixel double
constant NbrOfPixelChar    : integer :=2;
-- Maximum number of characters per line: 32
constant NbrOfHorChar     : integer :=NbrOfPixelChar*32; 
-- Maximum number of lines: 16.
constant NbrOfVerChar     : integer :=NbrOfPixelChar*16; 

-- Position of the graphics window on the screen.
-- The top vertical position is defined by YTopWindow and the
-- horizontal one by XTopWindow. The XBottomWindow and YBottomWindow signals
-- give a graphics window size of 256 x 192.
constant XPosition        : integer := (640-(8*NbrOfHorChar))/2; 
constant YPosition        : integer := (480-(12*NbrOfVerChar))/2; 
constant XTopWindow       : integer :=XPosition;
constant YTopWindow       : integer :=YPosition;
constant XBottomWindow    : integer :=8*NbrOfHorChar+XTopWindow;
constant YBottomWindow    : integer :=12*NbrOfVerChar+YTopWindow;

-- Position of the screen border.
-- The top vertical position is defined by YTopBorder and the
-- horizontal one by XTopBorder, together with XBottomBorder and YBottomBorder.
-- The screen border has a fixed size of 25 pixels.
constant XTopBorder       : integer := XTopWindow-25;
constant YTopBorder       : integer := YTopWindow-25;
constant XBottomBorder    : integer := XBottomWindow+25;
constant YBottomBorder    : integer := YBottomWindow+25;

constant h_Count_Max      : integer :=799;
constant v_Count_Max      : integer :=524;

-- Timing constants for the synchronization signals
-- Resolution 640*480, 60Hz refresh rate, 25Mhz pixel clock
--
-- Horizontal synchronization signals
--
--  _______________________________________________                      _______________
-- |                                               |____________________|
--                  H_VIDEO         H_FRONT_PORCH     H_HORIZ_SYNC        H_BACK_PORCH
--
constant H_FRONT_PORCH    : integer := 16;
constant H_HORIZ_SYNC     : integer := H_FRONT_PORCH + 96;
constant H_BACK_PORCH     : integer := H_HORIZ_SYNC + 48;
constant H_INCREMENT      : integer := 698;
constant H_VIDEO          : integer := 640;
--
-- Vertical synchronization signals
--
--  _______________________________________________                      _______________
-- |                                               |____________________|
--                  V_VIDEO         V_FRONT_PORCH     V_HORIZ_SYNC        V_BACK_PORCH
--
constant V_FRONT_PORCH    : integer := 10;
constant V_HORIZ_SYNC     : integer := V_FRONT_PORCH + 2;
constant V_BACK_PORCH     : integer := V_HORIZ_SYNC + 33;
constant V_VIDEO          : integer := 480;

-- Color definitions
constant BlackColour      : std_logic_vector(2 downto 0) := "000";
constant BlueColour       : std_logic_vector(2 downto 0) := "001";
constant GreenColour      : std_logic_vector(2 downto 0) := "010";
constant CyanColour       : std_logic_vector(2 downto 0) := "011";
constant RedColour        : std_logic_vector(2 downto 0) := "100";
constant MagentaColour    : std_logic_vector(2 downto 0) := "101";
constant YellowColour     : std_logic_vector(2 downto 0) := "110";
constant WhiteColour      : std_logic_vector(2 downto 0) := "111";

-- Mode definitions
constant AlphanumericMode : std_logic_vector(3 downto 0) := "0000";
constant SemiGraphic4Mode : std_logic_vector(3 downto 0) := "0001";
constant SemiGraphic6Mode : std_logic_vector(3 downto 0) := "0010";
constant Gc1Mode          : std_logic_vector(3 downto 0) := "0011";
constant Gc2Mode          : std_logic_vector(3 downto 0) := "0100";
constant Gc21Mode         : std_logic_vector(3 downto 0) := "0101";
constant Gc22Mode         : std_logic_vector(3 downto 0) := "0110";
constant Gc3Mode          : std_logic_vector(3 downto 0) := "0111";
constant Gc31Mode         : std_logic_vector(3 downto 0) := "1000";
constant Gc6Mode          : std_logic_vector(3 downto 0) := "1001";
constant Gc61Mode         : std_logic_vector(3 downto 0) := "1010";
constant prohibitedMode   : std_logic_vector(3 downto 0) := "1111";

-- Number of pixels according to the mode
constant SG4_6_PixelCnt   : integer := 7; 
constant GC21_PixelCnt    : integer := 7; 
constant GC1_PixelCnt     : integer := 15; 

-- RAM increment according to the mode
constant SG4_6_MinusRam   : std_logic_vector(12 downto 0) := "0000000100000";
constant GC1_MinusRam     : std_logic_vector(12 downto 0) := "0000000010000";
constant GC21_MinusRam    : std_logic_vector(12 downto 0) := "0000000100000";

-- Number of lines according to the mode
constant SG4_6_Line       : integer := 11; 
constant GC1_Line         : integer := 2; 
constant GC22_Line        : integer := 1; 
constant GC3_Line         : integer := 1; 
constant GC31_Line        : integer := 0; 
constant GC6_Line         : integer := 0; 
constant GC61_Line        : integer := 0; 

-- Signal used to double the number of column pixels
signal hToggle            : std_logic:='0';
-- Signal used to double the number of line pixels
signal vToggle            : std_logic:='0';

-- Internal clock
signal Vga_Clock          : std_logic:='0';
-- Display enable signal
signal Display_On         : std_logic; 
-- v_sync duplication signal
signal v_sync_Int         : std_logic;
-- Horizontal counter
signal h_Count            : integer range 0 to 799:=h_Count_Max;
-- Vertical counter
signal v_Count            : integer range 0 to 524:=0;

-- Pixel counter for the horizontal serialization
signal HorPixelCnt        : integer range 0 to 15:=0;
signal NbrOfHorPixelCnt   : integer range 0 to 15:=0;
-- Pixel counter for the vertical serialization
signal VerPixelCnt        : integer range 0 to 7:=0;
-- Pixel counter for the complete serialization of a character
signal LineCounter        : integer range 0 to 11:=0;
signal NbrOfLine          : integer range 0 to 11:=0;
-- Pixel and line indices counting down to 0 (see their assignment)
signal PixIdx             : integer range 0 to 15;
signal LineIdx            : integer range 0 to 11;

-- Internal addressing signal for the external RAM
signal Int_RamAddr        : std_logic_vector(12 downto 0):="0000000000000";
signal MinusRamAddr       : std_logic_vector(12 downto 0);   
-- Copy signal for the external RAM data
signal SemiGraphicData    : std_logic_vector(7 downto 0):=x"00";

-- Signals for the internal delay
signal Delayed_an_s       : std_logic;
signal Delayed_an_g       : std_logic;
signal Delayed_inv_Char   : std_logic;

-- Pixel display enable
signal LimitDisplay       : std_logic;
signal Border             : std_logic;
signal PixelOn            : std_logic:='0';

signal Red_Pixel          : std_logic;
signal Green_Pixel        : std_logic;
signal Blue_Pixel         : std_logic;
signal PixTab             : integer range 0 to 7;

signal AlphanumericPixel  : std_logic;  
signal SemiGraphic4Pixel  : std_logic; 
signal SemiGraphic6Pixel  : std_logic;

signal GC2                : std_logic;
signal GC1                : std_logic_vector(1 downto 0);
signal GC21               : std_logic_vector(1 downto 0);
signal GCOLOUR            : std_logic_vector(1 downto 0);
signal TEST               : std_logic_vector(1 downto 0); 
signal RGB4_Pixel         : std_logic_vector(2 downto 0);
signal RGB6_Pixel         : std_logic_vector(2 downto 0);
signal RGB_GC1            : std_logic_vector(2 downto 0);
signal RGB_GC2            : std_logic_vector(2 downto 0);
signal RGB_GC61           : std_logic_vector(2 downto 0);
signal BorderColor        : std_logic_vector(2 downto 0);
signal DisplayMode        : std_logic_vector(3 downto 0); 

begin
-- Input clock divided by 2
process(Clock)
begin
  if (Rising_edge(Clock)) then
    Vga_Clock <= not(Vga_Clock);
  end if;
end process;
 
-- Horizontal and vertical line counter management
process(Vga_Clock)
begin
  -- Wait for the rising edge of the VGA clock
  if (Rising_edge(Vga_Clock)) then
    -- Increment the h_Count counter
	 if (h_Count=h_Count_Max) then
	   h_Count <= 0;
	 else
	   h_Count <= h_Count + 1;
	 end if;
    -- Increment the v_Count counter
	if (h_Count=H_INCREMENT) then
	  if (V_Count=V_Count_Max) then
	    v_Count <= 0;
	  else  
	    v_Count <= v_Count + 1;
	  end if;
	end if;
  end if; 
end process;

-- This routine serializes the data from the external RAM
-- or from the internal ROM according to the mode. This serialization generates
-- the pixels required for the display.
-- Three modes can be distinguished:

-- the first one is alphanumeric.
-- Display of an alphanumeric character.
-- In this display mode, the pages sent contain
-- 16 lines of 32 characters each. Each character
-- is represented by an 8 x 12 pixel matrix.
-- These pixels are not individually accessible,
-- they are stored in an internal ROM that contains 64
-- ASCII characters in an 8 x 8 pixel format.
-- Character format after processing:
--   3->|   |<-->|5
--      ----------   --
--      |        |   |
--      |        |   |  
--      |        |   |  
--  --  |   0   0|   |  
--   |  |   0   0|   12 
--   7  |   00000|   |
--   |  |   0   0|   |
--  --  |   0   0|   |
--   2  |        |   |
--  --  |        |   |
--      ----------
-- The inv_Char input signal performs a video inversion of the character
-- when its value is 1.
-- By default the character is black on a green background when CSS is '0', otherwise
-- it is black on a white background when CSS is '1'.

-- The second mode is semigraphic4, with 4 blocks:
-- each semi-graphic character can be defined by
-- its 4 elements described separately
--       4p     4p
--    ---------------
--    |  L3  |  L2  |  6p
--    ---------------
--    |  L1  |  L0  |  6p
--    ---------------
--
-- The value to send on the data bus then has the following format
--
--  bit7  bit6  bit5  bit4  bit3  bit2  bit1  bit0
--   x     C2    C1    C0    L3    L2    L1    L0
-- This mode is selected when the an_g input signal is 1.
-- Bits C2..C0 select the color of the lit elements
-- according to the following codes.
--  Green   --> 000
--  Yellow  --> 001
--  Blue    --> 010
--  Red     --> 011
--  White   --> 100
--  Cyan    --> 101
--  Magenta --> 110
--  Magenta --> 111 (Orange), this color is not generated by the FPGA board used
-- Note that the black color is active when one of the 4 bits is 0.
--
-- The third mode is semigraphic6.
-- The display uses semi-graphic blocks
-- of 3x2 elements.
--       4p     4p
--    ---------------
--    |  L5  |  L4  |  4p
--    ---------------
--    |  L3  |  L2  |  4p
--    ---------------
--    |  L1  |  L0  |  4p
--    ---------------
--
-- The value to send on the data bus then has the following format
--
--  bit7  bit6  bit5  bit4  bit3  bit2  bit1  bit0
--   C1    C0    L5    L4    L3    L2    L1    L0
-- This mode is selected when the an_g and intn_ext input signals are 1.
-- Bits C1..C0 select the color of the lit elements,
-- together with the CSS signal,
-- giving the following colors according to the CSS C1 C0 codes.
--  Green   --> 000
--  Yellow  --> 001
--  Blue    --> 010
--  Red     --> 011
--  White   --> 100
--  Cyan    --> 101
--  Magenta --> 110
--  Magenta --> 111 (Orange), this color is not generated by the FPGA board used
-- Note that the black color is active when one of the 4 bits is 0.
 
process(Vga_Clock,h_Count,v_Count, LimitDisplay, NbrOfHorPixelCnt, NbrOfLine)
begin
  -- Wait for the rising edge of the VGA clock
  if (Rising_edge(Vga_Clock)) then
	-- When LimitDisplay is ACTIVE, the controller is within
	-- the active display area.
	if (LimitDisplay=ACTIF) then
	  -- Toggle the pixel doubling flag
	  hToggle <= not hToggle;
	  
	  -- Update of the pixel to be processed
	  if (hToggle=ACTIF) then
	    -- Serialization of the data is complete, start again
        -- for data n+1.
	    if (HorPixelCnt>=NbrOfHorPixelCnt) then
	      HorPixelCnt <= 0;
	    -- Decrement the serialization counter.
	    else
	      HorPixelCnt <= HorPixelCnt + 1;  
        end if;
      end if;
     
	  -- Increment the video RAM address at the second-to-last bit,
      -- in order to anticipate the one-cycle delay of the data
      -- update.
      if (hToggle=INACTIF) and (HorPixelCnt>=NbrOfHorPixelCnt) then
        Int_RamAddr <= Int_RamAddr + 1;
      end if;
     
	-- Update of the various variables when outside
	-- the display area.
	else
      -- Counters are reset at each beam return.
      -- This avoids display desynchronization caused by
      -- graphic mode changes.
      if (h_Count=H_INCREMENT) and (v_Count=v_Count_Max) then
        vToggle     <= INACTIF;
        HorPixelCnt <= 0;
        LineCounter <= 0; 
      -- Check of the physical screen limits.
	  elsif (h_Count=h_Count_Max-1) and (v_Count>YTopWindow) and (v_Count<YBottomWindow) then  
	    -- Toggle the pixel doubling flag
        vToggle <= not vToggle;
  
	    -- The 32 characters have been fully displayed.
        -- Move on to the next 32.
		if (LineCounter>=NbrOfLine) and (vToggle=ACTIF) then
		  LineCounter <= 0;
		-- Decrement the line counter
	    else
		  if (vToggle=ACTIF) then
	        LineCounter <= LineCounter + 1;
	      end if;
          -- Subtract 32 from the RAM address, in order
          -- to continue the data serialization
          -- with the next line.
          if (v_Count=YTopWindow) then
            Int_RamAddr <= (others=>'0');
          --
          else
            if (Int_RamAddr > MinusRamAddr) then
              Int_RamAddr <= Int_RamAddr - MinusRamAddr;
            --
            else
              Int_RamAddr <= (others=>'0');
            end if;
          end if;
        end if;
 		     
        -- Increment the line pixel counter;
        -- the pixels outside the lines represent the 4
        -- inactive lines of the character.
        if (vToggle=ACTIF) then
          if (LineCounter>2 and LineCounter<11) then
            VerPixelCnt <= VerPixelCnt + 1;
          --
          else
            VerPixelCnt <= 0;
          end if;
        end if;
      -- Reset the video RAM address
      elsif (v_Count=YTopWindow) and (NbrOfLine>0) then
        Int_RamAddr <= (others=>'0');
      -- Reset the video RAM address for the GC31, GC6, GC61 modes
      elsif (v_sync_Int=INACTIF) and (NbrOfLine=0) then
        Int_RamAddr <= (others=>'0');
      end if;
    end if;
	
	-- The external RAM data is fetched on the next clock cycle.
	-- This provides the value at the right time for the
	-- semigraphic mode.
	SemiGraphicData <= RamData;
	 
    -- Pixel enable according to the alphanumeric or semigraphic mode
    if ((LineCounter>2 and LineCounter<11) or an_s=ACTIF or an_g=ACTIF) then
	  PixelOn <= ACTIF;
    --
    else
      PixelOn  <= INACTIF;
    end if; 
	 
    -- The signals are delayed by one clock cycle
    Delayed_an_s     <= an_s;
    Delayed_an_g     <= an_g;
    Delayed_inv_Char <= inv_Char;
  end if;   
end process;

-- The pixel and line counters count up from 0, whereas the pixel decoding
-- below and the character ROM expect the first pixel of a byte on bit 7
-- and the first line of a character row at the top: the indices give
-- that decreasing order. If a mode change leaves a counter above its
-- limit, the index is forced to 0 until the counter wraps.
PixIdx  <= NbrOfHorPixelCnt - HorPixelCnt when (HorPixelCnt <= NbrOfHorPixelCnt) else 0;
LineIdx <= NbrOfLine - LineCounter        when (LineCounter <= NbrOfLine)        else 0;

-- Internal ROM and external RAM addressing:
-- the shift correctly points to the
-- data to serialize in the internal ROM.
-- In the end, this shift performs a multiplication by 8.
RomAddr <= VerPixelCnt+(RamData(5 downto 0)&"000");
RamAddr <= Int_RamAddr; 
              
h_sync_n  <= INACTIF when(h_Count>=H_VIDEO+H_FRONT_PORCH and h_Count<H_VIDEO+H_HORIZ_SYNC) else 
              ACTIF;
          
v_sync_Int <= INACTIF when(v_Count>=V_VIDEO+V_FRONT_PORCH and v_Count<V_VIDEO+V_HORIZ_SYNC) else
              ACTIF;

v_sync_n   <= v_sync_Int;

-- If Vertical synchronization and Horizontal synchronization are ACTIVE, the
-- display is available
Display_On <= ACTIF when(h_Count<H_VIDEO and v_Count<V_VIDEO) else
              INACTIF;

-- Position the 256 x 192 pixel display window on the screen.
LimitDisplay <= ACTIF when (h_Count>=XTopWindow and h_Count<XBottomWindow and 
                            v_Count>=YTopWindow and v_Count<YBottomWindow) else 
                INACTIF;
                            
-- Position the screen border.
Border <= ACTIF when (h_Count>=XTopBorder and h_Count<XBottomBorder and 
                      v_Count>=YTopBorder and v_Count<YBottomBorder and LimitDisplay=INACTIF) else 
          INACTIF;

-- Selection of the total number of pixels for the current mode
-- RAM adjustment according to the current mode
-- Selection of the total number of lines to display for the current mode
process(DisplayMode, Delayed_an_g)
variable Tmp0 : integer range 0 to 11;
variable Tmp1 : integer range 0 to 15;  
variable Tmp2 : std_logic_vector(12 downto 0);
begin
  if(Delayed_an_g=INACTIF) then
    Tmp0 := SG4_6_Line;
    Tmp1 := SG4_6_PixelCnt;
    Tmp2 := SG4_6_MinusRam;
  --
  else
    case DisplayMode is 
      when "0011" => Tmp0 := GC1_Line;
                     Tmp1 := GC1_PixelCnt;
                     Tmp2 := GC1_MinusRam;
                     
      when "0100" => Tmp0 := GC1_Line;
                     Tmp1 := GC1_PixelCnt;
                     Tmp2 := GC1_MinusRam;
                     
      when "0101" => Tmp0 := GC1_Line;
                     Tmp1 := GC21_PixelCnt; 
                     Tmp2 := GC21_MinusRam;
                     
      when "0110" => Tmp0 := GC22_Line;
                     Tmp1 := GC1_PixelCnt;
                     Tmp2 := GC1_MinusRam;
                     
      when "0111" => Tmp0 := GC3_Line;
                     Tmp1 := GC21_PixelCnt; 
                     Tmp2 := GC21_MinusRam;
                     
      when "1000" => Tmp0 := GC31_Line;
                     Tmp1 := GC1_PixelCnt;
                     Tmp2 := GC1_MinusRam;
                     
      when "1001" => Tmp0 := GC6_Line;
                     Tmp1 := GC21_PixelCnt; 
                     Tmp2 := GC21_MinusRam;
                     
      when others => Tmp0 := GC61_Line;
                     Tmp1 := GC21_PixelCnt;
                     Tmp2 := GC1_MinusRam;
    end case;
  end if;
  
  NbrOfLine        <= Tmp0;
  NbrOfHorPixelCnt <= Tmp1;
  MinusRamAddr     <= Tmp2;
end process; 

-- Mode selection
process(Delayed_an_s, intn_ext, Delayed_an_g, gm0, gm1, gm2)
variable Gm   : std_logic_vector(3 downto 0);
variable Disp : std_logic_vector(3 downto 0);   
begin
  gm := Delayed_an_g&gm2&gm1&gm0;
  TEST <= "00";
  
  case gm is
    when "1000" => Disp := Gc1Mode;  
                   TEST <= "01";
    when "1001" => Disp := Gc2Mode;   
                   TEST <= "10";
    when "1010" => Disp := Gc21Mode;  
                   TEST <= "01";
    when "1011" => Disp := Gc22Mode;    
                   TEST <= "10";
    when "1100" => Disp := Gc3Mode;  
                   TEST <= "01";
    when "1101" => Disp := Gc31Mode;  
                   TEST <= "10";  
    when "1110" => Disp := Gc6Mode;  
                   TEST <= "01";
    when "1111" => Disp := Gc61Mode; 
    when others =>
      if(Delayed_an_s=INACTIF and intn_ext=INACTIF) then
        Disp := AlphanumericMode;
      --
      elsif(Delayed_an_s=ACTIF and intn_ext=INACTIF) then
        Disp := SemiGraphic4Mode;
      --
      elsif(Delayed_an_s=ACTIF and intn_ext=ACTIF) then
        Disp := SemiGraphic6Mode;  
      --
      else
        Disp := prohibitedMode;       
      end if;      
  end case; 
  
  DisplayMode <= Disp; 
end process;
        

-- The inv_Char signal performs a logical inversion of the current pixel.
process(Delayed_inv_Char, RomData, PixIdx)
variable Tmp : std_logic;
begin
  Tmp := RomData(PixIdx mod 8);
  
  if(Delayed_inv_Char=ACTIF) then
    Tmp := not Tmp;
  end if;
  
  AlphanumericPixel <= Tmp;
end process;

-- Data serialization in semigraphic4 mode
-- Serialization by 4-bit x 6-bit blocks
SemiGraphic4Pixel <= SemiGraphicData(3) when (LineIdx>5 and PixIdx>3) else
                     SemiGraphicData(2) when (LineIdx>5 and PixIdx<4) else
                     SemiGraphicData(1) when (LineIdx<6 and PixIdx>3) else
					 SemiGraphicData(0);
							
-- Data serialization in semigraphic6 mode
-- Serialization by 4-bit x 4-bit blocks
SemiGraphic6Pixel <= SemiGraphicData(5) when (LineIdx>7 and PixIdx>3) else
                     SemiGraphicData(4) when (LineIdx>7 and PixIdx<4) else
                     SemiGraphicData(1) when (LineIdx<4 and PixIdx>3) else
					 SemiGraphicData(0) when (LineIdx<4 and PixIdx<4) else
				 	 SemiGraphicData(3) when (PixIdx>3)                   else
				  	 SemiGraphicData(2);
 
-- Data serialization in GC1 mode
-- Line-by-line serialization
GC1      <= SemiGraphicData(7 downto 6) when (PixIdx>11) else    
            SemiGraphicData(5 downto 4) when (PixIdx<12 and PixIdx>7) else 
            SemiGraphicData(3 downto 2) when (PixIdx<8 and PixIdx>3)  else 
            SemiGraphicData(1 downto 0);  
            
-- Data serialization in GC2 mode
-- Line-by-line serialization
GC2      <= SemiGraphicData(7) when (PixIdx>13) else    
            SemiGraphicData(6) when (PixIdx<14 and PixIdx>11) else 
            SemiGraphicData(5) when (PixIdx<12 and PixIdx>9)  else 
            SemiGraphicData(4) when (PixIdx<10 and PixIdx>7)  else
            SemiGraphicData(3) when (PixIdx<8 and PixIdx>5)   else
            SemiGraphicData(2) when (PixIdx<6 and PixIdx>3)   else
            SemiGraphicData(1) when (PixIdx<4 and PixIdx>1)   else
            SemiGraphicData(0);
            
-- Data serialization in GC3 mode
-- Line-by-line serialization
GC21     <= SemiGraphicData(7 downto 6) when (PixIdx>5) else    
            SemiGraphicData(5 downto 4) when (PixIdx<6 and PixIdx>3) else 
            SemiGraphicData(3 downto 2) when (PixIdx<4 and PixIdx>1) else 
            SemiGraphicData(1 downto 0); 
							
-- Color for the semigraphic4 mode
process(SemiGraphicData(6 downto 4))
variable RGB4 : std_logic_vector(2 downto 0);
begin
  case SemiGraphicData(6 downto 4) is
    when "000"  => RGB4 := GreenColour;
    when "001"  => RGB4 := YellowColour;
    when "010"  => RGB4 := BlueColour;
    when "011"  => RGB4 := RedColour;
    when "100"  => RGB4 := WhiteColour;
    when "101"  => RGB4 := CyanColour;
    when others => RGB4 := MagentaColour;
  end case;
  
  RGB4_Pixel <= RGB4;
end process; 
				  
-- Color for the semigraphic6 mode
process(css, SemiGraphicData(7 downto 6))
variable RGB6  : std_logic_vector(2 downto 0);
variable DUMMY : std_logic_vector(2 downto 0);
begin
  DUMMY := css&SemiGraphicData(7 downto 6);
  case DUMMY is
    when "000"  => RGB6 := GreenColour;
    when "001"  => RGB6 := YellowColour;
    when "010"  => RGB6 := BlueColour;
    when "011"  => RGB6 := RedColour;
    when "100"  => RGB6 := WhiteColour;
    when "101"  => RGB6 := CyanColour;
    when others => RGB6 := MagentaColour;
  end case;
  
  RGB6_Pixel <= RGB6;
end process; 

-- Intermediate signal GC1, GC21
GCOLOUR <= GC1  when (DisplayMode=Gc1Mode)  else 
           GC21;
           
-- Color for the GC1 mode
process(css, GCOLOUR)
variable RGB1  : std_logic_vector(2 downto 0);
variable DUMMY : std_logic_vector(2 downto 0);
begin
  DUMMY := css&GCOLOUR;
  case DUMMY is
    when "000"  => RGB1 := GreenColour;
    when "001"  => RGB1 := YellowColour;
    when "010"  => RGB1 := BlueColour;
    when "011"  => RGB1 := RedColour;
    when "100"  => RGB1 := WhiteColour;
    when "101"  => RGB1 := CyanColour;
    when others => RGB1 := MagentaColour;
  end case;
  
  RGB_GC1 <= RGB1;
end process;

-- Color for the GC2 mode
RGB_GC2 <=   BlackColour   when (GC2=INACTIF and css=INACTIF) else
             GreenColour   when (GC2=ACTIF and css=INACTIF)   else
             BlackColour   when (GC2=INACTIF and css=ACTIF)   else
             WhiteColour;   

-- Color for the GC61 mode
RGB_GC61 <=  BlackColour when (SemiGraphicData(PixIdx mod 8)=INACTIF and css=INACTIF) else
             GreenColour when (SemiGraphicData(PixIdx mod 8)=ACTIF   and css=INACTIF) else
             BlackColour when (SemiGraphicData(PixIdx mod 8)=INACTIF and css=ACTIF)   else
             WhiteColour;     

							
-- Pixel color
-- The CSS signal selects the color of the character and of the screen background:
-- in alphanumeric mode the default color is black on green when CSS is '0',
-- otherwise black on white when CSS is '1'.
PixTab <= 0 when (DisplayMode=SemiGraphic4Mode) else
          1 when (DisplayMode=SemiGraphic6Mode) else
          2 when (TEST="01") else
          3 when (TEST="10") else
          4 when (DisplayMode=Gc61Mode) else
          5 when (DisplayMode=AlphanumericMode and css=INACTIF) else
          6 when (DisplayMode=AlphanumericMode and css=ACTIF) else
          7;
          
-- Green          
process(PixTab, DisplayMode, SemiGraphic4Pixel, SemiGraphic6Pixel, RGB4_Pixel, RGB6_Pixel,
        RGB_GC1, RGB_GC2, RGB_GC61, AlphanumericPixel)
variable PixGreen : std_logic;
begin
  if(DisplayMode=AlphanumericMode) then
    PixGreen := AlphanumericPixel; 
  --
  else
    case PixTab is 
      when 0      => PixGreen := SemiGraphic4Pixel and RGB4_Pixel(1);
      when 1      => PixGreen := SemiGraphic6Pixel and RGB6_Pixel(1);    
      when 2      => PixGreen := RGB_GC1(1);
      when 3      => PixGreen := RGB_GC2(1);    
      when 4      => PixGreen := RGB_GC61(1);    
      when others => PixGreen := INACTIF; 
    end case;
  end if;
  
  Green_Pixel <= PixGreen;      
end process;

-- Blue          
process(PixTab, SemiGraphic4Pixel, SemiGraphic6Pixel, RGB4_Pixel, RGB6_Pixel,
        RGB_GC1, RGB_GC2, RGB_GC61, AlphanumericPixel)
variable PixBlue : std_logic;
begin
  case PixTab is 
    when 0      => PixBlue := SemiGraphic4Pixel and RGB4_Pixel(0);
    when 1      => PixBlue := SemiGraphic6Pixel and RGB6_Pixel(0);    
    when 2      => PixBlue := RGB_GC1(0);
    when 3      => PixBlue := RGB_GC2(0);    
    when 4      => PixBlue := RGB_GC61(0);    
    when 5      => PixBlue := INACTIF;
    when 6      => PixBlue := AlphanumericPixel;
    when others => PixBlue := INACTIF; 
  end case;
  
  Blue_Pixel <= PixBlue;      
end process;

-- Red          
process(PixTab, SemiGraphic4Pixel, SemiGraphic6Pixel, RGB4_Pixel, RGB6_Pixel,
        RGB_GC1, RGB_GC2, RGB_GC61, AlphanumericPixel)
variable PixRed : std_logic;
begin
  case PixTab is 
    when 0      => PixRed := SemiGraphic4Pixel and RGB4_Pixel(2);
    when 1      => PixRed := SemiGraphic6Pixel and RGB6_Pixel(2);    
    when 2      => PixRed := RGB_GC1(2);
    when 3      => PixRed := RGB_GC2(2);    
    when 4      => PixRed := RGB_GC61(2);    
    when 5      => PixRed := INACTIF;
    when 6      => PixRed := AlphanumericPixel;
    when others => PixRed := INACTIF; 
  end case;
  
  Red_Pixel <= PixRed;      
end process;
               
-- Screen border color management
BorderColor <= BlackColour when (Delayed_an_g=INACTIF) else
               GreenColour when (css=INACTIF)          else
               WhiteColour;

-- Video inversion is performed when the inv_Char signal is '1'; this option
-- is only available in alphanumeric mode.
process(LimitDisplay, Delayed_inv_Char, PixelOn, DisplayMode, Green_Pixel, 
        blue_Pixel, red_Pixel, BorderColor, Border, Display_On, css)
begin
  -- Blank lines of an inverted character: they take the character background
  -- colour, as on the real 6847 where the whole 8 x 12 cell is inverted.
  -- Green when CSS=0, white when CSS=1 (same colour as the background given
  -- by PixTab 5 / 6).
  if(LimitDisplay=ACTIF and Delayed_inv_Char=ACTIF and PixelOn=INACTIF and DisplayMode=AlphanumericMode) then
    green <= ACTIF;
    blue  <= css;
    red   <= css;
  --
  elsif(LimitDisplay=ACTIF) then
    green <=  Green_Pixel and PixelOn;
    blue  <=  blue_Pixel  and PixelOn;       
    red   <=  red_Pixel   and PixelOn; 
  --
  elsif(Border=ACTIF) then
    green <=  BorderColor(1);
    blue  <=  BorderColor(0);       
    red   <=  BorderColor(2);  
  --
  else
    green <=  ACTIF and Display_On;
    blue  <=  INACTIF;       
    red   <=  ACTIF and Display_On;   
  end if; 
end process;

end Behavioral;

