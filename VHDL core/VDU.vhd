----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date: 26.01.2017 22:30:29
-- Design Name: 
-- Module Name: VDU - Behavioral
-- Project Name: 
-- Target Devices: XC7A35T
-- Tool Versions: 
-- Description: 
-- 
-- Dependencies: 
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Revision 0.02 - 29.11.2026: comments corrected (window values, pixel and address
--                 numbering, HR/80-column sizes, border, half-tone); V_HORIZ_SYNC
--                 renamed V_VERT_SYNC. No functional change.
-- Revision 0.03 - 29.11.2026: the half-tone only applies to the (PxA,PxB)="01" pixels
--                 of the useful window (Px="10"), as in the color table; the 5-pixel
--                 border follows the window of the current mode (BR included).
-- Revision 0.04 - 29.11.2026: constant reset values for ZoomPixelCnt, ZoomLineCnt,
--                 PixelCnt (no more latches built by Vivado for the reset).
-- Additional Comments:
--
-- ********************************************************************************************************************
--               Reminder: operation of the Hector computer video section in LOW RESOLUTION mode
-- ********************************************************************************************************************
--
-- The Hector I has 16KB of RAM, of which 2464 bytes are used as VRAM. This video RAM is located at 0x4000h..0x499Fh.
-- The graphic definition is 112 pixels by 77 lines, which gives a memory size of 8624 pixels. A display
-- pixel uses 2 bits of VRAM, i.e. a maximum size of 2156 bytes for the video memory.
-- This leaves 308 surplus, unused bytes. This peculiarity comes from the handling of a video
-- line, where 32 bytes are needed for its definition while only 28 are used, hence the 4*77 extra
-- bytes, i.e. 308.
--  
-- VGA adaptation
-- The display range starts at pixel 96 and ends at pixel 543, i.e. 448 pixels.
-- A BR mode pixel is encoded on 4 VGA pixels, i.e. a line resolution of 448/4 = 112 pixels.
--             
-- VRAM address                  $0000                      $0001               ....                 $001B             $001C  $001D  $001E  $001F 
-- Data VRAM        b(0,1)|b(2,3)|b(4,5)|b(6,7)    b(0,1)|b(2,3)|b(4,5)|b(6,7)          b(0,1)|b(2,3)|b(4,5)|b(6,7)
-- Line  0:          pix0 | pix1 | pix2 | pix3      pix4 | pix5 | pix6 | pix7           pix108|pix109|pix110|pix111          Not used
--
-- VRAM address                  $0020                      $0021               ....                 $003B                                  $003F
-- Line  1: 
--                                                 //////////////////////////////
-- VRAM address :                $0980                                                                                                      $099F
-- Line  76:
--
-- ********************************************************************************************************************
--               Reminder: operation of the Hector computer video section in HIGH RESOLUTION mode
-- ********************************************************************************************************************
--
-- The ROM ClearScreen routine clears a memory area from 0xC000h to 0xF9BFh, i.e. a VRAM depth
-- of 14784 bytes.
-- The resolution adopted for the emulation is 240 pixels by 224 lines, i.e. 53760 pixels (13440 bytes).
-- In high-resolution mode, a whole line is encoded on 64 bytes, but in reality the visible pixels only use
-- 59 bytes + 4 bits, i.e. 476 bits, the rest being lost.
-- As in BR mode, a pixel is also encoded on 2 bits.
--
-- VGA adaptation
-- The display range starts at pixel 80 and ends at pixel 559, i.e. 480 pixels.
-- An HR mode pixel is encoded on 2 VGA pixels, i.e. a line resolution of 480/2 = 240 pixels.
--  
-- VRAM address                  $0000                      $0001               ....            $003B              $003C  $003F 
-- Data VRAM        b(0,1)|b(2,3)|b(4,5)|b(6,7)    b(0,1)|b(2,3)|b(4,5)|b(6,7)          b(0,1)|b(2,3)|b(4,5)
-- Line  0:          pix0 | pix1 | pix2 | pix3      pix4 | pix5 | pix6 | pix7           pix237|pix238|pix239         Not used
--
-- VRAM address                  $0040                       $0041              ....            $007B                     $007F
-- Line  1:
--                                               //////////////////////////////
-- VRAM address                  $37C0                                                                                    $37FF
-- Line  223 :
--
-- ********************************************************************************************************************
--               Reminder: operation of the Hector MX80 computer video section
-- ********************************************************************************************************************
--
-- The ROM ClearScreen routine clears a memory area from 0xC000h to 0xF9BFh, i.e. a VRAM depth
-- of 14784 bytes.
-- The resolution adopted for the emulation is 480 pixels by 224 lines, i.e. 107520 pixels (13440 bytes).
-- In high-resolution mode, a whole line is encoded on 64 bytes, but in reality the visible pixels only use
-- 59 bytes + 4 bits, i.e. 476 bits, the rest being lost.
-- In this configuration a pixel is now encoded on 1 bit, which increases the resolution.
--
-- VGA adaptation
-- The display range starts at pixel 80 and ends at pixel 559, i.e. 480 pixels.
-- An 80-column mode pixel is encoded on 1 VGA pixel, i.e. a line resolution of 480/1 = 480 pixels.
--
-- VRAM address                      $0000                      ....               $003B                                                 $003C  $003F
-- Data VRAM        b(0)|b(1)|b(2)|b(3)|b(4)|b(5)|b(6)|b(7)              b(0) | b(1) | b(2) | b(3) | b(4) | b(5) | b(6) | b(7)
-- Line  0:         pix0|pix1|pix2|pix3|pix4|pix5|pix6|pix7             pix472|pix473|pix474|pix475|pix476|pix477|pix478|pix479         Not used
--
-- VRAM address                      $0040                       $0041              ....            $007B                     $007F
-- Line  1:
--                                                  //////////////////////////////
-- VRAM address                      $37C0                                                                                    $37FF
-- Line  223 :                                                                                                
--
-- ********************************************************************************************************************
--                                   Reminder: operation of the color encoding section
-- ********************************************************************************************************************
-- The signals below route the video data coming from the VRAM. PIXA is connected to the S0 input,
-- SEL VID is connected to the S1 input of the 74LS153 multiplexer.
--             ___     ___     ___     ___     ___     ___     ___     ___     ___     ___     ___     ___      
-- _____      |   |   |   |   |   |   |   |   |   |   |   |   |   |   |   |   |   |   |   |   |   |   |   |     
-- PIX A   ___|   |___|   |___|   |___|   |___|   |___|   |___|   |___|   |___|   |___|   |___|   |___|   |__   
--                                                                       
--                 _______         _______         _______         _______         _______         _______              
-- SEL VID        |       |       |       |       |       |       |       |       |       |       |       |                                
--         _______|       |_______|       |_______|       |_______|       |_______|       |_______|       |______                      
--  
--
-- PIXEL  |P0 |P1 |P2 |P3 |P0 |P1 |P2 |P3 |P0 |P1 |P2 |P3 |P0 |P1 |P2 |P3 |P0 |P1 |P2 |P3 |P0 |P1 |P2 |P3 |P0 |        
--
-- The Px pair is an arrangement of two bits defining the color of the pixel being displayed.
-- This split therefore encodes 4 pixels per processed byte.
-- These data come from the memory area corresponding to the video memory.
--
-- A sequence of 4 pixels   : P0&P1&P2&P3 --> (P0A,P0B)&(P1A,P1B)&(P2A,P2B)&(P3A,P3B)  
--                          : Video bus   -->   D0  D1    D2  D3    D4  D5    D6  D7
--             
-- The (PxA,PxB) pairs are physically connected to the select inputs of two 74LS153 multiplexers. The resulting
-- binary encoding then enables or not the RED, GREEN, BLUE color pixel.
--
--         ______ 
--        |      |    AY     
--    PxA |      |-----------
--        |      |    BY     |   
--    PxB |      |--------   |
--        |______|        |  |    
--                        |  |     
--                       _|__|_ 
--                      | S0 S1|
--               -------|      |----------- RED
--               D0..D7 |      |
--               -------|      |----------- GREEN
-- REG_COLOUR_A  -------|______|
--                        |  |      
--                        |  |                  
--                       _|__|_                 
--                      | S0 S1|                
--               -------|      |----------- BLUE                
--               D0..D7 |      |                
--               -------|      |----------- 1/2               
-- REG_COLOUR_B  -------|______|               
-- 
--                    
--                    COLOR table 
-- ____________________________________________________________                          
-- |PxA  |  PxB  |    RED    |    GREEN  |   BLUE    |  1/2     |                                         
-- | 0   |   0   | D0_1000h  | D1_1000h  | D2_1000h  |   0      |
-- | 0   |   1   | D3_1000h  | D4_1000h  | D5_1000h  | D6_1800h |
-- | 1   |   0   | D0_1800h  | D1_1800h  | D2_1800h  |   0      |
-- | 1   |   1   | D3_1800h  | D4_1800h  | D5_1800h  |   0      |
--  ------------------------------------------------------------
-- 
-- The D6_1800h signal corresponds to the pixel half-tone.
-- In a MICRONIQUE computer, the half-tone is obtained by halving
-- the amplitude of the RGB signals.
-- The VDU only outputs the HalfTone signal; the halving itself is done by the
-- Basys3Converter module, on the 4 bits of each RED, GREEN, BLUE component:
-- Full tone --> the 4 bits of the component are driven (3..0)
-- Half-tone --> only the 2 middle bits are driven (2..1), the others stay at 0
--
-- In 80-column mode, the REG_COLOUR_B register is not used, only bit 6 for the half-tone
-- of the lit pixels.
--
-- ********************************************************************************************************************
--                                   Mode definitions
-- ********************************************************************************************************************
-- The VGA definition used is 640*480, the pixel frequency is 25Mhz.
-- In low and high resolution, zoom factors are applied on both axes.
--
-- For BR:
-- constant HZoomH1       : integer :=4;  -- Horizontal pixel zoom
-- constant VZoomH1       : integer :=5;  -- Vertical pixel zoom
--
-- For HR:
-- constant HZoomH2       : integer :=2;  -- Horizontal pixel zoom
-- constant VZoomH2       : integer :=2;  -- Vertical pixel zoom
--
-- For 80 columns:
-- constant MX80HZoom     : integer :=HZoomH2/2;  -- Horizontal pixel zoom (1)
-- constant VZoomH2       : integer :=2;          -- Vertical pixel zoom
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;

entity VDU is
   port ( Rst         : in    std_logic; 
          CLK         : in    std_logic; 
          REG_COLOURA : in    std_logic; 
          REG_COLOURB : in    std_logic;
          Resolution  : in    std_logic_vector(1 downto 0); -- Resolution change request (BR, HR, 80 columns)
          DI          : in    std_logic_vector(6 downto 0); 
          QVideo      : in    std_logic_vector(7 downto 0); 
          RAMAddr     : out   std_logic_vector(13 downto 0); 
          HalfTone    : out   std_logic; -- Half-tone signal
          BLUE        : out   std_logic; 
          GREEN       : out   std_logic; 
          HSYNC_n     : out   std_logic; 
          RED         : out   std_logic; 
          VSYNC_n     : out   std_logic
        );
end VDU;

architecture Behavioral of VDU is

------------ CONSTANTS --------------------- 
constant ACTIF   : std_logic :='1';
constant INACTIF : std_logic :='0';

constant LowResolution  : std_logic_vector(1 downto 0):="00";
constant HighResolution : std_logic_vector(1 downto 0):="01";
constant MX80           : std_logic_vector(1 downto 0):="10";

-- HECTOR 1 resolution
--     112x77
constant NbrOfPixelH1  : integer :=112;
constant NbrOfLineH1   : integer :=77;
constant HZoomH1       : integer :=4;  -- Horizontal pixel zoom
constant VZoomH1       : integer :=5;  -- Vertical pixel zoom
constant IncrementH1   : std_logic_vector(13 downto 0) :="00000000000100"; -- Increment of 4
constant BofLineH1     : std_logic_vector(13 downto 0) :="00000000011100"; -- 28

-- HECTOR HRX/HR+ resolution
--     240x224
constant NbrOfPixelH2  : integer :=240;
constant NbrOfLineH2   : integer :=224;
constant HZoomH2       : integer :=2;  -- Horizontal pixel zoom
constant VZoomH2       : integer :=2;  -- Vertical pixel zoom
constant MX80HZoom     : integer :=HZoomH2/2; -- Zoom for 80 columns
constant IncrementH2   : std_logic_vector(13 downto 0) :="00000000000100"; -- Increment of 4
constant BofLineH2     : std_logic_vector(13 downto 0) :="00000000111100"; -- 60

---------------------------  HECTOR BR mode framing ------------------------------------------
-- Position of the graphics window on the screen.
-- XTopWindow is the start position of the graphics window on the horizontal axis,
-- YTopWindow is the start position of the graphics window on the vertical axis,
-- XBottomWindow is the end position of the graphics window on the horizontal axis,
-- YBottomWindow is the end position of the graphics window on the vertical axis.
-- NbrOfPixel x NbrOfLine are the dimensions of the graphics window.
constant XTopWindowH1     : integer := (640-(NbrOfPixelH1*HZoomH1))/2;     -- 96
constant YTopWindowH1     : integer := (480-(NbrOfLineH1*VZoomH1))/2;      -- 47
constant XBottomWindowH1  : integer := HZoomH1*NbrOfPixelH1+XTopWindowH1;  -- 544
constant YBottomWindowH1  : integer := VZoomH1*NbrOfLineH1+YTopWindowH1;   -- 432

---------------------------  HECTOR HR mode framing ------------------------------------------
-- Position of the graphics window on the screen.
-- XTopWindow is the start position of the graphics window on the horizontal axis,
-- YTopWindow is the start position of the graphics window on the vertical axis,
-- XBottomWindow is the end position of the graphics window on the horizontal axis,
-- YBottomWindow is the end position of the graphics window on the vertical axis.
-- NbrOfPixel x NbrOfLine are the dimensions of the graphics window.
constant XTopWindowH2     : integer := (640-(NbrOfPixelH2*HZoomH2))/2;     -- 80
constant YTopWindowH2     : integer := (480-(NbrOfLineH2*VZoomH2))/2;      -- 16
constant XBottomWindowH2  : integer := HZoomH2*NbrOfPixelH2+XTopWindowH2;  -- 560
constant YBottomWindowH2  : integer := VZoomH2*NbrOfLineH2+YTopWindowH2;   -- 464

-- Size of the screen border.
-- The screen border surrounds the graphics window of the current mode
-- (see the Border signal) with a fixed size of 5 pixels:
--   BR             : 91..548 x 42..436
--   HR, 80 columns : 75..564 x 11..468
constant BorderSize : integer := 5;

constant h_Count_Max : integer :=799;
constant v_Count_Max : integer :=524;

-- Timing constants for the synchronization signals
-- Resolution 640*480, 60Hz refresh rate, 25Mhz pixel clock
--
-- Horizontal synchronization signals
--
--  _______________________________________________                      _______________
-- |                                               |____________________|
--                  H_VIDEO         H_FRONT_PORCH     H_HORIZ_SYNC        H_BACK_PORCH
--
constant H_FRONT_PORCH : integer := 16;
constant H_HORIZ_SYNC  : integer := H_FRONT_PORCH + 96;
constant H_BACK_PORCH  : integer := H_HORIZ_SYNC + 48;
constant H_INCREMENT   : integer := 698;
constant H_VIDEO       : integer := 640;
--
-- Vertical synchronization signals
--
--  _______________________________________________                      _______________
-- |                                               |____________________|
--                  V_VIDEO         V_FRONT_PORCH     V_VERT_SYNC         V_BACK_PORCH
--
constant V_FRONT_PORCH : integer := 10;
constant V_VERT_SYNC   : integer := V_FRONT_PORCH + 2;
constant V_BACK_PORCH  : integer := V_VERT_SYNC + 33;
constant V_VIDEO       : integer := 480;

-- Border color, black by default.
constant Green_Border : std_logic := INACTIF;
constant Blue_Border  : std_logic := INACTIF;
constant Red_Border   : std_logic := INACTIF;

-- Processing constant
constant MaxPixelCnt80  : integer :=7; -- there are 8 pixels per byte in 80-column mode
constant MaxPixelCntStd : integer :=3; -- there are 4 pixels per byte in BR/HR mode

-- Internal clock
signal Vga_Clock  : std_logic;
-- Horizontal video enable signal
signal h_Video_On : std_logic;
-- Vertical video enable signal
signal v_Video_On : std_logic;
-- Display enable signal
signal Display_On : std_logic; 
-- Pixel counter
signal PixelCnt : integer range 0 to 7;
-- Horizontal counter
signal h_Count : integer range 0 to 799;
-- Vertical counter
signal v_Count : integer range 0 to 524;

-- Internal addressing signal for the external RAM
signal Int_RamAddr : std_logic_vector(13 downto 0);
-- RAM address adjustment to point to the next address.
signal Increment   : std_logic_vector(13 downto 0);
-- RAM address adjustment to point to the start of the current line being processed.
-- Beginning Of Line
signal BofLine     : std_logic_vector(13 downto 0);

-- Delayed VRAM data
signal QVideo_n_1 : std_logic_vector(7 downto 0); -- (n-1)
signal QVideo_n_2 : std_logic_vector(7 downto 0); -- (n-2)

-- Color A/B data
signal ColourA : std_logic_vector(5 downto 0):="000000";
signal ColourB : std_logic_vector(6 downto 0):="0000000";

-- Pixel display enable
signal LimitDisplay : std_logic;
signal Border       : std_logic;

-- Half-tone signal
signal Half_Light   : std_logic; 

-- Pixel zoom counter
signal ZoomPixelCnt : integer range 0 to HZoomH1-1;
signal ZoomLineCnt  : integer range 0 to VZoomH1-1;

-- Horizontal and vertical zoom
signal Hzoom : integer;
signal Vzoom : integer;

-- Graphics window framing
signal XTopWindow     : integer; 
signal YTopWindow     : integer;
signal XBottomWindow  : integer; 
signal YBottomWindow  : integer;

-- Pair
signal PxStd  : std_logic_vector(1 downto 0); -- Px pair for BR/HR mode
signal PxMx80 : std_logic_vector(1 downto 0); -- Px pair for 80-column mode
signal Px     : std_logic_vector(1 downto 0);

-- MaxPixelCnt counter
signal MaxPixelCnt : integer range 0 to 7;

-- Pixel signals
signal Red_Pixel   : std_logic;
signal Green_Pixel : std_logic;
signal Blue_Pixel  : std_logic;

-- RED color definition alias
Alias Red0 : std_logic is ColourA(0); -- (PxA,PxB) = "00" --> D0_1000h
Alias Red1 : std_logic is ColourA(3); -- (PxA,PxB) = "01" --> D3_1000h
Alias Red2 : std_logic is ColourB(0); -- (PxA,PxB) = "10" --> D0_1800h
Alias Red3 : std_logic is ColourB(3); -- (PxA,PxB) = "11" --> D3_1800h

-- GREEN color definition alias
Alias Green0 : std_logic is ColourA(1); -- (PxA,PxB) = "00" --> D1_1000h
Alias Green1 : std_logic is ColourA(4); -- (PxA,PxB) = "01" --> D4_1000h
Alias Green2 : std_logic is ColourB(1); -- (PxA,PxB) = "10" --> D1_1800h
Alias Green3 : std_logic is ColourB(4); -- (PxA,PxB) = "11" --> D4_1800h

-- BLUE color definition alias
Alias Blue0 : std_logic is ColourA(2); -- (PxA,PxB) = "00" --> D2_1000h
Alias Blue1 : std_logic is ColourA(5); -- (PxA,PxB) = "01" --> D5_1000h
Alias Blue2 : std_logic is ColourB(2); -- (PxA,PxB) = "10" --> D2_1800h
Alias Blue3 : std_logic is ColourB(5); -- (PxA,PxB) = "11" --> D5_1800h

-- Half-tone definition alias
Alias D6_1800h : std_logic is ColourB(6); -- (PxA,PxB) = "01"
 
begin
-- Input clock divided by 2
process(Clk, Rst)
begin
  if (Rst=ACTIF) then
    Vga_Clock <= INACTIF; 
  elsif (Rising_edge(Clk)) then
    Vga_Clock <= not Vga_Clock ;
  end if;
end process;
 
-- Horizontal and vertical line counter management
process(Vga_Clock, Rst)
begin
  if (Rst=ACTIF) then
    h_Count <= h_Count_Max;
    v_Count <= 0;
  -- Wait for the rising edge of the VGA clock
  elsif Rising_edge(Vga_Clock) then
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

-- Color data latch
process(Clk, REG_COLOURA, REG_COLOURB)
begin
  if rising_edge(Clk) then
    -- Data A latch
    if (REG_COLOURA=ACTIF) then
      ColourA <= DI(5 downto 0);
    end if; 
    -- Data B latch
    if (REG_COLOURB=ACTIF) then
      ColourB <= DI;
    end if; 
  end if;
end process;

-------------------------------------------------------------------------------------------
--
--
------------------------------------------------------------------------------------------
process(Vga_Clock, Rst, h_Count, v_Count, LimitDisplay, PixelCnt, ZoomPixelCnt, Hzoom, 
        Vzoom, ZoomLineCnt, MaxPixelCnt)
begin
  -- Pixel counter initialization
  -- Constant values (BR mode): an asynchronous reset to values depending on
  -- Resolution made Vivado build latches. The counters are reloaded for the
  -- current mode at the end of each frame (h_Count=H_INCREMENT, v_Count=v_Count_Max).
  if (Rst=ACTIF) then
    ZoomPixelCnt <= HZoomH1-1;
    ZoomLineCnt  <= VZoomH1-1;
    PixelCnt     <= MaxPixelCntStd;
	-- External RAM address set to 0.
    Int_RamAddr  <= (others=>'0');
 
  -- Wait for the rising edge of the VGA clock
  elsif Rising_edge(Vga_Clock) then
	-- When LimitDisplay is ACTIVE, the controller is within
	-- the active display area.
	if (LimitDisplay=ACTIF) then
	  -- Decrement the pixel zoom counter
	  ZoomPixelCnt <= ZoomPixelCnt - 1; 
	  -- Update of the pixel to be processed
	  if (ZoomPixelCnt=0) then
	    -- Reload the zoom value
	    ZoomPixelCnt <= HZoom-1;
	    -- Serialization of the data is complete, start again
        -- for data n+1.
	    if (PixelCnt=0) then
	      PixelCnt <= MaxPixelCnt;
	    -- Decrement the serialization counter.
	    else
	      PixelCnt <= PixelCnt - 1;  
        end if;
      end if;
     
	  -- Increment the video RAM address at the second-to-last bit,
      -- in order to anticipate the one-cycle delay of the data
      -- update.
      if (Resolution=MX80) then -- 80-column mode
        if (ZoomPixelCnt=0) and (PixelCnt=1) then
          Int_RamAddr <= Int_RamAddr + 1;
        end if; 
      -- BR and HR
      else
        if (ZoomPixelCnt=1) and (PixelCnt=0) then
          Int_RamAddr <= Int_RamAddr + 1;
        end if;
      end if;
      
	-- Update of the various variables when outside
	-- the display area.
	else
      -- Counters are reset at each beam return.
      if (h_Count=H_INCREMENT) and (v_Count=v_Count_Max) then
        ZoomPixelCnt <= HZoom-1;
        ZoomLineCnt  <= VZoom-1;
        PixelCnt     <= MaxPixelCnt;
        Int_RamAddr  <= (others=>'0');
      -- Check of the physical screen limits.
	  elsif (h_Count=h_Count_Max-1) and (v_Count>YTopWindow) and (v_Count<YBottomWindow) then  
		-- Decrement the line zoom counter
        ZoomLineCnt <= ZoomLineCnt-1;
        if (ZoomLineCnt=0) then
          ZoomLineCnt <= VZoom-1;
          -- Since a line consists of 28 useful bytes out of 32 (BR),
          -- or 60 out of 64 (HR, 80 columns), the 4 extra bytes must
          -- be skipped in order to point correctly to the data of
          -- the next line.
          Int_RamAddr <= Int_RamAddr + Increment; -- Int_RamAddr + Increment
        -- Update of the data for the next line
        else
          -- Limit reached, VRAM address reset
          -- (never true here: this branch requires v_Count>YTopWindow)
          if (v_Count=YTopWindow) then
            Int_RamAddr <= (others=>'0');
          -- Subtract BofLine (28 in BR, 60 in HR/80 columns) from the
          -- address in order to point back to the start of the line
          -- data, which makes the vertical zoom possible.
          else         
            if (Int_RamAddr>BofLine) then -- Int_RamAddr > BofLine
              Int_RamAddr <= Int_RamAddr - BofLine; -- Int_RamAddr-BofLine
            -- Limit reached, VRAM address reset
            else
              Int_RamAddr <= (others=>'0');
            end if;
          end if;
        end if;
      end if;
    end if;
    -- Video data stored in the process.
    -- This provides the data at the right time for
    -- its processing.
    QVideo_n_1 <= QVideo;
  end if;   
end process;

---------------------------------------------------------
-- Signal adaptation according to the resolution       --
---------------------------------------------------------
process(Resolution)
begin
  -- Adjustment for the low resolution (BR)
  -- HECTOR I
  if (Resolution=LowResolution) then
    Hzoom         <= HZoomH1;         -- Horizontal zoom
    VZoom         <= VZoomH1;         -- Vertical zoom
    Increment     <= IncrementH1;     -- Next address adjustment
    BofLine       <= BofLineH1;       -- Line start address adjustment
    XTopWindow    <= XTopWindowH1;    -- X start position of the graphics window
    YTopWindow    <= YTopWindowH1;    -- Y start position of the graphics window
    XBottomWindow <= XBottomWindowH1; -- X end position of the graphics window
    YBottomWindow <= YBottomWindowH1; -- Y end position of the graphics window
    MaxPixelCnt   <= MaxPixelCntStd;  -- there are 4 pixels per byte in BR/HR mode
  -- HECTOR HR+/HRX/MX40/MX80 resolution
  else
    -- 80-column mode
    if (Resolution=MX80) then
      MaxPixelCnt <= MaxPixelCnt80;   -- there are 8 pixels per byte in 80-column mode
      Hzoom       <= MX80HZoom;       -- Horizontal zoom
    -- BR/HR
    else
      MaxPixelCnt <= MaxPixelCntStd;  -- there are 4 pixels per byte in BR/HR mode
      Hzoom       <= HZoomH2;         -- Horizontal zoom
    end if;
    VZoom         <= VZoomH2;         -- Vertical zoom
    Increment     <= IncrementH2;     -- Next address adjustment
    BofLine       <= BofLineH2;       -- Line start address adjustment
    XTopWindow    <= XTopWindowH2;    -- X start position of the graphics window
    YTopWindow    <= YTopWindowH2;    -- Y start position of the graphics window
    XBottomWindow <= XBottomWindowH2; -- X end position of the graphics window
    YBottomWindow <= YBottomWindowH2; -- Y end position of the graphics window
  end if;
end process;
          
-- RAM addressing with bus width adaptation
RamAddr <= Int_RamAddr; 

-- Plain renaming, no additional delay: QVideo_n_2 is QVideo_n_1
QVideo_n_2 <= QVideo_n_1;

-- Horizontal synchronization signals
h_Video_On <= ACTIF when(h_Count<H_VIDEO) else 
              INACTIF;
              
HSYNC_n  <= INACTIF when(h_Count>=H_VIDEO+H_FRONT_PORCH and h_Count<H_VIDEO+H_HORIZ_SYNC) else 
            ACTIF;

-- Vertical synchronization signals
v_Video_On <= ACTIF when(v_Count<V_VIDEO) else 
              INACTIF;
              
VSYNC_n  <= INACTIF when(v_Count>=V_VIDEO+V_FRONT_PORCH and v_Count<V_VIDEO+V_VERT_SYNC) else 
            ACTIF;

-- If h_Video_On and v_Video_On are ACTIVE, the
-- display is available
Display_On <= h_Video_On and v_Video_On;

-- Position the display window on the screen.
LimitDisplay <= ACTIF when (h_Count>=XTopWindow  and h_Count<XBottomWindow and 
                            v_Count>=YTopWindow and v_Count<YBottomWindow) else 
                INACTIF;
                            
-- Position the screen border.
-- The border follows the window of the current mode.
Border <= ACTIF when (h_Count>=XTopWindow-BorderSize and h_Count<XBottomWindow+BorderSize and
                      v_Count>=YTopWindow-BorderSize and v_Count<YBottomWindow+BorderSize and
                      LimitDisplay=INACTIF) else
          INACTIF;

-- Implementation of the first 74LS153 for the (PxA,PxB) pairs
-- Processing of the current bit color, indexed through the
-- Px pair according to the VIDEORAM data
-- Px=(PxA,PxB)
-- BR/HR mode
PxStd <= QVideo_n_2(1 downto 0) when (PixelCnt=3) else
         QVideo_n_2(3 downto 2) when (PixelCnt=2) else
         QVideo_n_2(5 downto 4) when (PixelCnt=1) else
         QVideo_n_2(7 downto 6);

-- 80-column mode
-- In this mode only the COLOR_A register (0x1000h) is used for the color encoding
-- Bits 0,1,2 encode the color of an unlit pixel,
-- Bits 3,4,5 encode the color of a lit pixel.
PxMx80 <= QVideo_n_2(7-PixelCnt)&'0';

-- Mode switch between BR/HR and 80 columns
Px <= PxMx80 when(Resolution=MX80) else 
      PxStd;    

-- Implementation of the two 74LS153 for the RGB color and half-tone generation.
-- Multiplexing of the green pixel according to (PxA,PxB)
Green_Pixel <= Green0 when(Px="00") else
               Green1 when(Px="10") else
               Green2 when(Px="01") else
               Green3;                   

-- Multiplexing of the blue pixel according to (PxA,PxB)
Blue_Pixel <= Blue0 when(Px="00") else
              Blue1 when(Px="10") else
              Blue2 when(Px="01") else
              Blue3;
              
-- Multiplexing of the red pixel according to (PxA,PxB)
Red_Pixel <= Red0 when(Px="00") else
             Red1 when(Px="10") else
             Red2 when(Px="01") else
             Red3;
 
 --Half_Light <= Vga_Clock when(EnaHalfLight=ACTIF) else ACTIF;                     
-- When the Border signal is ACTIVE, the graphics window border is displayed,
-- black by default.
-- When the LimitDisplay signal is ACTIVE, the useful pixels are displayed.
-- Otherwise the non-useful area is displayed, yellow by default.
-- The half-tone is not applied here but by Basys3Converter, from the
-- HalfTone output below.
GREEN <= Green_Border when (Border=ACTIF) else 
         Green_Pixel  when (LimitDisplay=ACTIF) else
         Display_On;

BLUE  <= Blue_Border when (Border=ACTIF) else 
         Blue_Pixel  when (LimitDisplay=ACTIF) else
         INACTIF;
		  
RED   <= Red_Border when (Border=ACTIF) else  
         Red_Pixel  when (LimitDisplay=ACTIF) else
         Display_On;

-- Half-tone signal
-- As in the color table above, bit 6 of register B only applies to the
-- (PxA,PxB)="01" pixels (Px="10", color A bits 3..5) of the useful window;
-- the border and the yellow area always stay at full level.
-- In 80-column mode Px="10" is a lit pixel.
HalfTone <= D6_1800h when (LimitDisplay=ACTIF and Px="10") else
            INACTIF;

end Behavioral;
