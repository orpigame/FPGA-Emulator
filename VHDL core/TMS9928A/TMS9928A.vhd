----------------------------------------------------------------------------------------
-- Author: Denis Laurens  
-- 
-- Create Date:    09:37:14 05/23/2025 
-- Design Name: 
-- Module Name:    TMS9928A - Behavioral 
-- Project Name: 
-- Target Devices: XC7A35T
-- Tool versions: 
-- Description: 
--
-- Dependencies: 
--
-- Revision: 
-- Revision 0.01 - File Created
-- Revision 0.02 - 28/11/2026 : sprite pattern row computed on every line as
--                 (line - 1 - Y) mod 256 (halved when magnified), replacing the
--                 per-sprite vertical counters (VCounter/PixSize)
-- Revision 0.03 - 28/11/2026 : 5S flag set only when a fifth sprite is found,
--                 with its number, held until the status is read; sprite shift
--                 registers filled with zeros (no false coincidence); transparent
--                 sprites count for the coincidence flag
-- Revision 0.04 - 28/11/2026 : pattern/text colour 0 (transparent) displays the
--                 backdrop colour (R7 low nibble) instead of black
-- Revision 0.05 - 28/11/2026 : early clock sprite cut by the left border:
--                 32-X hidden pixels (no more one-pixel shift to the right,
--                 8x8 magnified sprites no longer truncated)
-- Revision 0.06 - 28/11/2026 : undocumented modes decoded as on the original
--                 chip (M1+M3 text with Graphic II patterns, M2+M3 multicolor
--                 with Graphic II patterns, M1+M2 bogus); screen third taken
--                 from the line number; name table no longer masked
-- Revision 0.07 - 28/11/2026 : CPU interface as on the original chip: register
--                 number in bits 2..0 (bits 6..3 ignored), low address byte
--                 loaded by the first control write, read-ahead buffer (data
--                 reads return the byte read in advance, a data write fills
--                 it); TMS9928A palette in TMS9928A_CONSTANT
-- Revision 0.08 - 28/11/2026 : line 0 computed three VGA lines before the
--                 display (PrepLine0) instead of at the top backdrop: the CPU
--                 keeps about 4.4 ms of blanking after the interrupt
-- Additional Comments:
--
-- Supported mode are (TI numbering: mode 1 = text, mode 2 = Graphic II,
-- mode 3 = multicolor) :
-- Mode 0    --> Graphic I                        (M3 M2 M1 = 000)
-- Mode 1    --> Text                             (001)
-- Mode 2    --> Graphic II                       (100)
-- Mode 3    --> Multicolor                       (010)
-- Mode 1+2  --> Text with Graphic II patterns    (101)
-- Mode 2+3  --> Multicolor with Graphic II patterns (110)
-- Mode 1+3  --> Bogus                            (011)
-- Mode 1+2+3--> Bogus                            (111)
--
-- Input/Ouput are standard format MSB-LSB
-- Input clock must be 50Mhz to have VGA 640x480 resolution. It's possible to change it
-- from the VGA module in order to get higher resolution.
----------------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.TMS9928A_CONSTANT.all; 

library UNISIM;
use UNISIM.Vcomponents.ALL;

entity TMS9928A is
      Port ( Rst      : in std_logic;
             Clk      : in std_logic;
             Mode     : in std_logic;
             CSW_n    : in std_logic;
             CSR_n    : in std_logic;
             QIn      : in std_logic_vector(7 downto 0);
             Int_n    : out std_logic;
             HS       : out std_logic;
             VS       : out std_logic;
             R        : out std_logic_vector(3 downto 0);
             G        : out std_logic_vector(3 downto 0);
             B        : out std_logic_vector(3 downto 0);                
             QOut     : out std_logic_vector(7 downto 0)
           );
end TMS9928A;

architecture Behavioral of TMS9928A is

-- State list 
type Liste_etat_MAE_A is  (INIT_SIGNALS,
                           ANALYZE_ATTRIBUTE_TABLE_A, ANALYZE_ATTRIBUTE_TABLE_B,
                           ANALYZE_ATTRIBUTE_TABLE_C, SPRITE_FOUND,
                           SPRITE_PROCESSING_A, SPRITE_PROCESSING_B, SPRITE_PROCESSING_C,
                           SPRITE_PROCESSING_D, SPRITE_PROCESSING_E, SPRITE_PROCESSING_F, 
                           SPRITE_PROCESSING_G,
                           SPRITE_16X16_A, SPRITE_16X16_B, SPRITE_16X16_C, SPRITE_16X16_D,
                           EARLY_CLOCK_CHECKING, ADJUST_POSITION_A, ADJUST_POSITION_B, 
                           SPRITE_DEMUXING, FINAL_SPRITE_PROCESSING, SET_BUSY_A, SET_BUSY_B
                          );  
                          
signal MAE_A : Liste_etat_MAE_A :=ANALYZE_ATTRIBUTE_TABLE_A;  

-- State list  
type Liste_etat_MAE_B is  (IDLE, WAIT_END_ATTRIBUTE, INCREMENT_HORIZONTAL_COUNTER,
                           INDEX_NAME_TABLE, 
                           SWITCH_GRAPHIC_PATTERN, PATTERN_MULTICOLOR, 
                           PATTERN_GRAPHICII, PATTERN_OTHERS, 
                           SWITCH_COLOR_PATTERN, COLOR_GRAPHICII, COLOR_OTHERS,
                           READ_COLOR_TABLE, CHECKING_SPRITE_POSITION, WRITE_COLOR_TO_VRAM_A, 
                           WRITE_COLOR_TO_VRAM_B, TOGGLE_PIXEL_VRAM, WAIT_HORIZONTAL_SYNC
                          );  
                          
signal MAE_B : Liste_etat_MAE_B :=IDLE; 

-- Left sprite pixel position 
type LHSprite_Table is array(3 downto 0) of std_logic_vector(7 downto 0);
signal LHSpritePos : LHSprite_Table;

-- Right sprite pixel position 
type RHSprite_Table is array(3 downto 0) of std_logic_vector(7 downto 0);
signal RHSpritePos : RHSprite_Table;

-- Sprite buffer
type Buff_Table is array(3 downto 0) of std_logic_vector(15 downto 0);
signal Buff : Buff_Table;

-- Sprite avaliable for displaying
type AvSpriteTbl_Table is array(3 downto 0) of std_logic;
signal AvSpriteTbl : AvSpriteTbl_Table;

-- Doubled pixel 
type PixelDoubled_Table is array(3 downto 0) of std_logic;
signal PixelDoubled : PixelDoubled_Table;

-- Horloge interne
signal Clk25Mhz               : std_logic;
signal Clk12Mhz               : std_logic; -- 12.5Mhz

-- DPRAM signals
signal WEA                    : std_logic_vector(0 downto 0);
signal WEB                    : std_logic_vector(0 downto 0);
signal DOA                    : std_logic_vector(7 downto 0);
signal DOB                    : std_logic_vector(7 downto 0);
signal DIA                    : std_logic_vector(7 downto 0);
signal DIB                    : std_logic_vector(7 downto 0);
signal ADDRA                  : std_logic_vector(13 downto 0);
signal ADDRB                  : std_logic_vector(13 downto 0);
signal ADDRB_A                : std_logic_vector(13 downto 0);
signal ADDRB_B                : std_logic_vector(13 downto 0);

-- VRAM pixel line
signal RDCLK                  : std_logic;
signal WRCLK                  : std_logic;
signal WE                     : std_logic_vector(0 downto 0);
signal DO                     : std_logic_vector(3 downto 0);
signal DI                     : std_logic_vector(3 downto 0);
signal RDADDR                 : std_logic_vector(11 downto 0);
signal WRADDR                 : std_logic_vector(11 downto 0);

-- Display ON-OFF
signal BorderOn               : std_logic;
signal BackDropOn             : std_logic;
signal DisplayOn              : std_logic;
signal VLineBackdrop          : std_logic;
signal PrepLine0              : std_logic;
signal Fm_PrepLine0           : std_logic;
signal Sr_PrepLine0           : std_logic_vector(1 downto 0);

--
signal AvailableSprite        : std_logic;
signal Sp0ToggleHSPRMAG       : std_logic;
signal Sp1ToggleHSPRMAG       : std_logic;
signal Sp2ToggleHSPRMAG       : std_logic;
signal Sp3ToggleHSPRMAG       : std_logic;
signal Sprite0InProgress      : std_logic;
signal Sprite1InProgress      : std_logic;
signal Sprite2InProgress      : std_logic;
signal Sprite3InProgress      : std_logic;
signal LoadValueSprite0       : std_logic;
signal LoadValueSprite1       : std_logic;
signal LoadValueSprite2       : std_logic;
signal LoadValueSprite3       : std_logic;
signal Sr_Top_VRAM            : std_logic;
signal ForceInterrupt         : std_logic;
signal F5THSPR_Occured        : std_logic;
signal ScanDone               : std_logic;
signal FourSpritesFound       : std_logic;
signal ScanNumber             : std_logic_vector(4 downto 0);
signal Pixel_Proc             : std_logic;
signal S                      : std_logic;
signal Busy_A                 : std_logic;
signal Rst_A                  : std_logic;
signal Fd_Sr_CSW_n            : std_logic;
signal Fm_Sr_CSR_n            : std_logic;
signal Fd_Sr_PixelOn          : std_logic;
signal m_latch                : std_logic;
signal Clear_Register7        : std_logic;
signal VRAM_Free              : std_logic;
signal Fm_BackDrop            : std_logic;
signal Top0                   : std_logic;
signal VerticalCntReached     : std_logic;
signal Int_COINCIDENCE        : std_logic;
signal EarlyClock             : std_logic;
signal BitCntReached          : std_logic;
signal CharCntReached         : std_logic;
signal RdR7Reading            : std_logic;
signal R7IE_n                 : std_logic;
signal Sr_R7                  : std_logic_vector(1 downto 0);
signal Sr_CSW_n               : std_logic_vector(1 downto 0);
signal Sr_CSR_n               : std_logic_vector(1 downto 0);
signal Sr_PIXELON_n           : std_logic_vector(1 downto 0);
signal Sr_BackDrop            : std_logic_vector(1 downto 0);
signal m_patternmask          : std_logic_vector(1 downto 0);
signal ScreenThird            : std_logic_vector(1 downto 0);
signal ReadAhead              : std_logic_vector(7 downto 0);
signal CurrentLine            : std_logic_vector(7 downto 0);
signal GMode                  : std_logic_vector(2 downto 0);
signal LineCounter            : std_logic_vector(2 downto 0);
signal DO_Delayed             : std_logic_vector(3 downto 0);
signal Sr_Line                : std_logic_vector(3 downto 0);
signal Color_i                : std_logic_vector(3 downto 0);
signal SpriteColor0           : std_logic_vector(3 downto 0);
signal SpriteColor1           : std_logic_vector(3 downto 0);
signal SpriteColor2           : std_logic_vector(3 downto 0);
signal SpriteColor3           : std_logic_vector(3 downto 0);
signal DUMMY2_A               : std_logic_vector(3 downto 0);
signal EcShift                : std_logic_vector(3 downto 0);
signal LineCounterMC          : std_logic_vector(4 downto 0);
signal DUMMY3_A               : std_logic_vector(4 downto 0);
signal CharCounter            : std_logic_vector(5 downto 0);
signal NrfHorizontalChar      : std_logic_vector(5 downto 0);
signal m_colourmask           : std_logic_vector(6 downto 0);
signal EcSkip                 : std_logic_vector(7 downto 0);
signal MaxHorizontalPos       : std_logic_vector(7 downto 0);
signal SpriteSize             : std_logic_vector(7 downto 0);
signal HeightSize             : std_logic_vector(7 downto 0);
signal Register0              : std_logic_vector(7 downto 0);
signal Register1              : std_logic_vector(7 downto 0);
signal Register2              : std_logic_vector(7 downto 0);
signal Register3              : std_logic_vector(7 downto 0);
signal Register4              : std_logic_vector(7 downto 0);
signal Register5              : std_logic_vector(7 downto 0);
signal Register6              : std_logic_vector(7 downto 0);
signal Register7              : std_logic_vector(7 downto 0);
signal RdOnlyR7               : std_logic_vector(7 downto 0);
signal DUMMY                  : std_logic_vector(7 downto 0);
signal DUMMY1_A               : std_logic_vector(7 downto 0);
signal DUMMY1                 : std_logic_vector(7 downto 0);
signal DUMMY2                 : std_logic_vector(7 downto 0);
signal DUMMY5_A               : std_logic_vector(7 downto 0);
signal VerticalPos            : std_logic_vector(7 downto 0);
signal SpriteRow              : std_logic_vector(7 downto 0);
signal HorizontalPos          : std_logic_vector(7 downto 0);
signal AttrTabIndex           : std_logic_vector(7 downto 0);
signal NamePosition           : std_logic_vector(10 downto 0);
signal TabIndex               : std_logic_vector(10 downto 0);
signal RGB_Colors             : std_logic_vector(11 downto 0);
signal m_NameTbl              : std_logic_vector(13 downto 0);
signal m_Colour               : std_logic_vector(13 downto 0);
signal m_Pattern              : std_logic_vector(13 downto 0);
signal m_SpriteAttribute      : std_logic_vector(13 downto 0);
signal m_SpritePattern        : std_logic_vector(13 downto 0);

signal DUMMY4_A               : std_logic_vector(15 downto 0);
signal Sprite0                : std_logic_vector(15 downto 0);
signal Sprite1                : std_logic_vector(15 downto 0);
signal Sprite2                : std_logic_vector(15 downto 0);
signal Sprite3                : std_logic_vector(15 downto 0);

signal SpriteIndex            : integer range 0 to 3;
signal Prefetch               : integer range 0 to 2;
signal BitCounter             : integer range 0 to 7;
signal NumOfBit               : integer range 0 to 7;

--
alias M3                      : std_logic is Register0(1); -- M3 (Pattern Mode Bit 3)
alias EXtVid                  : std_logic is Register0(0); -- External VDP Plane Enable/Disable

alias M4_16K                  : std_logic is Register1(7); -- 4/16K Selection
alias BLKSCRN                 : std_logic is Register1(6); -- Display Blank Enable/Disable
alias IE                      : std_logic is Register1(5); -- IE (Interrupt Enable)
alias M1                      : std_logic is Register1(4); -- M1 (Pattern Mode Bits 1)
alias M2                      : std_logic is Register1(3); -- M2 (Pattern Mode Bits 2)
alias SPRSIZE                 : std_logic is Register1(1); -- Sprite Size Select
alias SPRMAG                  : std_logic is Register1(0); -- Sprite Magnify Option

alias FRAMEFLAG               : std_logic is RdOnlyR7(7); -- Interrupt Flag (F)
alias F5THSPR                 : std_logic is RdOnlyR7(6); -- Fifth Sprite Flag (5S) 
alias COINCIDENCE             : std_logic is RdOnlyR7(5); -- Coincidence Flag (C)
alias FSPRITENUMBER           : std_logic_vector(4 downto 0) is RdOnlyR7(4 downto 0); -- Fifth Sprite Number

alias NameTable               : std_logic_vector(7 downto 0) is Register2;
alias ColorTable              : std_logic_vector(7 downto 0) is Register3;
alias PatternTable            : std_logic_vector(7 downto 0) is Register4;
alias SpriteAttribute         : std_logic_vector(7 downto 0) is Register5;
alias SpritePatternTable      : std_logic_vector(7 downto 0) is Register6;
alias Color                   : std_logic_vector(7 downto 0) is Register7;
alias LSB_Color               : std_logic_vector(3 downto 0) is Register7(3 downto 0);
alias MSB_Color               : std_logic_vector(3 downto 0) is Register7(7 downto 4);

alias Regs                    : std_logic_vector(2 downto 0) is Qin(2 downto 0);  
alias ADDRA_MSB               : std_logic_vector(5 downto 0) is ADDRA(13 downto 8);  
alias ADDRA_LSB               : std_logic_vector(7 downto 0) is ADDRA(7 downto 0); 

begin

   -- VRAM 16K0 interface
   RAM_TDP : entity work.RAM_VDG
      port map (CLKA   => Clk,
                WEA    => WEA,
                DIA    => DIA,
                DOA    => DOA,
                ADDRA  => ADDRA,
                CLKB   => Clk,
                WEB    => "0",
                DIB    => x"00",
                DOB    => DOB,
                ADDRB  => ADDRB
               );
               
   -- VRAM pixel 4bits 8k
   PixelRAM : entity work.VRAM_LINE      
      port map ( RDCLK  => Clk,
                 WE     => WE,
                 DO     => DO,
                 RDADDR => RDADDR,
                 WRCLK  => Clk,
                 DI     => DI,
                 WRADDR => WRADDR
               );
   
   -- VGA sync            
   VGA : entity work.VGA_SYNC
      Port map ( Rst            => Rst,
                 Clk            => Clk25Mhz,
                 h_sync_n       => HS,
                 V_sync_n       => VS,
                 M1             => M1,
                 Rst_Interrupt  => Clear_Register7, -- Clear interrupt and FRAMEFLAG signal
                 FRAMEFLAG      => FRAMEFLAG,
                 IE             => IE,
                 BorderOn       => BorderOn,
                 BackDropOn     => BackDropOn,
                 DisplayOn      => DisplayOn,
                 VLineBackdrop  => VLineBackdrop,
                 PrepLine0      => PrepLine0,
                 Int_n          => Int_n,
                 ForceInterrupt => ForceInterrupt -- Not used
               );

-- Mux DPRAM address
ADDRB <= ADDRB_A when(S=ACTIF) else
         ADDRB_B;

---------------------------------------------           
-- Input clock divide by 2                 --
-- 50Mhz --> 25Mhz                         --
---------------------------------------------           
process(Rst, Clk)
begin
  if(Rst=ACTIF) then
    Clk25Mhz <= ACTIF;
  --
  elsif (Rising_edge(Clk)) then
    Clk25Mhz <= not Clk25Mhz;
  end if;
end process;

-------------------------------------------- 
-- Shift register CSW_n and CSR_n signals --
-------------------------------------------- 
process(Clk25Mhz, CSW_n, CSR_n )
begin
  if rising_edge(Clk25Mhz) then
    Sr_CSW_n <= Sr_CSW_n(0)&CSW_n;
    Sr_CSR_n <= Sr_CSR_n(0)&CSR_n;
  end if;
end process; 

-- Falling edge detection CSW_n
Fd_Sr_CSW_n <= ACTIF when(Sr_CSW_n="10") else
               INACTIF;

-- rising edge detection CSR_n
Fm_Sr_CSR_n <= ACTIF when(Sr_CSR_n="01") else
               INACTIF;

-------------------------------------------------
--        Read and write register/VRAM         --
-------------------------------------------------
process(Rst, Clk25Mhz, Fd_Sr_CSW_n, Fm_Sr_CSR_n )
begin
  if(Rst=ACTIF) then
    m_latch        <= INACTIF;
    ForceInterrupt <= INACTIF;
    R7IE_n         <= ACTIF;
    Register0      <= (others=>'0');
    Register1      <= (others=>'0');
    Register2      <= (others=>'0');
    Register3      <= (others=>'0');
    Register4      <= (others=>'0');   
    Register5      <= (others=>'0');  
    Register6      <= (others=>'0'); 
    Register7      <= (others=>'0');
    ADDRA          <= (others=>'0'); 
    WEA            <= "0";
    ReadAhead      <= (others=>'0');
    Prefetch       <= 0;
  --
  elsif rising_edge(Clk25Mhz) then
    -- Default: no forced interrupt
    ForceInterrupt <= INACTIF;
    if(Fd_Sr_CSW_n=ACTIF) then
      -- Write data when mode=0 else address vram  
      if(Mode=ACTIF) then
        -- First write: low part of the address, loaded at once as on the
        -- original chip, and kept for a register write
        if(m_latch=INACTIF) then
          m_latch   <= ACTIF;
          DUMMY     <= Qin;
          ADDRA_LSB <= Qin;
        --  
        else
          m_latch <= INACTIF;
          -- Second write: high part of the address in every case
          -- 1 x x x x r r r --> Write to VDP register rrr (bits 6..3 ignored)
          -- 0 1 a a a a a a --> Address to write VRAM
          -- 0 0 a a a a a a --> Address to read VRAM, first byte read ahead
          ADDRA_MSB <= Qin(5 downto 0);
          if(Qin(7)=ACTIF) then 
            -- Write register
            case Regs is
              --
              when R0 => 
                Register0 <= DUMMY;  
               --
              when R1 => 
                -- force interrupt if needed
                R7IE_n <= DUMMY(5);
                if(R7IE_n=INACTIF and DUMMY(5)=ACTIF) then
                  ForceInterrupt <= ACTIF;
                end if;
                Register1 <= DUMMY;    
              --
              when R2 => 
                Register2 <= DUMMY;  
               --
              when R3 => 
                Register3 <= DUMMY;          
              --
              when R4 => 
                Register4 <= DUMMY; 
               --
              when R5 => 
                Register5 <= DUMMY;    
                --
              when R6 => 
                Register6 <= DUMMY;    
               --
              when others => 
                Register7 <= DUMMY;  
            end case;             
          --
          elsif(Qin(6)=INACTIF) then
            Prefetch <= 1;
          end if;
        end if;
      ----------------------
      --    Write mode 0  --
      ----------------------
      else
        m_latch   <= INACTIF;  
        DIA       <= Qin;
        WEA       <= "1"; 
        -- The written byte is also the next byte returned by a read
        ReadAhead <= Qin;
      end if;
    ------------------------------------------------  
    -- End of a read: read ahead the next byte    --
    ------------------------------------------------
    elsif(Fm_Sr_CSR_n=ACTIF) then
      m_latch <= INACTIF;
      if(Mode=INACTIF) then
        Prefetch <= 1;
      end if; 
    --
    elsif(WEA="1") then
      -- Inc ram address after a write
      ADDRA <= ADDRA + 1; 
      WEA   <= "0";
    --
    elsif(Prefetch=1) then
      -- Empty cycle because the VRAM read is synchronous
      Prefetch <= 2;
    --
    elsif(Prefetch=2) then
      -- Read-ahead buffer loaded, address incremented
      ReadAhead <= DOA;
      ADDRA     <= ADDRA + 1;
      Prefetch  <= 0;
    end if;
  end if;
end process; 

----------------------------------------  
-- Read R7 register and data memory   --
----------------------------------------
process(Rst, CSR_n, Mode, RdOnlyR7, ReadAhead)
begin
  if(Rst=ACTIF) then
    RdR7Reading <= INACTIF;
    Qout        <= (others=>'0');
  -- Read
  elsif(CSR_n=INACTIF) then
    -- Return R7 register if mode='1'
    if(Mode=ACTIF) then 
      RdR7Reading <= ACTIF;
      Qout        <= RdOnlyR7;
    -- Return data vram from the read-ahead buffer
    else
      RdR7Reading <= INACTIF;
      Qout        <= ReadAhead;
    end if;
  --
  else
    RdR7Reading <= INACTIF;
    Qout        <= (others=>'0');
  end if;
end process;

---------------------------------------------
-- Reset the contents of status register 7 --
---------------------------------------------
process(Rst, Clk, CSR_n, Mode, RdR7Reading)
begin
  if(Rst=ACTIF) then
    Sr_R7 <= (others=>'0');
  --
  elsif rising_edge(Clk) then
    if(RdR7Reading=ACTIF) then   
      Sr_R7 <= "01";
    -- no Read 
    elsif(CSR_n=ACTIF) then
      Sr_R7 <= Sr_R7(0)&'0';
    --
    else
      null;
    end if;
  end if;
end process;

-- Update clear register status on the CSR_n rising edge 
Clear_Register7 <= Sr_R7(1);

 -------------------------------------------------------------
-- Set flag status register (R7)                            --
--------------------------------------------------------------
process(Rst, Clk, Pixel_Proc, Int_COINCIDENCE, F5THSPR_Occured,
        ScanDone, ScanNumber, Clear_Register7)
begin
  if(Rst=ACTIF) then
   COINCIDENCE   <= INACTIF;
   F5THSPR       <= INACTIF;
   FSPRITENUMBER <= (others=>'1');
  --
  elsif rising_edge(Clk) then
    -- Clear register7 5s flags ?
    -- Reading the status clears the flags, the sprite number is kept
    if(Clear_Register7=ACTIF) then
      F5THSPR       <= INACTIF;
      COINCIDENCE   <= INACTIF;
    --
    else
      -- Coincidence flag
      if(Pixel_Proc=ACTIF and Int_COINCIDENCE=ACTIF) then
        COINCIDENCE <= ACTIF;
      end if;

      -- F5THSPR flag and sprite number, updated at the end of each line scan
      -- while the flag is clear: once set, both are held until the status is read.
      -- Number = fifth sprite if any, else the last sprite checked.
      if(ScanDone=ACTIF and F5THSPR=INACTIF) then
        F5THSPR       <= F5THSPR_Occured;
        FSPRITENUMBER <= ScanNumber;
      end if;
    end if;
  end if;
end process;

  -- Check COINCIDENCE
  -- COINCIDENCE flag is setted when at least two input are '1'
  CoincidenceTble : LUT4
    generic map (INIT => X"FEE8")       -- Specify LUT Contents
      port map (O  => Int_COINCIDENCE,  -- LUT general output
                I0 => Sprite0(15),      -- LUT input
                I1 => Sprite1(15),      -- LUT input
                I2 => Sprite2(15),      -- LUT input
                I3 => Sprite3(15)       -- LUT input
               );
              
--------------------------------------------------------------------
--                     SPRITE ATTRIBUTE DECODER                   --
--------------------------------------------------------------------
process(Rst_A, Clk, Register1)
begin
  if(Rst_A=ACTIF) then
    MAE_A <= INIT_SIGNALS;  

  --
  elsif rising_edge(Clk) then
    -- Bit 6 = Sprite Size Select
    -- O-Selects Size 0 sprites (8x8 pixels)
    -- 1 -Selects Size 1 sprites (16xl 6 pixels)
    if(SPRSIZE=INACTIF) then
      SpriteSize <= x"07";
    --
    else
      SpriteSize <= x"0F" ;
    end if;

    -- When flag SPRMAG is set the size sprite is doubled
    if(SPRMAG=ACTIF) then
      HeightSize <= SpriteSize(6 downto 0)&'1';
    --
    else
      HeightSize <= SpriteSize;
    end if;

    -- One-cycle pulses, set below when the line scan ends
    ScanDone        <= INACTIF;
    F5THSPR_Occured <= INACTIF;

    -------------------------------------------
    --            Reset signals              --
    -------------------------------------------
    if(MAE_A=INIT_SIGNALS) then
      EarlyClock       <= INACTIF;
      Busy_A           <= INACTIF;
      FourSpritesFound <= INACTIF;
      AvailableSprite  <= INACTIF;
      AvSpriteTbl(0)  <= INACTIF;
      AvSpriteTbl(1)  <= INACTIF;
      AvSpriteTbl(2)  <= INACTIF;
      AvSpriteTbl(3)  <= INACTIF;
      PixelDoubled(0) <= INACTIF;
      PixelDoubled(1) <= INACTIF;
      PixelDoubled(2) <= INACTIF;
      PixelDoubled(3) <= INACTIF;
      Buff(0)         <= (others=>'0');  
      Buff(1)         <= (others=>'0');  
      Buff(2)         <= (others=>'0');  
      Buff(3)         <= (others=>'0');
      DUMMY1_A        <= (others=>'0');
      DUMMY2_A        <= (others=>'0');
      DUMMY3_A        <= (others=>'0'); 
      DUMMY4_A        <= (others=>'0'); 
      DUMMY5_A        <= (others=>'0');
      LHSpritePos(0)  <= (others=>'0');
      LHSpritePos(1)  <= (others=>'0');
      LHSpritePos(2)  <= (others=>'0');
      LHSpritePos(3)  <= (others=>'0');
      RHSpritePos(0)  <= (others=>'0');
      RHSpritePos(1)  <= (others=>'0');
      RHSpritePos(2)  <= (others=>'0');
      RHSpritePos(3)  <= (others=>'0');
      AttrTabIndex    <= (others=>'0');
      ADDRB_A         <= (others=>'0');
      SpriteIndex     <= 0;
      -- No sprite for text mode 
      if (M1=ACTIF) then
        MAE_A <= SET_BUSY_A;
      --
      else
        MAE_A   <= ANALYZE_ATTRIBUTE_TABLE_A; 
      end if;       
                
    ------------------------------------------- 
    --            Analyze attribute          --
    ------------------------------------------- 
    elsif(MAE_A=ANALYZE_ATTRIBUTE_TABLE_A) then 
      -- Scan 0..31 sprite  attribute table.
      -- Sprite attribut table is composed to 4 bytes :
      -- Vertical value
      -- Horizontal value
      -- Pattern name
      -- EarlyClock + colour
      if(AttrTabIndex(5)=ACTIF) then
        -- All 32 sprites checked, the last one is 31
        ScanDone   <= ACTIF;
        ScanNumber <= (others=>'1');
        MAE_A      <= SET_BUSY_A;
      --
      else
        -- Load sprite attribute address table
        ADDRB_A <= m_SpriteAttribute(13 downto 7)&AttrTabIndex(4 downto 0)&"00";  
        MAE_A   <= ANALYZE_ATTRIBUTE_TABLE_B;
      end if;
      
     --  Empty cycle because the VRAM read is synchronous
    elsif(MAE_A=ANALYZE_ATTRIBUTE_TABLE_B) then  
      MAE_A <= ANALYZE_ATTRIBUTE_TABLE_C;

    --  Check vertical value
    elsif(MAE_A=ANALYZE_ATTRIBUTE_TABLE_C) then  
      ADDRB_A <= ADDRB_A + 1;  
      -- If Vertical position is 0xD0 then stop analyze
      if(DOB=x"D0") then
        ScanDone   <= ACTIF;
        ScanNumber <= AttrTabIndex(4 downto 0);
        MAE_A      <= SET_BUSY_A;
      -- The sprite covers the line when (line - 1 - Y) mod 256 <= height - 1.
      -- The 8-bit wrap also handles Y = 0xE0..0xFF (sprite above the top border).
      -- Four sprites already on the line: this one is the fifth
      elsif(SpriteRow<=HeightSize and FourSpritesFound=ACTIF) then
        ScanDone        <= ACTIF;
        F5THSPR_Occured <= ACTIF;
        ScanNumber      <= AttrTabIndex(4 downto 0);
        MAE_A           <= SET_BUSY_A;
      elsif(SpriteRow<=HeightSize) then
        -- Row of the sprite pattern, computed for every line as the original
        -- chip does: no per-sprite counter to get out of step when a sprite is
        -- the fifth on a line, starts above the screen or moves during a frame.
        if(SPRMAG=ACTIF) then
          DUMMY3_A <= SpriteRow(5 downto 1); -- Magnified: each row is shown twice
        else
          DUMMY3_A <= SpriteRow(4 downto 0);
        end if;
        MAE_A <= SPRITE_FOUND;
      --
      else
        -- Inc AttrTabIndex
        AttrTabIndex <= AttrTabIndex + 1;
        MAE_A        <= ANALYZE_ATTRIBUTE_TABLE_A;
      end if;

    --  Empty cycle because the VRAM read is synchronous
    elsif(MAE_A=SPRITE_FOUND) then
      MAE_A <= SPRITE_PROCESSING_A;

    -- Get horizontal position
    elsif(MAE_A=SPRITE_PROCESSING_A) then
      -- Save left horizontal position
      LHSpritePos(SpriteIndex) <= DOB;
      
      -- Save position in order to compute the earlyclock position if needed.
      DUMMY5_A <= DOB - x"20";
      
      -- Set the max value position sprite
      RHSpritePos(SpriteIndex) <= DOB + HeightSize;
      
      -- Next address is pattern name
      ADDRB_A <= ADDRB_A + 1;
      MAE_A   <= SPRITE_PROCESSING_B; 
      
    --  Empty cycle because the VRAM read is synchronous  
    elsif(MAE_A=SPRITE_PROCESSING_B) then 
      -- Check the right position, if lower than the left, overflow position
      if(RHSpritePos(SpriteIndex)<LHSpritePos(SpriteIndex)) then
        RHSpritePos(SpriteIndex) <= x"FF";
      end if;
      
      MAE_A <= SPRITE_PROCESSING_C; 

    -- Get Pattern name
    elsif(MAE_A=SPRITE_PROCESSING_C) then 
      -- Save pattern table address
      -- Mask $FC with data value name pattern for the 16x16 sprite
      if(SPRSIZE=ACTIF) then
        DUMMY1_A <= DOB(7 downto 2)&"00"; -- DOB and 0xFCh
      --
      else
        DUMMY1_A <= DOB;     
      end if;
      -- Next address is early clock bit and colour
      ADDRB_A <= ADDRB_A + 1;
      MAE_A   <= SPRITE_PROCESSING_D;
      
    --  Empty cycle because the VRAM read is synchronous  
    elsif(MAE_A=SPRITE_PROCESSING_D) then  
      MAE_A <= SPRITE_PROCESSING_E;      
      
    -- Check transpatent color and save earlyclock bit
    elsif(MAE_A=SPRITE_PROCESSING_E) then  
      -- Save early clock and color
      EarlyClock <= DOB(7);
      --  colour
      DUMMY2_A <= DOB(3 downto 0); 
      -- The pattern is loaded even for a transparent sprite (colour 0): it is
      -- not drawn but, as on the original chip, it counts for the coincidence flag
      MAE_A <= SPRITE_PROCESSING_F;
      
    -- Check size sprite
    elsif(MAE_A=SPRITE_PROCESSING_F) then  
      -- if SPRSIZE='0' sprite pattern is 8x8 else 16x16
      if(SPRSIZE=INACTIF) then
        DUMMY1_A <= (others=>'0');
        -- Pattern table + Namepattern*8 + Vertical counter
        ADDRB_A  <= m_SpritePattern(13 downto 11)&DUMMY1_A&DUMMY3_A(2 downto 0);
        MAE_A    <= SPRITE_16X16_D;  
      --
      else
        MAE_A    <= SPRITE_16X16_A; 
      end if;
      
    -- Get Data into the pattern table sprtie 16x16
    elsif(MAE_A=SPRITE_16X16_A) then 
      -- Pattern table + Namepattern*8 + Vertical counter and 0x03h + 0x10h with VC<0x08h
      -- Pattern table + Namepattern*8 + Vertical counter and 0x03h + 0x08h + 0x10h with VC>0x07h
      ADDRB_A <= m_SpritePattern + ("000"&DUMMY1_A&"000") + ("0000000001"&DUMMY3_A(3 downto 0));     
      MAE_A   <= SPRITE_16X16_B;
      
    --  Empty cycle because the VRAM read is synchronous  
    elsif(MAE_A=SPRITE_16X16_B) then 
      MAE_A <= SPRITE_16X16_C;      
      
    -- Get Data into the pattern table sprtie 16x16
    elsif(MAE_A=SPRITE_16X16_C) then
      -- Save first data pattern 16x16
      DUMMY1_A <= DOB; 
      -- Pattern table + Namepattern*8 + Vertical counter and 0x03h with VC<0x08h
      ADDRB_A  <= m_SpritePattern + ("000"&DUMMY1_A&"000") + ("000000000"&DUMMY3_A);
      MAE_A    <= SPRITE_16X16_D; 
      
    --  Empty cycle because the VRAM read is synchronous  
    elsif(MAE_A=SPRITE_16X16_D) then 
      MAE_A <= EARLY_CLOCK_CHECKING; 
      
    --  Compute position into vector sprite  
    elsif(MAE_A=EARLY_CLOCK_CHECKING) then 
      -- Early clock checking
      if(EarlyClock=ACTIF) then
        -- Checking right position overflow
        if(RHSpritePos(SpriteIndex)<x"20") then -- a verifier
          MAE_A    <= SPRITE_DEMUXING;
        --
        else
          DUMMY4_A <= DOB&DUMMY1_A;
          MAE_A    <= ADJUST_POSITION_A;
        end if;
      --
      else
        -- Sprite available flag set
        AvSpriteTbl(SpriteIndex) <= ACTIF;
        AvailableSprite          <= ACTIF;
        DUMMY4_A                 <= DOB&DUMMY1_A;
        MAE_A                    <= SPRITE_DEMUXING;
      end if;
      
    -- ADJUST_POSITION
    elsif(MAE_A=ADJUST_POSITION_A) then
      -- Sprite available flag set
      AvailableSprite          <= ACTIF;
      AvSpriteTbl(SpriteIndex) <= ACTIF; 
      -- Update max position earlyclock
      RHSpritePos(SpriteIndex) <= MaxHorizontalPos;
      -- Left limit border checking
      if(LHSpritePos(SpriteIndex)>x"1F") then
        -- Substract position 32 pixels
        LHSpritePos(SpriteIndex) <= LHSpritePos(SpriteIndex)-x"20";
        MAE_A                    <= SPRITE_DEMUXING;
      --
      else
        LHSpritePos(SpriteIndex) <= (others=>'0');
        MAE_A                    <= ADJUST_POSITION_B;
      end if;

    -- ADJUST_POSITION
    -- Early clock sprite cut by the left border: it starts at X-32 < 0, so
    -- the first EcSkip = 32-X screen pixels are hidden
    elsif(MAE_A=ADJUST_POSITION_B) then
      -- Last visible column = X - 32 + width - 1 (8-bit wrap)
      RHSpritePos(SpriteIndex) <= DUMMY5_A + HeightSize;

      -- Drop the hidden pattern pixels (half as many when magnified), filled
      -- with zeros so that no pattern bit comes back after the last pixel
      DUMMY4_A <= SHL(DUMMY4_A, EcShift);

      -- Magnified with an odd number of hidden screen pixels: the first visible
      -- pixel is the second half of a doubled pixel, shown once
      if(SPRMAG=ACTIF and EcSkip(0)=ACTIF) then
        PixelDoubled(SpriteIndex) <= ACTIF;
      end if;
       
      MAE_A <= SPRITE_DEMUXING;

    -- Colour affectation and sprite byte
    elsif(MAE_A=SPRITE_DEMUXING) then 
      -- Update current vector sprite data
      Buff(SpriteIndex) <= DUMMY4_A;

      -- Colour case
      case SpriteIndex is
        when 0 => 
          SpriteColor0 <= DUMMY2_A; -- Colour sprite0  
        when 1 =>  
          SpriteColor1 <= DUMMY2_A; -- Colour sprite1
        when 2 => 
          SpriteColor2 <= DUMMY2_A; -- Colour sprite2
        when others => 
          SpriteColor3 <= DUMMY2_A; -- Colour sprite3
      end case;
      MAE_A <= FINAL_SPRITE_PROCESSING;
            
    -- 
    elsif(MAE_A=FINAL_SPRITE_PROCESSING) then  
      -- RAZ sprite buffer
      DUMMY4_A <= (others=>'0');
      -- Only four sprites can be displayed per line.
      if(SpriteIndex=3) then
        -- Keep scanning: the F5THSPR flag is set only if a fifth sprite
        -- is found on this line before the end of the table
        FourSpritesFound <= ACTIF;
        AttrTabIndex     <= AttrTabIndex + 1;
        MAE_A            <= ANALYZE_ATTRIBUTE_TABLE_A;
      -- Next sprite
      else
        -- Inc AttrTabIndex
        AttrTabIndex <= AttrTabIndex + 1;
        SpriteIndex  <= SpriteIndex + 1;
        MAE_A        <= ANALYZE_ATTRIBUTE_TABLE_A;  
      end if;

    -- Set Busy_A flag, the sprite analyze is finished
    elsif(MAE_A=SET_BUSY_A) then
      Busy_A          <= ACTIF;
      -- Next VRAM line data is complete ?
      if(Rst_A=ACTIF) then
        MAE_A <= SET_BUSY_B;
      end if;

    -- 
    else 
      Busy_A <= INACTIF;
      -- Waiting for new sprite analyze
      if(Rst_A=INACTIF) then
        -- Reset signal sprite process
        MAE_A <= INIT_SIGNALS;
      end if;      
    end if;
  end if;
end process;

-- Distance between the line being prepared (VerticalPos + 1) and the first
-- line of the sprite (Y + 1); DOB holds the Y byte in ANALYZE_ATTRIBUTE_TABLE_C
SpriteRow <= VerticalPos - DOB;

-- Early clock sprite cut by the left border (DUMMY5_A = X - 32):
-- number of hidden screen pixels = 32 - X
EcSkip <= x"00" - DUMMY5_A;

-- Number of hidden pattern pixels (each pattern pixel covers two screen
-- pixels when magnified); at most 15 since at least one pixel is visible
EcShift <= EcSkip(4 downto 1) when(SPRMAG=ACTIF) else
           EcSkip(3 downto 0);

-- Compute the right horizontal position for the sprite position 
MaxHorizontalPos <= x"FF" when(x"FF"-DUMMY5_A<HeightSize) else -- overflow --> Max position reached, end of pixel line
                    DUMMY5_A + HeightSize;

----------------------------------------------------------------------------------------
--                 Data VRAM display graphic mode sequencer                           --
----------------------------------------------------------------------------------------
process(Rst, Clk25Mhz, VRAM_Free, Fm_BackDrop, Top0, CharCntReached)
begin
  if(rst=ACTIF) then
    S                   <= INACTIF;
    Pixel_Proc          <= INACTIF;
    Sp0ToggleHSPRMAG    <= INACTIF;
    Sp1ToggleHSPRMAG    <= INACTIF;
    Sp2ToggleHSPRMAG    <= INACTIF;
    Sp3ToggleHSPRMAG    <= INACTIF;
    Rst_A               <= ACTIF;
    WRADDR              <= (others=>'0');
    DI                  <= (others=>'0');   
    DUMMY1              <= (others=>'0');  
    DUMMY2              <= (others=>'0');
    ADDRB_B             <= (others=>'0');
    Sprite0             <= (others=>'0');
    Sprite1             <= (others=>'0');
    Sprite2             <= (others=>'0');
    Sprite3             <= (others=>'0');
    CharCounter         <= (others=>'0');
    TabIndex            <= (others=>'0');
    HorizontalPos       <= (others=>'0');
    VerticalPos         <= (others=>'1');
    WE                  <= "0";
    BitCounter          <= 7;
    MAE_B               <= IDLE;  
      
  --
  elsif rising_edge(Clk25Mhz) then
    -- Pixels data VRAM finished ? 
    if(Top0=ACTIF) then
      -- Check counter value
      if(CharCntReached=ACTIF) then
        MAE_B <= TOGGLE_PIXEL_VRAM;
      --
      else
        MAE_B <= INCREMENT_HORIZONTAL_COUNTER;    
      end if;
    
    -- State machine
    elsif(MAE_B=IDLE) then
      -- Waiting for the start of line 0 computation, just before the display
      if(Fm_PrepLine0=ACTIF) then
        Rst_A  <= INACTIF;
        S      <= ACTIF;
        WRADDR <= (others=>'0');
        MAE_B  <= WAIT_END_ATTRIBUTE;   
      end if;

    -- Waiting for the end sprite analyze
    elsif(MAE_B=WAIT_END_ATTRIBUTE) then
      if(Busy_A=ACTIF) then
        -- Switch address DPRAM 
        S     <= INACTIF;
        MAE_B <= INDEX_NAME_TABLE; 
      end if;
  
    -- Increment the horizontal caracter counter 
    elsif(MAE_B=INCREMENT_HORIZONTAL_COUNTER) then  
      CharCounter <= CharCounter + 1;
      MAE_B       <= INDEX_NAME_TABLE;

    --------------------------------      
    -- Get index from name table  --
    --------------------------------
    elsif(MAE_B=INDEX_NAME_TABLE) then
      -- Bit counter
      BitCounter <= 7;
      -- Name table address (never masked, whatever the mode)
      ADDRB_B <= m_NameTbl(13 downto 10)&NamePosition(9 downto 0);
      MAE_B   <= SWITCH_GRAPHIC_PATTERN;

    ----------------------------------------
    -- Switch graphic pattern             --  
    ----------------------------------------
    elsif(MAE_B=SWITCH_GRAPHIC_PATTERN) then
      -- Save index name table address
      DUMMY1 <= DOB;  
      -- Case switch
      case GMode is
        -- Graphic I and Text
        when Texte | GraphicI => 
          MAE_B <= PATTERN_OTHERS; 
          
        -- Text with the Graphic II pattern table (MODE 1 + 2, M1 and M3):
        -- three pattern tables, one per third of the screen
        when M1_2 =>
          MAE_B <= PATTERN_GRAPHICII;

        -- Graphic_multicolor, and multicolor with the Graphic II pattern
        -- table (MODE 2 + 3, M2 and M3)
        when Multicolor | M2_3 =>
          MAE_B <= PATTERN_MULTICOLOR;

        -- Graphic_mode2
        when GraphicII =>
          MAE_B <= PATTERN_GRAPHICII;

        -- Bogus (M1 and M2, with or without M3): 40 columns of 4 pixels in
        -- the R7 foreground colour and 2 pixels in the R7 background colour
        when others =>
          -- The first 4 pixels is MSB color pattern and
          -- the last 4 pixels the LSB.
          DUMMY2 <= "11110000"; -- MSB color + LSB color
          DUMMY1 <= Register7; -- Color comes from regsiter 7
          MAE_B <= CHECKING_SPRITE_POSITION;
      end case;
    
    ---------------------------------------------       
    -- Read pattern table from the indes table --
    ---------------------------------------------
    elsif(MAE_B=PATTERN_MULTICOLOR) then
      -- Set address to get the pattern table byte --> PosPattern*8 + LineCounter/4 + OffsetMulticolor (Current row number AND $3)*2
      -- With M3 (MODE 2 + 3) the pattern table is split in thirds as in Graphic II
      if(M3=ACTIF) then
        ADDRB_B <= m_Pattern(13)&m_patternmask&DUMMY1&LineCounterMC(4 downto 2);
      else
        ADDRB_B <= m_Pattern(13 downto 11)&DUMMY1&LineCounterMC(4 downto 2);
      end if;
      MAE_B   <= READ_COLOR_TABLE;
      
    -- PATTERN_GRAPHICII 
    elsif(MAE_B=PATTERN_GRAPHICII) then
      ADDRB_B <= m_Pattern(13)&m_patternmask&DUMMY1&LineCounter; 
      MAE_B   <= SWITCH_COLOR_PATTERN; 
 
    -- Graphic I and Text 
    elsif(MAE_B=PATTERN_OTHERS) then
      -- Set address to get the pattern table byte --> PosPattern*8 + LineCounter
      ADDRB_B <= m_Pattern(13 downto 11)&DUMMY1&LineCounter; 
      MAE_B   <= SWITCH_COLOR_PATTERN;   
      
    ----------------------------------------
    -- Switch color pattern               --  
    ----------------------------------------
    elsif(MAE_B=SWITCH_COLOR_PATTERN) then
      -- Save pattern data table
      DUMMY2 <= DOB;  
      -- Graphic_mode2
      if(M3=ACTIF) then
        MAE_B <= COLOR_GRAPHICII;
      -- Graphic I and Text
      else
        MAE_B <= COLOR_OTHERS;     
      end if;

    --------------------------------- 
    -- Read color from color table --  
    ---------------------------------
    elsif(MAE_B=COLOR_GRAPHICII) then  
      ADDRB_B <= m_Colour(13)&m_colourmask&DUMMY1(2 downto 0)&LineCounter;
      MAE_B   <= READ_COLOR_TABLE; 

    -- Only graphicI has got color table, mode Multi and text no.
    elsif(MAE_B=COLOR_OTHERS) then 
      -- GraphicI mode index address table is divided by 8
      ADDRB_B <= m_Colour(13 downto 5)&DUMMY1(7 downto 3); 
      MAE_B   <= READ_COLOR_TABLE;     
    
    --------------------------------- 
    -- Read color from color table --  
    --------------------------------- 
    elsif(MAE_B=READ_COLOR_TABLE) then  
      -- TextMode
      if(M1=ACTIF) then
        DUMMY1 <= Register7; -- Color comes from regsiter 7
      -- MultiColor
      elsif(M2=ACTIF) then
        -- The first 4 pixels is MSB color pattern and
        -- the last 4 pixels the LSB.
        DUMMY2 <= "11110000"; -- MSB color + LSB color
        DUMMY1 <= DOB; -- Get pattern correspond to the color 4*4 pixels
      -- GraphicI/GraphicII
      else
        DUMMY1 <= DOB; -- Save color data to DUMMY1 signal
      end if;
      MAE_B <= CHECKING_SPRITE_POSITION;
      
    ----------------------------------
    --     Check pixel position     --       
    ----------------------------------
    elsif(MAE_B=CHECKING_SPRITE_POSITION) then 
      -- Sprite0
      if(Sprite0InProgress=ACTIF) then
        null;
      -- Set flag a sprite must be displayed
      elsif(LoadValueSprite0=ACTIF) then
        Sp0ToggleHSPRMAG <= PixelDoubled(0);
        Sprite0          <= Buff(0);
      --
      else
        Sprite0 <= (others=>'0');
      end if;  
      
      -- Sprite1
      if(Sprite1InProgress=ACTIF) then
        null;
      -- Set flag a sprite must be displayed
      elsif(LoadValueSprite1=ACTIF) then
        Sp1ToggleHSPRMAG <= PixelDoubled(1);
        Sprite1          <= Buff(1);
      --
      else
        Sprite1 <= (others=>'0');
      end if;  
      
      -- Sprite2
      if(Sprite2InProgress=ACTIF) then
        null;
      -- Set flag a sprite must be displayed
      elsif(LoadValueSprite2=ACTIF) then
        Sp2ToggleHSPRMAG <= PixelDoubled(2);
        Sprite2          <= Buff(2);
      --
      else
        Sprite2 <= (others=>'0');
      end if; 
      
      -- Sprite3
      if(Sprite3InProgress=ACTIF) then
        null;
      -- Set flag a sprite must be displayed
      elsif(LoadValueSprite3=ACTIF) then
        Sp3ToggleHSPRMAG <= PixelDoubled(3);
        Sprite3          <= Buff(3);
      --
      else
        Sprite3 <= (others=>'0');
      end if;
      
      -- Set flag for the coincidence LUT4 compare
      Pixel_Proc <= ACTIF;
      
      MAE_B <= WRITE_COLOR_TO_VRAM_A; 
      
    ----------------------------------
    --   Write color to VRAM LINE   --       
    ----------------------------------
    elsif(MAE_B=WRITE_COLOR_TO_VRAM_A) then 
      -- Display highest sprite priority
      -- (a transparent sprite lets the next one or the pattern show through)
     if(Sprite0(15)=ACTIF and SpriteColor0/=TRANSPARENT) then
        DI <= SpriteColor0;
      --
      elsif(Sprite1(15)=ACTIF and SpriteColor1/=TRANSPARENT)  then
        DI <= SpriteColor1;
      --
      elsif(Sprite2(15)=ACTIF and SpriteColor2/=TRANSPARENT)  then
        DI <= SpriteColor2;
      --
      elsif(Sprite3(15)=ACTIF and SpriteColor3/=TRANSPARENT)  then
        DI <= SpriteColor3;
      -- If bit set, write the MSB value colour from the current colour table
      elsif(DUMMY2(7)=ACTIF) then
        DI <= DUMMY1(7 downto 4);
      -- LSB data colour table
      else
        DI <= DUMMY1(3 downto 0);
      end if;

      -- Toggle signals if magnification flag is set 
      if(SPRMAG=ACTIF) then
        Sp0ToggleHSPRMAG <= not Sp0ToggleHSPRMAG;
        Sp1ToggleHSPRMAG <= not Sp1ToggleHSPRMAG;
        Sp2ToggleHSPRMAG <= not Sp2ToggleHSPRMAG;
        Sp3ToggleHSPRMAG <= not Sp3ToggleHSPRMAG;
      end if;
   
      -- Increase horizontal counter
      HorizontalPos <= HorizontalPos + 1;
 
      -- write colour pixel
      WE    <= "1"; 
      MAE_B <= WRITE_COLOR_TO_VRAM_B;    
    
    -- 
    elsif(MAE_B=WRITE_COLOR_TO_VRAM_B) then 
      -- Shift register pattern coloru and sprite
      -- Sprites are shifted with zeros (no rotation): a bit coming back after
      -- the last pixel would set the coincidence flag for two adjacent sprites
      DUMMY2 <= DUMMY2(6 downto 0)&DUMMY2(7);
      
      -- shift register sprite0     
      if(Sp0ToggleHSPRMAG=INACTIF) then
        Sprite0 <= Sprite0(14 downto 0)&'0';
      end if;
      
       -- shift register sprite1     
      if(Sp1ToggleHSPRMAG=INACTIF) then     
        Sprite1 <= Sprite1(14 downto 0)&'0';
      end if;
 
       -- shift register sprite2     
      if(Sp2ToggleHSPRMAG=INACTIF) then     
        Sprite2 <= Sprite2(14 downto 0)&'0';
      end if;
      
       -- shift register sprite3     
      if(Sp3ToggleHSPRMAG=INACTIF) then
        Sprite3 <= Sprite3(14 downto 0)&'0';
      end if;
      
      -- Inc VRAM pixel line
      WRADDR <= WRADDR + 1;  
      WE     <= "0";   

      -- Decrease pixel counter
      BitCounter <= BitCounter - 1; 
      -- If at least one sprite is available then jump to CHECKING_SPRITE_POSITION
      if(AvailableSprite=ACTIF) then
        MAE_B <= CHECKING_SPRITE_POSITION;
      --
      else
        MAE_B <= WRITE_COLOR_TO_VRAM_A;      
      end if;

    ---------------------------------- 
    -- Toggle address VRAM line     --
    ---------------------------------- 
    elsif(MAE_B=TOGGLE_PIXEL_VRAM) then
      Pixel_Proc <= INACTIF;
      --  Reset bits overflow
      WRADDR(8 downto 4) <= (others=>'0');
      -- Toggle bit11
      WRADDR(11) <= not WRADDR(11);
      MAE_B      <= WAIT_HORIZONTAL_SYNC; 

    ------------------------------------
    -- WAIT_HORIZONTAL_SYNC           --
    ------------------------------------
    else
      Sp0ToggleHSPRMAG <= INACTIF;
      Sp1ToggleHSPRMAG <= INACTIF;
      Sp2ToggleHSPRMAG <= INACTIF;
      Sp3ToggleHSPRMAG <= INACTIF;
      Sprite0          <= (others=>'0');
      Sprite1          <= (others=>'0');
      Sprite2          <= (others=>'0');
      Sprite3          <= (others=>'0'); 
      CharCounter      <= (others=>'0');
      BitCounter       <= 7;

      -- Waiting for pulse horizontal synchro
      if (VRAM_Free=ACTIF and VerticalCntReached=ACTIF) then
        Rst_A <= INACTIF;
        -- Vertical position increment
        VerticalPos <= VerticalPos + 1;
        -- Update table address every 7 vectical lines
        if(LineCounter="111") then
          TabIndex <= TabIndex + ("00000"&NrfHorizontalChar);
        end if;
        MAE_B <= WAIT_END_ATTRIBUTE; 
        
      -- Waiting for the backdrop event.
      elsif(Fm_BackDrop=ACTIF) then
        HorizontalPos <= (others=>'0');
        TabIndex      <= (others=>'0');
        VerticalPos   <= (others=>'1');
        MAE_B         <= IDLE;
      --
      else
        Rst_A         <= ACTIF;
        S             <= ACTIF;     
      end if;
    end if;
  end if;
end process;

-- Number of characters either 32 or 40 following the display mode
NrfHorizontalChar <= "10"&M1&"000";

-- Graphic mode
GMode <= M3&M2&M1;

-- Linceounter signal
LineCounter <= VerticalPos(2 downto 0) + "001";

-- Linceounter signal for multicolor mode
LineCounterMC <= VerticalPos(4 downto 0) + "00001";

----------------------------------------------------
--    Timing sequencer                            --
--                                                --
-- Top0 is high when bit counter value is reached -- 
-- the bits have been serialized into the VRAM    -- 
----------------------------------------------------
process(Rst, Clk25Mhz, BitCntReached) 
begin
  if(Rst=ACTIF) then
    Top0 <= INACTIF;
  --
  elsif rising_edge(Clk25Mhz) then
    -- The bit counter is reached
    if(BitCntReached=ACTIF) then
      Top0 <= ACTIF;
    --
    else 
      Top0 <= INACTIF;
    end if;
  end if;
end process;

-- Bit counter is reached when value is 0 or 2 (NumOfBit)
BitCntReached <= ACTIF when(BitCounter=NumOfBit and MAE_B=WRITE_COLOR_TO_VRAM_B) else
                 INACTIF;

-- Bit counter is reached  either 32 or 40 characters is depends of graphic mode
CharCntReached <= ACTIF when(CharCounter+1="10"&M1&"000") else
                 INACTIF;

-- Index for the block ram to get data name table and pattern table
NamePosition <= TabIndex + ("00000"&CharCounter);

-- Number of pixel per character has displayed text and graphic mode           
NumOfBit <= 2 when(M1=ACTIF) else
            0;

-- End of display signal when the vertical counter is 192
VerticalCntReached <= INACTIF when(VerticalPos="10111110") else
                      ACTIF;

-- Line being prepared (0..191) and third of the screen it belongs to.
-- The third comes from the line, not from the name table position, so that
-- it is also right with the 40 columns of MODE 1 + 2.
CurrentLine <= VerticalPos + 1;
ScreenThird <= CurrentLine(7 downto 6);

-- Pattern graphic II mask
m_patternmask <= Register4(1 downto 0) and ScreenThird;

-- Colour graphic II mask
m_colourmask <= (ScreenThird&DUMMY1(7 downto 3)) and Register3(6 downto 0);


-------------------------------------------- 
--          Flag sprite0 position         --
-------------------------------------------- 
process(AvSpriteTbl(0), Clk25Mhz)
begin
  if rising_edge(Clk25Mhz) then
    -- Reset
    if(AvSpriteTbl(0)=INACTIF) then
      LoadValueSprite0  <= INACTIF;
      Sprite0InProgress <= INACTIF; 
      
    -- Comparison current horizontal position and sprite0 position, flags is setted if matched
    elsif(HorizontalPos=LHSpritePos(0)) then
      Sprite0InProgress <= INACTIF; 
      LoadValueSprite0  <= ACTIF;    
    -- writing sprite into VRAM line 
    elsif(HorizontalPos>=LHSpritePos(0) and HorizontalPos<=RHSpritePos(0)) then
      Sprite0InProgress <= ACTIF;
      LoadValueSprite0  <= INACTIF;      
    --
    else
      Sprite0InProgress <= INACTIF;
      LoadValueSprite0  <= INACTIF;
    end if;
  end if;
end process; 

-------------------------------------------- 
--          Flag sprite1 position         --
-------------------------------------------- 
process(AvSpriteTbl(1), Clk25Mhz)
begin
  if rising_edge(Clk25Mhz) then
    -- Reset
    if(AvSpriteTbl(1)=INACTIF) then
      LoadValueSprite1  <= INACTIF;
      Sprite1InProgress <= INACTIF;
    
    -- Comparison current horizontal position and sprite1 position, flags is setted if matched
    elsif(HorizontalPos=LHSpritePos(1)) then
      Sprite1InProgress <= INACTIF; 
      LoadValueSprite1  <= ACTIF;    
    -- writing sprite into VRAM line 
    elsif(HorizontalPos>=LHSpritePos(1) and HorizontalPos<=RHSpritePos(1)) then
      Sprite1InProgress <= ACTIF;
      LoadValueSprite1  <= INACTIF;      
    --
    else
      Sprite1InProgress <= INACTIF;
      LoadValueSprite1  <= INACTIF;
    end if;
  end if;
end process; 

-------------------------------------------- 
--          Flag sprite2 position         --
-------------------------------------------- 
process(AvSpriteTbl(2), Clk25Mhz)
begin
  if rising_edge(Clk25Mhz) then
    --Reset
    if(AvSpriteTbl(2)=INACTIF) then
      LoadValueSprite2  <= INACTIF;
      Sprite2InProgress <= INACTIF;
      
    -- Comparison current horizontal position and sprite2 position, flags is setted if matched
    elsif(HorizontalPos=LHSpritePos(2)) then
      Sprite2InProgress <= INACTIF; 
      LoadValueSprite2  <= ACTIF;    
    -- writing sprite into VRAM line 
    elsif(HorizontalPos>=LHSpritePos(2) and HorizontalPos<=RHSpritePos(2)) then
      Sprite2InProgress <= ACTIF;
      LoadValueSprite2  <= INACTIF;      
    --
    else
      Sprite2InProgress <= INACTIF;
      LoadValueSprite2  <= INACTIF;
    end if;
  end if;
end process;

-------------------------------------------- 
--          Flag sprite3 position         --
-------------------------------------------- 
process(AvSpriteTbl(3), Clk25Mhz)
begin
  if rising_edge(Clk25Mhz) then
    -- Reset 
    if(AvSpriteTbl(3)=INACTIF) then
      LoadValueSprite3  <= INACTIF;
      Sprite3InProgress <= INACTIF; 
      
    -- Comparison current horizontal position and sprite3 position, flags is setted if matched
    elsif(HorizontalPos=LHSpritePos(3)) then
      Sprite3InProgress <= INACTIF; 
      LoadValueSprite3  <= ACTIF;    
    -- writing sprite into VRAM line 
    elsif(HorizontalPos>=LHSpritePos(3) and HorizontalPos<=RHSpritePos(3)) then
      Sprite3InProgress <= ACTIF;
      LoadValueSprite3  <= INACTIF;      
    --
    else
      Sprite3InProgress <= INACTIF;
      LoadValueSprite3  <= INACTIF;
    end if;
  end if;
end process; 

----------------------------------------
--    Vertical Backdrop              --
----------------------------------------   
process(Clk25Mhz, VLineBackdrop)
begin
  if rising_edge(Clk25Mhz) then
    -- Shif register
    Sr_BackDrop <= Sr_BackDrop(0)&VLineBackdrop;
  end if;
end process;

 -- One pulse cycle when rising edge is detected
Fm_BackDrop <= ACTIF when(Sr_BackDrop="01") else
               INACTIF;

----------------------------------------
--    Start of line 0 computation     --
----------------------------------------
process(Clk25Mhz, PrepLine0)
begin
  if rising_edge(Clk25Mhz) then
    Sr_PrepLine0 <= Sr_PrepLine0(0)&PrepLine0;
  end if;
end process;

Fm_PrepLine0 <= ACTIF when(Sr_PrepLine0="01") else
                INACTIF;

------------------------------------------------------------------------------------
--                        Data value VRAM line shifter                            --
--                                                                                --
-- Address VRAM is synchronised with the horizontal pixel counter, the address is --
-- incremented each two horizontal lines.                                         --
--                                                                                --
-- The VRAM memory is divided in two buffers, the first is enabled when bit11 is  --
-- low. The second is enabled when the bit11 is set                               --
--                                                                                --
------------------------------------------------------------------------------------
process(Rst, Clk25Mhz, DisplayOn, VLineBackdrop, Fd_Sr_PixelOn)
begin
  if(Rst=ACTIF or VLineBackdrop=ACTIF) then
    VRAM_Free    <= INACTIF;
    Clk12Mhz     <= ACTIF;
    Sr_Top_VRAM  <= ACTIF;
    RDADDR       <= (others=>'0');
    Sr_PIXELON_n <= (others=>'0');
    DO_Delayed   <= (others=>'0');
    Sr_Line      <= "0110";
   --
  elsif Rising_edge(Clk25Mhz) then
    -- Delayed output data VRAM to be synchronous with the horizontal VGA counter
    DO_Delayed <= DO;
    -- Divide by 2 the CLK process signal.  
    Clk12Mhz <= not Clk12Mhz;
    -- Shit register pixel display
    Sr_PIXELON_n <= Sr_PIXELON_n(0)&DisplayOn;
    -- Waiting for falling edge pixel display 
    if(Fd_Sr_PixelOn=ACTIF) then
      -- Shift register to set bit 11 VRAM address.
      Sr_Line     <= Sr_Line(0)&Sr_Line(3 downto 1);
      -- Toggle Top VRAM
      Sr_Top_VRAM <= not Sr_Top_VRAM;
      VRAM_Free   <= Sr_Top_VRAM;
      -- Toggle bit 11 VRAM address
      RDADDR(11)  <= Sr_Line(0);
      --  Reset bits after overflow
      RDADDR(8 downto 4) <= (others=>'0');
    
    -- Increase VRAM line address 
    elsif(Clk12Mhz=INACTIF) then
      if(DisplayOn=ACTIF) then
        RDADDR <= RDADDR + 1; 
      end if;
    -- 
    else
      VRAM_Free <= INACTIF;
    end if;
  end if;
end process;

--Falling edge detection PixelOn signal
Fd_Sr_PixelOn <= ACTIF when(Sr_PIXELON_n="10") else
                 INACTIF;

--------------------------------------------------------------------
--                         RGB Output                             --
--------------------------------------------------------------------
process(BorderOn, BackDropOn, DisplayOn, VLineBackdrop, Color_i, 
        DO_Delayed, LSB_Color, BLKSCRN)
begin
  -- Outside of display the black colour is used
  if(BorderOn=INACTIF and BackDropOn=INACTIF and DisplayOn=INACTIF) then
    Color_i <= BLACK;
  
  -- Display white border
  elsif(BorderOn=ACTIF) then
    Color_i <= WHITE;

  -- Vertical backdrop displayed and whether BLKSCRN flag is low the screen is off
  elsif(VLineBackdrop=ACTIF or BLKSCRN=INACTIF or BackDropOn=ACTIF) then
    Color_i <= LSB_Color; -- LSB register 7    
    
  -- Display BackDrop and Screen whether BLKSCRN is set
  elsif(DisplayOn=ACTIF) then
    -- Read VRAM delayed pixel; colour 0 (transparent) shows the backdrop
    -- colour, as on the original chip
    if(DO_Delayed=TRANSPARENT) then
      Color_i <= LSB_Color;
    else
      Color_i <= DO_Delayed;
    end if;
  -- 
  else
    Color_i <= BLACK;
  end if;  
end process;

-----------------------------------------------------------
--               Output RGB decoder colour               --
--                                                       --
-- RED   is RGB_Colors(11:8)                             --
-- GREEN is RGB_Colors(7:4)                              --
-- BLUE  is RGB_Colors(3:0)                              --
--                                                       --
-----------------------------------------------------------
process(Color_i)
begin
  -- color table
  case Color_i is
    when TRANSPARENT  => RGB_Colors <= BlackColour; 
    when BLACK        => RGB_Colors <= BlackColour;
    when MEDIUM_GREEN => RGB_Colors <= MediumGreenColour;
    when LIGHT_GREEN  => RGB_Colors <= LightGreenColour;
    when DARK_BLUE    => RGB_Colors <= DrakBlueColour;
    when LIGHT_BLUE   => RGB_Colors <= LightBlueColour;
    when DARK_RED     => RGB_Colors <= DarkRedColour;
    when CYAN         => RGB_Colors <= CyanColour;
    when MEDIUM_RED   => RGB_Colors <= MediumRedColour;
    when LIGHT_RED    => RGB_Colors <= LightkRedColour;
    when DARK_YELLOW  => RGB_Colors <= DarkYellowColour;
    when LIGHT_YELLOW => RGB_Colors <= LightYellowColour;
    when DARK_GREEN   => RGB_Colors <= DarkGreenColour;
    when MAGENTA      => RGB_Colors <= MagentaColour;
    when GRAY         => RGB_Colors <= GrayColour;
    when others       => RGB_Colors <= WhiteColour; -- WHITE
  end case; 
end process;
 
-- Output RGB driver
B <= RGB_Colors(11 downto 8);
G <= RGB_Colors(7 downto 4);
R <= RGB_Colors(3 downto 0); 
 
-- Shift to calcul address NameTable (x 0x400h)
m_NameTbl <= NameTable(3 downto 0)&"0000000000";

-- Compute address ColorTab
m_Colour <= "00000000000000" when(ColorTable(7)=INACTIF and M3=ACTIF) else -- 0x0000h Graphic II mode
            "10000000000000" when(M3=ACTIF) else                           -- 0x2000h Graphic II mode
            ColorTable(7 downto 0)&"000000";                               -- Others mode mult per 0x40h

-- Compute address PatternTab
m_Pattern <= "00000000000000" when(PatternTable(2)=INACTIF and M3=ACTIF) else -- 0x0000h Graphic II mode
             "10000000000000" when(M3=ACTIF) else                             -- 0x2000h Graphic II mode 
             PatternTable(2 downto 0)&"00000000000";                          -- Others mode mult per 0x800h
                
-- Shift to calcul address SpriteAttribute (x 0x80h)               
m_SpriteAttribute <= SpriteAttribute(6 downto 0)&"0000000";

-- Shift to calcul address SpritePatternTable (x 0x800h)               
m_SpritePattern <= SpritePatternTable(2 downto 0)&"00000000000";

end Behavioral;

