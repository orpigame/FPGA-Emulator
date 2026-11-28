----------------------------------------------------------------------------------
-- Author: Denis Laurens  
-- 
-- Create Date:    09:37:14 05/23/2025 
-- Design Name: 
-- Module Name:    VGA_SYNC - Behavioral 
-- Project Name: 
-- Target Devices: XC7A35T
-- Tool versions: 
-- Description: 
--
-- Dependencies: 
--
-- Revision: 
-- Revision 0.01 - File Created
-- Revision 0.02 - 28/11/2026 : FRAMEFLAG set at the end of the active display
--                 (line 192) instead of a free-running 20ms/16ms counter;
--                 50Hz rate kept by skipping one frame out of six
-- Revision 0.03 - 28/11/2026 : PrepLine0 output, three VGA lines before the
--                 first display line, to start computing line 0 late
-- Additional Comments: 
--
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.TMS9928A_CONSTANT.all; 

entity VGA_SYNC is
      Port ( Rst            : in std_logic;
             Clk            : in std_logic;
             Rst_Interrupt  : in std_logic;
             IE             : in std_logic;
             ForceInterrupt : in std_logic;
             M1             : in std_logic;
             h_sync_n       : out std_logic;
             V_sync_n       : out std_logic;
             BorderOn       : out std_logic;
             BackDropOn     : out std_logic;
             DisplayOn      : out std_logic;
             Int_n          : out std_logic;
             FRAMEFLAG      : out std_logic;
             VLineBackdrop  : out std_logic;
             PrepLine0      : out std_logic
           );
end VGA_SYNC;

architecture Behavioral of VGA_SYNC is

-- Compteur horizontal
signal h_Count                : integer range 0 to 799;
-- Compteur vertical
signal v_Count                : integer range 0 to 524;

-- Frame counter for the 50Hz interrupt rate (one frame out of six skipped)
signal FrameSkipCnt           : integer range 0 to 5;

-- horizontal display
signal hPixelOn               : std_logic; 
signal hPixelOff              : std_logic; 
signal LeftBackDrop           : std_logic; 
signal LeftDisplay            : std_logic; 
signal RightBackDrop          : std_logic; 
signal RightBorder            : std_logic; 
signal hBorder                : std_logic; 
signal hBackDrop              : std_logic; 
signal hDisplay               : std_logic; 

-- vertical display
signal vPixelOn               : std_logic; 
signal vPixelOff              : std_logic; 
signal pixelon                : std_logic;
signal UpBackDrop             : std_logic; 
signal UpDisplay              : std_logic; 
signal DownBackDrop           : std_logic; 
signal DownBorder             : std_logic; 
signal vBorder                : std_logic; 
signal vBackDrop              : std_logic; 
signal vDisplay               : std_logic;

signal EnableFrameFlag        : std_logic;
signal Top_Hsync              : std_logic;

signal ChgtInterruptTiming    : std_logic;
signal CntOverflow            : std_logic;
signal int_FRAMEFLAG          : std_logic;

signal LeftOffset             : integer range 0 to 12;
signal RightOffset            : integer range 0 to 20;
signal CntHorLine             : integer range 0 to 31;

begin

-----------------------------------------------------------
-- Horizontal and vertical line counter management       --
-----------------------------------------------------------
process(Rst, Clk)
begin
  if (Rst=ACTIF) then
     Top_Hsync <= INACTIF;
    h_Count    <= h_Count_Max;
    v_Count    <= 0;
  -- On attend le front montant de l'horloge VGA  
  elsif (Rising_edge(Clk)) then
    -- Incrementation du compteur h_Count
	 if (h_Count=h_Count_Max) then
	   Top_Hsync <= ACTIF;
	   h_Count   <= 0;
	 else
	   Top_Hsync <= INACTIF;
	   h_Count   <= h_Count + 1;
	 end if;
    -- Incrementation du compteur v_Count
	if (h_Count=H_INCREMENT) then
	  if (V_Count=V_Count_Max) then
	    v_Count <= 0;
	  else  
	    v_Count <= v_Count + 1;
	  end if;
	end if;
  end if; 
end process;

--------------------------------------------------
-- FRAMEFLAG interrupt management               --
-- As on the original chip, the flag is set at  --
-- the end of the last active line (line 192),  --
-- so the CPU updates VRAM while nothing is     --
-- being drawn.                                 --
-- 60Hz (ChgtInterruptTiming set): every frame. --
-- 50Hz (default): 5 frames out of 6, which     --
-- keeps the former 20ms average on a 60Hz VGA  --
-- display.                                     --
--------------------------------------------------
process(Rst, Clk, Top_Hsync, v_Count)
begin
  if (Rst=ACTIF) then
  	EnableFrameFlag <= INACTIF;
    FrameSkipCnt    <= 0;
  -- On attend le front montant de l'horloge VGA
  elsif (Rising_edge(Clk)) then
    -- First VGA line after the active display area
    if(Top_Hsync=ACTIF and v_Count=DownPixDisplay+1) then
      -- Frame counter 0..5
      if(FrameSkipCnt=5) then
        FrameSkipCnt <= 0;
      else
        FrameSkipCnt <= FrameSkipCnt + 1;
      end if;
      -- 50Hz: no interrupt on the sixth frame
      if(ChgtInterruptTiming=ACTIF or FrameSkipCnt/=5) then
        EnableFrameFlag <= ACTIF;
      end if;
	--
	else
	  EnableFrameFlag <= INACTIF;
	end if;
  end if;
end process;

-----------------------------------------------
--    Interrupt and FRAMEFLAG flag manager   --
-----------------------------------------------
process(Rst, Rst_Interrupt, Clk, ForceInterrupt,
        EnableFrameFlag)
begin
  if(Rst=ACTIF or Rst_Interrupt=ACTIF) then
    int_FRAMEFLAG <= INACTIF;
  --
  elsif rising_edge(Clk) then
    -- Set FRAMEFLAG when falling edge Vsync occurs
    if(EnableFrameFlag=ACTIF) then -- or ForceInterrupt=ACTIF) then
      -- Set FRAMEFLAG interrupt
      int_FRAMEFLAG <= ACTIF;
    end if;
  end if;
end process;

-- Flag IE enable/Disable interrupt 
Int_n <= not int_FRAMEFLAG when(IE=ACTIF) else
         ACTIF;
         
 
----------------------------------------------------
-- This process counts tne numner of horizontal   --
-- during interruption. If counter reach value 31 --
-- the interrupt delay is modified.               --
----------------------------------------------------
process(Rst, Clk, int_FRAMEFLAG, Top_Hsync)
begin
  if(Rst=ACTIF) then
    CntOverflow         <= INACTIF;
    ChgtInterruptTiming <= INACTIF;
    CntHorLine          <= 0;
  --
  elsif rising_edge(Clk) then
    if(int_FRAMEFLAG=ACTIF) then 
      --
      if(Top_Hsync=ACTIF) then
        --
        if(CntHorLine=31) then
          CntOverflow <= ACTIF;   
        --
        else
          CntOverflow <= INACTIF;
          CntHorLine  <= CntHorLine + 1;
        end if;
      end if;
    --
    else
      ChgtInterruptTiming <= CntOverflow; 
      CntHorLine          <= 0;      
    end if;
  end if;
end process;        

--        
FRAMEFLAG <= int_FRAMEFLAG;
  
-- Left backdrop offset for test mode               
LeftOffset <= 12 when(M1=ACTIF) else
              0; 
 
-- Right backdrop offset for test mode               
RightOffset <= 20 when(M1=ACTIF) else
               0; 

-- Horizontal display  management 
-- Pixel lights up, start of X border display
-- Pixel on at beginning of border 
hPixelOn  <= ACTIF when(h_Count>=FirstPixLeftBorder) else
             INACTIF;
--               
LeftBackDrop <= ACTIF when(h_Count>LastPixLeftBorder) else
                INACTIF;        
--                
LeftDisplay <= ACTIF when(h_Count>LastPixLeftBack+LeftOffset) else
               INACTIF;        
--           
RightBackDrop <= ACTIF when(h_Count>RightPixDisplay-RightOffset) else
                 INACTIF;
--             
RightBorder <= ACTIF when(h_Count>LastPixRightBack) else
               INACTIF;

-- Pixel off, end of X border display              
hPixelOff <= ACTIF when(h_Count>LastPixRightBorder) else
             INACTIF;

-- Affichage du Border en X               
hBorder   <= INACTIF when(hPixelOff=ACTIF) else 
             ACTIF   when(RightBorder=ACTIF) else
             ACTIF   when(hPixelOn=ACTIF and  LeftBackDrop=INACTIF) else
             INACTIF;   

-- Displaying the Border in X              
hBackDrop <= INACTIF when(RightBorder=ACTIF) else
             ACTIF   when(LeftBackDrop=ACTIF and LeftDisplay=INACTIF) else 
             ACTIF   when(RightBackDrop=ACTIF) else
             INACTIF;

-- Display of the Display in X            
hDisplay  <= ACTIF when(LeftDisplay=ACTIF and RightBackDrop=INACTIF) else 
             INACTIF;
             

-- Vertical display management 
-- Pixel lit, start of display of the border in y
vPixelOn  <= ACTIF when(v_Count>=FirstPixUpBorder) else
             INACTIF;
--               
UpBackDrop <= ACTIF when(v_Count>LastPixUpBorder) else
              INACTIF;        
--                
UpDisplay <= ACTIF when(v_Count>LastPixUpBack) else
             INACTIF;        
--           
DownBackDrop <= ACTIF when(v_Count>DownPixDisplay) else
                INACTIF;
--             
DownBorder <= ACTIF when(v_Count>LastPixDownBack) else
              INACTIF;

-- Pixel off end of display of the border in y            
vPixelOff <= ACTIF when(v_Count>LastPixDownBorder) else
             INACTIF;

-- Displaying the Border in y              
vBorder   <= INACTIF when(vPixelOff=ACTIF) else 
             ACTIF   when(DownBorder=ACTIF) else
             ACTIF   when(vPixelOn=ACTIF and UpBackDrop=INACTIF) else
             INACTIF;   

-- Displaying the Backdrop in y             
vBackDrop <= INACTIF when(DownBorder=ACTIF) else
             ACTIF   when(UpBackDrop=ACTIF and UpDisplay=INACTIF) else 
             ACTIF   when(DownBackDrop=ACTIF) else
             INACTIF;

-- Display of the Display in y               
vDisplay  <= ACTIF when(UpDisplay=ACTIF and DownBackDrop=INACTIF) else 
             INACTIF;

-- Active pixel
PixelOn <= hPixelOn xor hPixelOff;

-- Validation of the border display based on the vBorder and hBorder signals
BorderOn   <= INACTIF when(VPixelOff=ACTIF) else 
              ACTIF when(vBorder=ACTIF and PixelOn=ACTIF) else 
              ACTIF when(VPixelOn=ACTIF and hBorder=ACTIF) else
              INACTIF;

--- Validation of the BackDrop display based on the BackDrop and hBackDrop signals           
BackDropOn <= INACTIF when(VPixelOff=ACTIF) else  
              ACTIF when(vBackDrop=ACTIF and hPixelOff=INACTIF and LeftBackDrop=ACTIF and RightBorder=INACTIF) else  
              ACTIF when(VPixelOn=ACTIF and hBackDrop=ACTIF and vBorder=INACTIF) else
              INACTIF; 
 
-- Validation of the Display display based on vDisplay and hDisplay signals           
DisplayOn  <= INACTIF when(VPixelOff=ACTIF) else 
              ACTIF when(VPixelOn=ACTIF and hDisplay=ACTIF and vBorder=INACTIF and vBackDrop=INACTIF) else
              INACTIF;
              
-- VLineBackdrop
VLineBackdrop <= ACTIF when((UpBackDrop=ACTIF and UpDisplay=INACTIF) or (DownBackDrop=ACTIF and DownBorder=INACTIF)) else
                 INACTIF;


-- Start of the computation of line 0, three VGA lines before the display.
-- As on the original chip, the CPU keeps the whole vertical blanking
-- (about 4.4 ms after the interrupt) to update VRAM before line 0 is read.
PrepLine0 <= ACTIF when(v_Count=UpPixDisplay-3) else
             INACTIF;

-- Vertical sync signal           
h_sync_n <= INACTIF when(h_Count>=H_VIDEO+H_FRONT_PORCH and h_Count<H_VIDEO+H_HORIZ_SYNC) else 
            ACTIF;
              

-- Horizontal synchronization signal                   
V_sync_n <= INACTIF when(v_Count>=V_VIDEO+V_FRONT_PORCH and v_Count<V_VIDEO+V_HORIZ_SYNC) else
              ACTIF;

end Behavioral;

