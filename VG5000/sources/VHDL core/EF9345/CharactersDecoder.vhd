-----------------------------------------------------------------------------------
-- Author: D.LAURENS                                                         -- 
--                                                                               --
-- Create Date:    16:56:28 05/22/2015                                           -- 
-- Design Name:                                                                  -- 
-- Module Name:    CharactersDecoder - Behavioral                                -- 
-- Project Name:                                                                 --
-- Target Devices: XC7A35T                                                       --                                                
-- Tool versions:                                                                --
-- Description:                                                                  --
--                                                                               --
-- Dependencies: EF9345_Defines.vhd                                              --
--                                                                               --
-- Revision:                                                                     -- 
-- Revision 0.01 - File Created                                                  -- 
-- Additional Comments:                                                          -- 
-----------------------------------------------------------------------------------
--                                                                               --
--                           Character Decoder                                   --
--                                                                               --
-- Purpose : Reconstruct the original EF9345 character sets and associated       --
--           display attributes.                                                 --
--                                                                               --
-- Character ROM Organization                                                    --
--                                                                               --
-- AROMChar1 contains the G0 and G10 character sets:                             --
--                                                                               --
--                 +-------------------+                                         --
--                 | G0 Character Set  |  $000 - $4FF                            --
--                 +-------------------+                                         --
--                 | G10 Character Set |  $500 - $77F                            --
--                 +-------------------+                                         --
--                                                                               --
-- AROMChar0 contains the G11 and G20 character sets:                            --
--                                                                               --
--                 +-------------------+                                         --
--                 | G11 Character Set |  $000 - $13F                            --
--                 +-------------------+                                         --
--                 | G20 Character Set |  $140 - $18F                            --
--                 +-------------------+                                         --
--                 | Reconstruction    |  $190                                   --
--                 | Mask              |                                         --
--                 +-------------------+                                         --
--                                                                               --
-- Character Reconstruction                                                      --
--                                                                               --
-- The G0 character set is entirely stored in AROMChar1.                         --
--                                                                               --
-- The G10 character set is only partially stored (characters $40-$FF).          --
-- Characters below $40 are reconstructed by combining the corresponding         --
-- character from the upper part of the G10 table with the reconstruction mask   --
-- stored in AROMChar0.                                                          --
--                                                                               --
-- Example:                                                                      --
--                                                                               --
--     Character($FF) AND Mask                                                   --
--                                                                               --
-- The G11 character set is fully defined.                                       --
-- The G21 character set is reconstructed from the G0 character set.             --
-- The G20 character set is fully defined.                                       --
--                                                                               --
-- Character Attributes                                                          --
--                                                                               --
-- Negative            : Video inversion.                                        --
-- Blink               : Enables character blinking when PATBlink is active.     --
-- Conceal             : Hides the character when PATConceal is active.          --
-- UserBichCharacter   : Selects a user-defined bichrome character.              --
-- UserQuadriCharacter : Selects a user-defined quadrichrome character.          --
-- Index               : Character line index used to address the ROMs.          --
-- DisplayCursor       : Enables hardware cursor display.                        --
-- CursorMode          : Selects the hardware cursor rendering mode.             --
--                                                                               --
-----------------------------------------------------------------------------------
library IEEE;
use ieee.std_logic_1164.all;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use IEEE.numeric_std.ALL;
use work.EF9345_Defines.all;

entity CharactersDecoder is
    Port ( Clk           : in  STD_LOGIC;
           Negative      : in  STD_LOGIC;
           FlashReverse  : in  STD_LOGIC; -- 80 columns: reverse attribute (flash phase only)
           Blink         : in  STD_LOGIC;
           PATBlink      : in  STD_LOGIC;
           PATConceal    : in  STD_LOGIC;
           DisplayCursor : in  STD_LOGIC; -- Cursor validation       
           CursorMode    : in  STD_LOGIC_VECTOR (1 downto 0);  -- Cursor type
           Index         : in  STD_LOGIC_VECTOR (3 downto 0);
           R1            : in  STD_LOGIC_VECTOR (7 downto 0);
           R2            : in  STD_LOGIC_VECTOR (7 downto 0);
		   Complement    : out STD_LOGIC; -- Request for additional character information
		   Overlay       : out STD_LOGIC; -- Video overlay
		   Qout          : out STD_LOGIC_VECTOR (7 downto 0) 
         );
end CharactersDecoder;

architecture Behavioral of CharactersDecoder is

-- ALIAS DECLARATIONS
alias Conceal           : std_logic is R2(2); -- Masking
alias CharSet           : std_logic_vector(2 downto 0) is R2(6 downto 4);
alias UserCharacter     : std_logic_vector(1 downto 0) is R2(7 downto 6); -- User character
alias CursorFixed       : std_logic is CursorMode(0); -- Cursor type: complements or underlines the character
alias CursorFlash       : std_logic is CursorMode(1); -- Blinking or steady cursor.

-- SIGNAL DECLARATIONS
signal Test             : std_logic;
signal Mask             : std_logic;
signal Blinking         : std_logic; -- Cursor blinking, 1 Hz
signal BlinkingChar     : std_logic; -- Character flashing, 0.5 Hz
signal Underlinecursor  : std_logic; -- Cursor underline
signal CntBlinking      : std_logic_vector(1 downto 0) := "00";
signal CharacterSet     : std_logic_vector(2 downto 0);
signal AROM0            : std_logic_vector(4 downto 0);
signal AROM1            : std_logic_vector(6 downto 0);
signal QOut_GraphicSet  : std_logic_vector(7 downto 0);
signal QOut_Underline   : std_logic_vector(7 downto 0);
signal Qout_Attribut    : std_logic_vector(7 downto 0);
signal ROM0Address      : std_logic_vector(8 downto 0);
signal ROM1Address      : std_logic_vector(10 downto 0);

-- Blinking counter
signal Cnt              : integer range 0 to BlinkTempo;

-- ROM0/ROM1
signal QChar0           : std_logic_vector(7 downto 0);
signal QChar1           : std_logic_vector(7 downto 0);
signal AROMChar0        : std_logic_vector(8 downto 0);
signal AROMChar1        : std_logic_vector(10 downto 0);

begin

-------------------------------------------------
--
-- G0/G10 ROM (ROMCHAR0, 2 KB, block RAM)
-- G0 : $000-$4FF, G10 : $500-$77F
-- Addressed by AROMChar1, output QChar1
--
-------------------------------------------------
ROM0 : entity work.ROMCHAR0
 PORT MAP
  ( CLK  => Clk,
    DO   => QChar1,  
    ADDR => AROMChar1 
  );
 
-------------------------------------------------
--
-- G11/G20/G21 ROM (ROMCHAR1, 512 bytes, logic)
-- G11 : $000-$13F, G20 accents : $140,
-- G21 accents : $168, G10 mask : $190
-- Addressed by AROMChar0, output QChar0
--
-------------------------------------------------
ROM1 : entity work.ROMCHAR1
 PORT MAP
  ( CLK  => Clk,
    DATA => QChar0,  
    ADDR => AROMChar0
  );
  
--------------------------------------------------------------------------
-- Blinking clocks.                                                     --
-- Cnt counts 0.5 s; CntBlinking is incremented at each 0.5 s step.     --
--   CntBlinking(0) : period 1 s (1 Hz)   -> flashing cursor            --
--   CntBlinking(1) : period 2 s (0.5 Hz) -> flashing characters        --
-- Datasheet: cursor flash 50% / 50%, 1 Hz (MAT(4:6), page 13);         --
-- character flash 50% / 50%, 0.5 Hz (PAT6, pages 13, 24 and 31).       --
--------------------------------------------------------------------------
process(Clk)
begin
  if rising_edge(Clk) then
    if (Cnt=BlinkTempo) then
      CntBlinking <= CntBlinking + 1;
      Cnt <= 0;
    --
    else
      Cnt <= Cnt + 1;
    end if;
  end if;
end process;

-- Blinking: 1 Hz for the cursor, 0.5 Hz for the characters
Blinking     <= CntBlinking(0);
BlinkingChar <= CntBlinking(1);

----------------
--    MUX     --
----------------
process(CharSet)
begin
  case CharSet is
    when G0|G0Underlining => 
      CharacterSet <= G0;
    --
    when G10  =>      
      CharacterSet <= G10;  
     --
    when G11  =>      
      CharacterSet <= G11; 
    --
    when G20|G20Underlining  =>      
      CharacterSet <= G20; 
    --
    when others  =>      
      CharacterSet <= G21;     
  end case;
end process;

----------------------------------------------------------------------------------------
-- ROM address generation.                                                            --
-- Multiplication by 10 is performed using shifts as follows:                         --
-- 10 x AROM0 = AROM0 x (2 + 8) = 2 x AROM0 + 8 x AROM0                               --
-- Multiplication by 2 is implemented as a one-bit left shift,                        --
-- while multiplication by 8 is implemented as a three-bit left shift.                --
-- Since the FPGA provides dedicated hardware multipliers, they are used instead.     --
-- AROMChar0 <= (AROM0&"000")+(AROM0&'0')+ Index + ROM0Address;                       --
-- AROMChar1 <= (AROM1&"000")+(AROM1&'0')+ Index + ROM1Address;                       --
----------------------------------------------------------------------------------------
process(Index, ROM0Address, ROM1Address, AROM0, AROM1)
variable A : unsigned(4 downto 0);
variable B : unsigned(4 downto 0);
variable C : unsigned(8 downto 0); 
variable D : unsigned(10 downto 0);
begin
 A := unsigned('0'&Index) + unsigned('0'&ROM0Address(3 downto 0));
 B := unsigned('0'&Index) + unsigned('0'&ROM1Address(3 downto 0));
 
 C := unsigned(ROM0Address(8 downto 5))&A;
 D := unsigned(ROM1Address(10 downto 5))&B;
 
 AROMChar0 <= (AROM0*"1010") + std_logic_vector(C);
 AROMChar1 <= (AROM1*"1010") + std_logic_vector(D);
end process;

-------------------------------------------------------------
-- Calculation of addresses for the various character sets --
-- Management of underline and masking flags               --
-------------------------------------------------------------
process(Clk)
variable Cursor : std_logic;
begin
  if rising_edge(CLk) then
    ----------------------------------------------
    -- Calculation of the ROM1 character offset --
    ----------------------------------------------
    if (CharacterSet=G0) then
      AROM1 <= R1(6 downto 0);
     -- Address G20/G21
    elsif (CharacterSet=G20 or CharacterSet=G21) then
      AROM1 <= (("00"&R1(4 downto 0))+ "1100000"); 
    else  
      AROM1 <= '0'&R1(5 downto 0); 
    end if;
    
    ----------------------------------------------
    -- Calculation of the ROM0 character offset --
    ----------------------------------------------
    if (CharacterSet=G11) then
      AROM0 <= R1(4 downto 0);
    -- Address G20/G21
    elsif (CharacterSet=G20 or CharacterSet=G21) then    
      AROM0 <= "000"&R1(6 downto 5);
    -- Address 0x000h
    else
      AROM0 <= (others=>'0');
    end if;
    
    ----------------------------------------
    -- Address of the ROM1 character set  --
    ----------------------------------------
    -- Address 0x500h   
    if (CharacterSet=G10 or CharacterSet=11) then
      ROM1Address <= G10_Address;
    -- Address 0x000h  
    else 
      ROM1Address <= G0_Address;
    end if;
    
    ----------------------------------------
    -- Address of the ROM0 character set  --
    ----------------------------------------
    -- Address 0x000h 
    case CharacterSet is
      when G11 =>
        ROM0Address <= G11_Address;
      -- Address 0x140h
      when G20 =>
        ROM0Address <= G20_LAddress;
      -- Address 0x168h
      when G21 =>
        ROM0Address <= G20_HAddress;
      -- Address 0x190h
      when others =>   
        ROM0Address <= Mask_Address; 
    end case;
    
    -- G10 graphic mask
    if (R1(6)=INACTIF and CharacterSet=G10) then
      Mask <= ACTIF;
    -- No mask
    else
      Mask <= INACTIF; 
    end if;

    -- Underline  
    if (Test=ACTIF) then   
      QOut_Underline <= x"FF"; -- Underline activated
    -- Underline disabled
    else
      QOut_Underline <= QOut_GraphicSet;
    end if; 


    -- Blinking enabled
	if (CursorFlash=CursorBlinking and Blinking=ACTIF) then
	  Cursor := ACTIF;
	-- No blinking 
	elsif (CursorFlash=CursorNotBlink) then
	  Cursor := ACTIF;
	-- No underline 
	else
	  Cursor := INACTIF;
	end if;
	
	-- Cursor must be displayed ?
    if (DisplayCursor=ACTIF) then
      -- Cursor complement signal
      if (CursorFixed=FixedComplemented) then
        Complement <= Cursor;
      -- Cursor underline
      elsif(Index="1001") then
        Underlinecursor <= Cursor; 
      --
      else
        Underlinecursor <= INACTIF; 
      end if; 
    --
    else
      Underlinecursor <= INACTIF;
      Complement      <= INACTIF;
    end if;	
  end if;
end process;

Test <= ACTIF when(CharSet(0)=ACTIF and (Index="1001") and (CharSet=G0Underlining or CharSet=G20Underlining or CharSet=G21Underlining)) else
        INACTIF;

-- Underline  
Qout_Attribut <= not(QOut_Underline) when(Negative=ACTIF) else  
                 QOut_Underline; 

-----------------------------------------------------------------------------------              
-- Qout is the formatted character output signal.                                --
-- When UserQuadriCharacter is asserted, the user-defined character is a         --
-- quadrichrome character, and no formatting is applied.                         --
-- When UnderlineCursor is asserted, the cursor is displayed with an underline.  --  
-----------------------------------------------------------------------------------  
--                                                                               --
-- Conceal and flash (datasheet, "Displaying the Attributes", pages 24 and 31)   --
--  - the attributes are processed in this order: underline, flash, conceal,     --
--    colour, negative. Conceal and the off phase of flash force the background  --
--    on the whole cell BEFORE the negative attribute: a concealed or blanked    --
--    negative character is therefore a negative space, i.e. a full cell of its  --
--    foreground colour (x"FF" here, since negative inverts the dots);           --
--  - "the phase depends on the negative attribute": negative characters flash   --
--    in opposite phase to normal ones.                                          --
-- In 80 columns, reverse is done by swapping the colours in R3 (Negative = 0),  --
-- so the blank line is already right; only the phase needs FlashReverse.        --
-----------------------------------------------------------------------------------
process(R1, Underlinecursor, Conceal, PATConceal, UserCharacter, PATBlink, Blink, BlinkingChar,
        Qout_Attribut, Negative, FlashReverse)
type t_Q is array (0 to 4) of std_logic_vector(7 downto 0);
variable Q          : t_Q;
variable i          : integer range 0 to 4;
variable BlankLine  : std_logic_vector(7 downto 0);
variable FlashOff   : std_logic;
begin
  -- Blank line, processed before the negative attribute
  if (Negative=ACTIF) then
    BlankLine := not BlinkMask40;
  else
    BlankLine := BlinkMask40;
  end if;

  -- Off phase of a flashing character: opposite phase for negative characters
  FlashOff := BlinkingChar xor (Negative or FlashReverse);

  Q(0) := x"FF";
  Q(1) := BlankLine;
  Q(2) := R1(1)&R1(0)&R1(3)&R1(2)&R1(5)&R1(4)&R1(7)&R1(6);
  Q(3) := BlankLine;
  Q(4) := Qout_Attribut;
  
  if(Underlinecursor=ACTIF) then
    i := 0;
  --
  elsif(Conceal=ACTIF and PATConceal=ACTIF) then
    i:= 1;
  --   
  elsif(UserCharacter=Quadrichrome) then
    i:= 2;
  --  
  -- Character flashing at 0.5 Hz (the cursor uses Blinking, 1 Hz)
  elsif(PATBlink=ACTIF and Blink=ACTIF and FlashOff=ACTIF) then
    i:= 3;  
  --
  else
    i:= 4;  
  end if;
  
QOut <= Q(i);
 
end process;

-- Video overlay
Overlay <= R2(0);

-------------------------------------------------------------------------------------
-- Generation of punctuation characters and the G10 graphic character set.         --
-- When UserBichCharacter is asserted, the user-defined character is interpreted   --
-- as a bichrome character.                                                        --
-------------------------------------------------------------------------------------
process(R1, UserCharacter, QChar0, QChar1, CharacterSet, Mask, CharSet)
type t_Q is array (0 to 4) of std_logic_vector(7 downto 0);
variable Q   : t_Q;
variable G2x : std_logic_vector(1 downto 0);
variable i   : integer range 0 to 4;
begin
  G2x  := CharacterSet(2)&CharacterSet(0);
  Q(0) := R1(0)&R1(1)&R1(2)&R1(3)&R1(4)&R1(5)&R1(6)&R1(7);
  Q(1) := QChar0 and QChar1;
  Q(2) := QChar0 or  QChar1;
  Q(3) := QChar0;
  Q(4) := QChar1;
  
  if(UserCharacter=Bichrome) then
    i := 0;
  --
  elsif(CharacterSet=G10 and Mask=ACTIF) then
    i:= 1;
  -- G20 and G21 compare  
  elsif(G2x="10") then
    i:= 2;
  --  
  elsif(CharSet=G11) then  
    i:= 3;  
  --
  else
    i:= 4;  
  end if;
  
QOut_GraphicSet <= Q(i);
 
end process;

end Behavioral;




