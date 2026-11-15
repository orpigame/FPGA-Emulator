----------------------------------------------------------------------------------
-- Author: D.LAURENS 
-- 
-- Create Date:    08:07:58 03/13/2015 
-- Design Name: 
-- Module Name:    KeyboardDecoder - Behavioral 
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
-- Interface between a PS2 keyboard and the keyboard handling routine of the
-- MATRA ALICE microcomputer.
-- PORTA carries the column scan data of the keyboard matrix, and
-- the Data vector carries the resulting data.
-- Bit 1 of PORTB is also used; it handles the CTRL, SHIFT and BREAK keys.
--
-- PORTA data timing diagram.
--           --------------------------------
-- (D7) ____|                                |___________________
--      _____     ________     ____________________________________
-- (D2)      |___|        |___|
--      __________     ____________________________________________
-- (D0)           |___|
--      ______________     ________________________________________
-- (D1)               |___|
--      ______________________     ________________________________
-- (D3)                       |___|
--      __________________________     _____________________________
-- (D4)                           |___|
--      ______________________________     _________________________
-- (D5)                               |___|
--      __________________________________     _____________________
-- (D6)                                   |___|
--
-- The rising edge of D7 signals the start of a keyboard scan phase. The first
-- falling edge of D2 is used to determine the state of the
-- BREAK key.
-- The BREAK key must be held down during the whole low state of D2 in order to
-- be taken into account. Bit 1 of PORTB is driven low during this whole period, thus
-- indicating that the BREAK key is pressed.
-- If the BREAK key is not pressed, the keyboard matrix scan continues
-- through D0..D6, driving each bit to zero in turn. This scan
-- determines the key possibly pressed, according to the ROW and LINE signals.
--  
-- SHIFT and CONTROL are handled after the key scan. If one of these
-- keys is detected, bits D0 and D7 are successively driven low. Depending on
-- the state of bit 1 of PORTB, the CTRL or SHIFT key can be identified.
--
-- SHIFT/CONTROL key timing diagram
--
--      ______________________________     ____________________
-- (D6)                               |___|      
--      ____________________________________   ________________
-- (D0)                                     |_|
--      _________________________________________   ________________
-- (D7)                                          |_|

-- The D0 pulse selects the column of the CONTROL key; if it
-- is pressed, the routine exits, otherwise D7 is scanned to
-- determine the state of the SHIFT key.

-- Keyboard key mapping table
--
--       | Column (PORTA)                                  | Byte code
--       |    0  |  1  |  2  |  3  |  4  |  5  |  6  |  7  |      |
-- ------|-------|-----|-----|-----|-----|-----|-----|-----|------|-----------
-- bit 0 |  @    |  Q  |  B  |  C  |  D  |  E  |  F  |  G  |  FE  |  11111110
-- bit 1 |  H    |  I  |  J  |  K  |  L  |  ,  |  N  |  O  |  FD  |  11111101
-- bit 2 |  P    |  A  |  R  |  S  |  T  |  U  |  V  |  Z  |  FB  |  11111011
-- bit 3 |  X    |  Y  |  W  |  -  |  -  |  -  | ENT | SPC |  F7  |  11110111
-- bit 4 |  0    |  1  |  2  |  3  |  4  |  5  |  6  |  7  |  EF  |  11101111
-- bit 5 |  8    |  9  |  )  |  M  |  ;  |  =  |  :  |  !  |  DF  |  11011111
-- bit 6 | CTRL  |  -  | BRK |     |     |     |     | SHT |  BF  |  10111111
-- ------|-------|-----|-----|-----|-----|-----|-----|-----|------|-----------
-- bit 7 |   -   |  -  |  -  |  -  |  -  |  -  |  -  |  -  |      |  11111111
--
--------------------------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.define.all;

entity KeyboardDecoder is
    Port ( Clk      : in  STD_LOGIC;
           Reset    : in  STD_LOGIC;
           Rw       : in  STD_LOGIC;
		   ps2_new  : in  STD_LOGIC;
           Mode     : in  STD_LOGIC;   
           Key_cs   : in  STD_LOGIC;
           SHIFT    : inout STD_LOGIC;
		   ps2_code : in  STD_LOGIC_VECTOR (7 downto 0);
		   PORTA    : in  STD_LOGIC_VECTOR (7 downto 0);
           Data     : out STD_LOGIC_VECTOR (5 downto 0)
          );
end KeyboardDecoder;

architecture Behavioral of KeyboardDecoder is

signal BreakCode      : boolean;   -- Key released flag
signal MakeCode       : boolean;   -- Key pressed flag
signal Spc_CTRL       : boolean;   -- CONTROL key flag
signal Spc_SHIFT      : boolean;   -- SHIFT key flag
signal Spc_BREAK      : boolean;   -- BREAK key flag
signal Int_SHIFT      : std_logic; -- Special key enable flag

signal Line           : std_logic_vector(5 downto 0);  -- Line counter
signal Latch_ps2_code : std_logic_vector(7 downto 0);  -- Latched ScanCode

signal Row : integer range 0 to 8; -- Column counter

 -- BREAK, SHIFT and CONTROL key ScanCodes
constant BREAK_SCANCCODE : std_logic_vector(7 downto 0) := x"76"; -- BREAK key ScanCode
constant SHIFT_SCANCCODE : std_logic_vector(7 downto 0) := x"12"; -- SHIFT key ScanCode
constant CTRL_SCANCCODE  : std_logic_vector(7 downto 0) := x"14"; -- CONTROL key ScanCode
constant LEFT_SCANCCODE  : std_logic_vector(7 downto 0) := x"6B"; -- LEFT key ScanCode
constant RIGHT_SCANCCODE : std_logic_vector(7 downto 0) := x"74"; -- RIGHT key ScanCode
constant UP_SCANCCODE    : std_logic_vector(7 downto 0) := x"75"; -- UP key ScanCode
constant DOWN_SCANCCODE  : std_logic_vector(7 downto 0) := x"72"; -- DOWN key ScanCode
constant BACK_SCANCCODE  : std_logic_vector(7 downto 0) := x"66"; -- BACKSPACE key ScanCode
constant ENTER_SCANCCODE : std_logic_vector(7 downto 0) := x"5A"; -- ENTER key ScanCode
constant Q_SCANCCODE     : std_logic_vector(7 downto 0) := x"1C"; -- Q key ScanCode
constant S_SCANCCODE     : std_logic_vector(7 downto 0) := x"1B"; -- S key ScanCode
constant A_SCANCCODE     : std_logic_vector(7 downto 0) := x"15"; -- A key ScanCode
constant Z_SCANCCODE     : std_logic_vector(7 downto 0) := x"1D"; -- Z key ScanCode
constant W_SCANCCODE     : std_logic_vector(7 downto 0) := x"1A"; -- W key ScanCode

constant CTRL_ROW        : integer := 0; -- ROW code of the CONTROL key
constant BREAK_ROW       : integer := 2; -- ROW code of the BREAK key
constant SHIFT_ROW       : integer := 7; -- ROW code of the SHIFT key

signal Tempo             : integer range 0 to T20ms;

begin
--------------------------------------------------------------
-- Key detection, update of the                             --
-- MakeCode, BreakCode and special key flags.               --
--------------------------------------------------------------
process(Reset, Clk, ps2_new, ps2_code, BreakCode, Mode, Tempo)
begin
  if (Reset=ACTIF) then
    Spc_CTRL  <= FALSE;
    Spc_SHIFT <= FALSE;
    Spc_BREAK <= FALSE;
    MakeCode  <= FALSE;
    BreakCode <= FALSE;
 
  elsif rising_edge(Clk) then
    -- 20ms timing
    if (Tempo=T20ms) then
      if (Mode=ACTIF) then
        MakeCode <= FALSE;
      end if;
    -- Increment the timing counter
    else
      Tempo <= Tempo + 1;
    end if;
    
    -- A key has been pressed
    if (ps2_new=ACTIF) then
      -- Multiple keys are filtered, nothing is done
      -- ScanCode E0 XX.
      if (ps2_code=x"E0") then
        -- 
        if (Mode=INACTIF) then 
          MakeCode <= FALSE;
        end if;
        BreakCode <= FALSE;
     
      -- Filtering of released keys
      -- Break Code --> F0 XX (BreakCode indicating a released key)
      elsif (ps2_code=x"F0") then
        -- Released key flag
        BreakCode <= TRUE;
        -- 
        if (Mode=INACTIF) then 
          MakeCode <= FALSE;
        end if;
       
      -- BreakCode flag of the released key
      elsif (BreakCode) then
        -- Clear the special key flags
        if (ps2_code=BREAK_SCANCCODE) then
          Spc_BREAK <= FALSE;
        elsif (ps2_code=CTRL_SCANCCODE) then
          Spc_CTRL <= FALSE;
        elsif (ps2_code=SHIFT_SCANCCODE) then
          Spc_SHIFT <= FALSE;
        end if;
        BreakCode <= FALSE;
        
      -- BREAK key processing
      elsif (ps2_code=BREAK_SCANCCODE) then
        Spc_BREAK <= TRUE;
       
      -- CONTROL key processing
      elsif (ps2_code=CTRL_SCANCCODE) then
        Spc_CTRL <= TRUE;
        
      -- SHIFT key processing
      elsif (ps2_code=SHIFT_SCANCCODE) then
        Spc_SHIFT <= TRUE;
       
      -- Store the Make Code (key pressed)
      else
        Latch_ps2_code <= ps2_code; 
        -- Key activated flag
        MakeCode <= TRUE; 
        -- Restart a 20ms timing
        Tempo    <= 0;
      end if;
    end if;
  end if;
end process;

----------------------------------------------------------
--  SHIFT, CONTROL and BREAK key management             --
---------------------------------------------------------- 
process(Reset, Clk, Spc_BREAK, Spc_CTRL, Spc_SHIFT, PORTA)
begin
  if (Reset=ACTIF) then
    Int_SHIFT <= ACTIF;	

  elsif rising_edge(Clk) then
    -- BREAK key check
    if (Spc_BREAK) and (PORTA(BREAK_ROW)=INACTIF) then
      Int_SHIFT <= INACTIF;
    -- CONTROL key check
    elsif (Spc_CTRL) and (PORTA(CTRL_ROW)=INACTIF) then
      Int_SHIFT <= INACTIF;
    -- SHIFT key check
    elsif (Spc_SHIFT) and (PORTA(SHIFT_ROW)=INACTIF) then
      Int_SHIFT <= INACTIF;
    -- No key pressed
    else
      Int_SHIFT <= ACTIF;		 		 
    end if;
  end if;
end process;

---------------------------------------------------
--  Other key management                         --
--------------------------------------------------- 
process(Reset, Clk, Row, Key_cs, MakeCode, PORTA)
begin
  if (Reset=ACTIF) then
	 Data <= "111111";
    
  elsif rising_edge(Clk) then
    -- Wait for a key press
	if (MakeCode) and (Key_cs=ACTIF) then
      -- Unknown key
      if (Row=8) then
        Data <= "111111";
      -- Scan PORTA to identify the key currently pressed
	  elsif (PORTA(Row)=INACTIF) then
        -- Return the code of the identified key
	    Data <= Line;
      -- No key pressed
      else
        Data <= "111111";
      end if;
    -- No key pressed
    else
      Data <= "111111";
    end if;
  end if;
end process;

-- SHIFT key handling
SHIFT <= Int_SHIFT when (Rw=ACTIF) else 
         'Z';

        -- Keys $, H, P, X, 0 , 8, CONTROL
Row <=  0 when (Latch_ps2_code=x"5B" or Latch_ps2_code=x"33" or Latch_ps2_code=x"4D" or Latch_ps2_code=x"22" or Latch_ps2_code=x"45" or Latch_ps2_code=x"3E") else
        -- Keys Q, I, A, Y, 1, 9
        1 when (Latch_ps2_code=x"1C" or Latch_ps2_code=x"43" or Latch_ps2_code=x"15" or Latch_ps2_code=x"35" or Latch_ps2_code=x"16" or Latch_ps2_code=x"46") else
        -- Keys B, J, R, W, 2, BREAK )
        2 when (Latch_ps2_code=x"32" or Latch_ps2_code=x"3B" or Latch_ps2_code=x"2D" or Latch_ps2_code=x"1A" or Latch_ps2_code=x"1E" or Latch_ps2_code=x"4E") else -- or Latch_ps2_code=BREAK_SCANCCODE) else
        -- Keys C, K, S, nothing, 3, M
        3 when (Latch_ps2_code=x"21" or Latch_ps2_code=x"42" or Latch_ps2_code=x"1B" or Latch_ps2_code=x"26" or Latch_ps2_code=x"4C")  else
        -- Keys D, L, T, nothing, 4, ;
        4 when (Latch_ps2_code=x"23" or Latch_ps2_code=x"4B" or Latch_ps2_code=x"2C" or Latch_ps2_code=x"25" or Latch_ps2_code=x"41")  else
        -- Keys E, ,, U, nothing, 5, =
        5 when (Latch_ps2_code=x"24" or Latch_ps2_code=x"3A" or Latch_ps2_code=x"3C" or Latch_ps2_code=x"2E" or Latch_ps2_code=x"55")  else
        -- Keys F, N, V, ENTER, 6, :
        6 when (Latch_ps2_code=x"2B" or Latch_ps2_code=x"31" or Latch_ps2_code=x"2A" or Latch_ps2_code=x"5A" or Latch_ps2_code=x"36" or Latch_ps2_code=x"49")  else 
        -- Keys G, O, Z, SPACE, 7, !, SHIFT
        7 when (Latch_ps2_code=x"34" or Latch_ps2_code=x"44" or Latch_ps2_code=x"1D" or Latch_ps2_code=x"29" or Latch_ps2_code=x"3D" or Latch_ps2_code=x"4A") else
        8;

Line <= "111110" when (Latch_ps2_code=x"5B" or Latch_ps2_code=x"1C" or Latch_ps2_code=x"32" or Latch_ps2_code=x"21" or Latch_ps2_code=x"23" or Latch_ps2_code=x"24" or Latch_ps2_code=x"2B" or Latch_ps2_code=x"34") else  
        "111101" when (Latch_ps2_code=x"33" or Latch_ps2_code=x"43" or Latch_ps2_code=x"3B" or Latch_ps2_code=x"42" or Latch_ps2_code=x"4B" or Latch_ps2_code=x"3A" or Latch_ps2_code=x"31" or Latch_ps2_code=x"44") else 
        "111011" when (Latch_ps2_code=x"4D" or Latch_ps2_code=x"15" or Latch_ps2_code=x"2D" or Latch_ps2_code=x"1B" or Latch_ps2_code=x"2C" or Latch_ps2_code=x"3C" or Latch_ps2_code=x"2A" or Latch_ps2_code=x"1D") else -- or Latch_ps2_code=BREAK_SCANCCODE) else 
	    "110111" when (Latch_ps2_code=x"22" or Latch_ps2_code=x"35" or Latch_ps2_code=x"1A" or Latch_ps2_code=x"5A" or Latch_ps2_code=x"29") else 
        "101111" when (Latch_ps2_code=x"45" or Latch_ps2_code=x"16" or Latch_ps2_code=x"1E" or Latch_ps2_code=x"26" or Latch_ps2_code=x"25" or Latch_ps2_code=x"2E" or Latch_ps2_code=x"36" or Latch_ps2_code=x"3D") else 
        "011111" when (Latch_ps2_code=x"3E" or Latch_ps2_code=x"46" or Latch_ps2_code=x"4E" or Latch_ps2_code=x"4C" or Latch_ps2_code=x"41" or Latch_ps2_code=x"55" or Latch_ps2_code=x"49" or Latch_ps2_code=x"4A") else 
		"111111";

end Behavioral;
