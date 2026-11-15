----------------------------------------------------------------------------------
-- Author:       D.LAURENS
-- 
-- Create Date:    08:07:58 01/27/2016 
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
-- PHILIPS VG5000 microcomputer.
-- The keyboard is scanned through the 3 least significant address bits A2..A0
-- and the data bus D7..D0.
-- After address decoding, the columns of the keyboard matrix are scanned
-- as shown below.
--
-- Keyboard column scan timing diagram
--      __________     ____________________________________________
-- (C0)           |___|
--      ______________     ________________________________________
-- (C1)               |___|
--      ______________________     ________________________________
-- (C2)                       |___|
--      __________________________     _____________________________
-- (C3)                           |___|
--      ______________________________     _________________________
-- (C4)                               |___|
--      __________________________________     _____________________
-- (C5)                                   |___|
--      ______________________________________     _________________
-- (C6)                                       |___|
--      __________________________________________     _____________
-- (C7)                                           |___|
--
-- C7..C0 are the columns; they are scanned successively according to the values
-- of A2..A0.
--
-- During the column scan, the RD_N read signal is driven low in order to
-- read the LINE vector data. This vector provides the Z80 with the HEX code
-- of the expected key, according to the key pressed on the PS2 keyboard.
--
-- Specific processing is applied to the so-called "SPECIAL" keys, which is the case
-- for the CONTROL and SHIFT keys.
--
-- Pressing the CONTROL and BREAK keys simultaneously performs a RESET of the VG5000.
-- This reset is achieved by driving the NMI_n interrupt line low
-- for a period of 103us.

-- Keyboard key mapping table
--
--     | 
--     | L
--     | I
--     | N
--     | E
--     |
--     |           COLUMN
--     --------------------------------->
--
--                                                                     
--  D7..D0 |   7   |   6   |   5   |   4   |   3   |   2   |   1   |   0   | A2..A0 
-- --------|-------|-------|-------|-------|-------|-------|-------|-------|-------
-- Col 0   |  INSL | CTRL  |  FB   |  FD   |  FG   | SHIFT |       |  EFF  |  000
-- Col 1   |   A   |  FH   |  ENT  |       |  CAPS |  ESP  |   Q   |  RUN  |  001
-- Col 2   |   Z   |   :   |   1   |   B   |   V   |   C   |   X   |   W   |  010
-- Col 3   |   ;   |   2   |   6   |   5   |   4   |   3   |   E   |   S   |  011
-- Col 4   |   P   |   O   |   I   |   U   |   G   |   F   |   *   |   /   |  100
-- Col 5   |   9   |   8   |   7   |   ,   |   ..  |   ]   |   0   |       |  101
-- Col 6   |   D   |  PRT  |   <   |   Y   |   T   |   R   |   +   |   -   |  101
-- Col 7   |   M   |   L   |   K   |   H   |   J   |   N   |  EFFL |   =   |  111
-----------------------------------------------------------------------------------
--         |   FE  |   FD  |   FB  |   F7  |   EF  |   DF  |   BF  |   7F  | HEX code
 
---------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.define.all;

entity KeyboardDecoder is
    Port ( Clk        : in  STD_LOGIC;
           Reset      : in  STD_LOGIC;
		   RD_n       : in  STD_LOGIC;                    -- Read request
		   ps2_new    : in  STD_LOGIC;                    -- A key has been pressed/released
		   A          : in  STD_LOGIC_VECTOR(2 downto 0); -- Keyboard scan
		   ps2_code   : in  STD_LOGIC_VECTOR(7 downto 0); -- PS2 key code
		   Hard_Rst_n : out STD_LOGIC;                    -- RESET request
           Data       : out STD_LOGIC_VECTOR(7 downto 0)  -- Data bus D7..D0
          );
end KeyboardDecoder;

architecture Behavioral of KeyboardDecoder is

signal Spc_BREAK           : std_logic; -- BREAK key flag
signal BreakCode           : boolean;   -- Key released flag
signal MakeCode            : boolean;   -- Key pressed flag
signal Spc_CTRL            : boolean;   -- CONTROL key flag
signal Spc_SHIFT           : boolean;   -- SHIFT key flag

signal Row                 : std_logic_vector(3 downto 0);  -- Column counter
signal Line                : std_logic_vector(7 downto 0);  -- Line counter
signal Latch_ps2_code      : std_logic_vector(7 downto 0);  -- Latched ScanCode

-- System key ScanCode
constant BREAK_SCANCCODE   : std_logic_vector(7 downto 0) := x"76"; -- BREAK key ScanCode
constant SHIFT_SCANCCODE   : std_logic_vector(7 downto 0) := x"12"; -- SHIFT key ScanCode
constant CTRL_SCANCCODE    : std_logic_vector(7 downto 0) := x"14"; -- CONTROL key ScanCode
constant INSER_SCANCCODE   : std_logic_vector(7 downto 0) := x"70"; -- INSERT key ScanCode
constant SUPPR_SCANCCODE   : std_logic_vector(7 downto 0) := x"71"; -- DELETE key ScanCode
constant DEBUT_SCANCCODE   : std_logic_vector(7 downto 0) := x"6C"; -- HOME key ScanCode
constant CAPS_SCANCCODE    : std_logic_vector(7 downto 0) := x"58"; -- CAPSLOCK key ScanCode

-- Arrow key ScanCodes
constant U_ARROW_SCANCCODE : std_logic_vector(7 downto 0) := x"75"; -- Up arrow ScanCode
constant D_ARROW_SCANCCODE : std_logic_vector(7 downto 0) := x"72"; -- Down arrow ScanCode
constant R_ARROW_SCANCCODE : std_logic_vector(7 downto 0) := x"74"; -- Right arrow ScanCode
constant L_ARROW_SCANCCODE : std_logic_vector(7 downto 0) := x"6B"; -- Left arrow ScanCode

-- Line address of the special keys
constant LineCtrl          : std_logic_vector(7 downto 0) := "10111111"; -- CONTROL key
constant LineShift         : std_logic_vector(7 downto 0) := "11111011"; -- SHIFT key

-- Signals for the RESET generation
signal TOP                 : std_logic;
signal STEP                : std_logic :=INACTIF;
signal fm                  : std_logic_vector(1 downto 0) :="00";
signal Cnt                 : integer range 0 to TempoInt; -- Interrupt timing
begin
---------------------------------------------
-- Key detection and update of the         --
-- MakeCode, BreakCode and special key     --
-- flags.                                  --
-- Key encoding:                           --
-- SCANCODE F0 SCANCODE                    --
-- E0 SCANCODE E0 F0 SCANCODE              --
-- Ex: Key A  pressed  1C                  --
--     Key A  released F0 1C               --
--     Key <- pressed  E0 1F               -- 
--     Key <- released E0 F0 1F            -- 
---------------------------------------------
process(Reset, Clk, ps2_new, ps2_code, BreakCode)
begin
  if (Reset=ACTIF) then
    Spc_BREAK <= INACTIF;  
    Spc_CTRL  <= FALSE;
    Spc_SHIFT <= FALSE;
    MakeCode  <= FALSE;
    BreakCode <= FALSE;
 
  elsif rising_edge(Clk) then
    if (ps2_new=ACTIF) then
      -- Special scancode processing
      -- ScanCode E0 XX.
      if (ps2_code=x"E0") then
        MakeCode  <= FALSE;
        BreakCode <= FALSE;
     
      -- Filtering of released keys
      -- Break Code --> F0 XX (BreakCode indicating a released key)
      elsif (ps2_code=x"F0") then
        -- Released key flag
        MakeCode  <= FALSE;
        BreakCode <= TRUE;
       
      -- BreakCode flag of the released key
		-- All multi-byte keys are filtered, except the arrow keys
      elsif (BreakCode) then
        -- Clear the special key flags
        if (ps2_code = BREAK_SCANCCODE) then
          Spc_BREAK <= INACTIF;
        elsif (ps2_code = CTRL_SCANCCODE) then
          Spc_CTRL <= FALSE;
        elsif (ps2_code = SHIFT_SCANCCODE) then
          Spc_SHIFT <= FALSE;
        end if;
        BreakCode <= FALSE;
	 
      -- BREAK key processing
      elsif (ps2_code=BREAK_SCANCCODE) then
        Spc_BREAK <= ACTIF;

      -- CONTROL key processing
      elsif (ps2_code=CTRL_SCANCCODE) then
        Spc_CTRL <= TRUE;
        
      -- SHIFT key processing
      elsif (ps2_code=SHIFT_SCANCCODE) then
        Spc_SHIFT <= TRUE;
     
      -- Store the Make Code (key pressed)
      else
        Latch_ps2_code <= ps2_code;
        MakeCode       <= TRUE;
      end if;
    end if;
  end if;
end process;

---------------------------------------------------
-- Key management
--------------------------------------------------- 
process(Reset, Clk, RD_n, MakeCode, Spc_CTRL, Spc_SHIFT,
        Spc_BREAK, Row, A)
begin
  if (Reset=ACTIF) then
	 Data  <= (others=>'1');
  -- Clock rising edge
  elsif rising_edge(Clk) then
    -- Wait for a key read
	if (RD_n=INACTIF) then
      -- Software RESET handling: the CONTROL and ESCAPE keys must
      -- both be pressed.
      if (Spc_BREAK=ACTIF) and (Spc_CTRL) and (A="000") then
        Data  <= LineCtrl;
      -- If MakeCode is ACTIVE, a key has been pressed
      elsif (MakeCode) then
        -- CONTROL key processing
        if (Spc_CTRL) and (A="000") then
          Data <= LineCtrl;
        -- SHIFT key processing
        elsif (Spc_SHIFT) and (A="000") then
          Data <= LineShift;
        -- Unknown key
        elsif(Row="1111") then
          Data <= (others=>'1');
        -- Scan the current address using the column addressing
        elsif (A=Row(2 downto 0)) then
          -- Return the code of the identified key
	      Data <= Line;
        -- No key pressed
        else
          Data <= (others=>'1');
        end if;
	  -- No key pressed
	  else
        -- No key pressed
		Data  <= (others=>'1');
	  end if;
	-- End of keyboard scan
	else
      -- No key pressed
      Data <= (others=>'1');
    end if;
  end if;
end process;
    
-- Detection of the rising edge of the RESET request signal
process(Clk, Spc_BREAK)
begin
  if rising_edge(Clk) then
    fm <= fm(0)&Spc_BREAK;
  end if;
end process;

-- TOP is active when the edge is detected
TOP <= ACTIF when(fm="01") else 
       INACTIF;

-----------------------------------------------
-- RESET signal generation.                  --
-- RESET is held low for                     --
-- 103us.                                    --
-----------------------------------------------
process(Clk, TOP, STEP, Cnt)
begin
  -- Clock rising edge
  if rising_edge(clk) then
    if (STEP=INACTIF) then
      Hard_Rst_n <= ACTIF;
      Cnt        <= 0;
      -- The RESET request TOP
      -- has been detected.
      if (TOP=ACTIF) then
        STEP <= ACTIF;
      end if;
    -- Hold the signal low
    -- for 103us.
    else
      Hard_Rst_n <= INACTIF;  
      -- 103us reached
      if (Cnt=TempoInt) then
        STEP <= INACTIF; 
      else
        Cnt <= Cnt + 1;
      end if;        
    end if;  
  end if;
end process;


-- Keyboard column addressing
        -- Keys INSL, CTRL, Down arrow, Right arrow, Left arrow, SHIFT, NOTHING, EFFE
Row <=  "0000" when (Latch_ps2_code=INSER_SCANCCODE                                       or Latch_ps2_code=D_ARROW_SCANCCODE             or Latch_ps2_code=R_ARROW_SCANCCODE   or Latch_ps2_code=L_ARROW_SCANCCODE                                                                                   or Latch_ps2_code=DEBUT_SCANCCODE) else
        -- Keys A, Up arrow, ENTER, NOTHING, CAPSLOCK, SPACE, Q, RUN
        "0001" when (Latch_ps2_code=x"15"            or Latch_ps2_code=U_ARROW_SCANCCODE  or Latch_ps2_code=x"5A"                                                               or Latch_ps2_code=CAPS_SCANCCODE      or Latch_ps2_code=x"29"                     or Latch_ps2_code=x"1C"             or Latch_ps2_code=x"0D") else
        -- Keys Z, :, 1, B, V, C, X, W
        "0010" when (Latch_ps2_code=x"1D"            or Latch_ps2_code=x"49"              or Latch_ps2_code=x"16"                         or Latch_ps2_code=x"32"               or Latch_ps2_code=x"2A"               or Latch_ps2_code=x"21"                     or Latch_ps2_code=x"22"             or Latch_ps2_code=x"1A") else 
        -- Keys ;, 2, 6, 5, 4, 3, E, S
        "0011" when (Latch_ps2_code=x"41"            or Latch_ps2_code=x"1E"              or Latch_ps2_code=x"36"                         or Latch_ps2_code=x"2E"               or Latch_ps2_code=x"25"               or Latch_ps2_code=x"26"                     or Latch_ps2_code=x"24"             or Latch_ps2_code=x"1B")  else
        -- Keys P, O, I, U, G, F, *, /
	    "0100" when (Latch_ps2_code=x"4D"            or Latch_ps2_code=x"44"              or Latch_ps2_code=x"43"                         or Latch_ps2_code=x"3C"               or Latch_ps2_code=x"34"               or Latch_ps2_code=x"2B"                     or Latch_ps2_code=x"5D"             or Latch_ps2_code=x"52" )  else
        -- Keys 9, 8, 7, comma, colon, ], 0
        "0101" when (Latch_ps2_code=x"46"            or Latch_ps2_code=x"3E"              or Latch_ps2_code=x"3D"                         or Latch_ps2_code=x"3A"               or Latch_ps2_code=x"5B"               or Latch_ps2_code=x"4A"                     or Latch_ps2_code=x"45")                                      else
        -- Keys D, PRT, <, Y, T, R, +, -
        "0110" when (Latch_ps2_code=x"23"            or Latch_ps2_code=x"2F"              or Latch_ps2_code=x"61"                         or Latch_ps2_code=x"35"               or Latch_ps2_code=x"2C"               or Latch_ps2_code=x"2D"                     or Latch_ps2_code=x"55"             or Latch_ps2_code=x"4E")  else 
        -- Keys M, L, K, H, J, N, EFF(DELETE), =
        "0111" when (Latch_ps2_code=x"4C"            or Latch_ps2_code=x"4B"              or Latch_ps2_code=x"42"                         or Latch_ps2_code=x"33"               or Latch_ps2_code=x"3B"               or Latch_ps2_code=x"31"                     or Latch_ps2_code=SUPPR_SCANCCODE   or Latch_ps2_code=x"54")  else
        -- Unknown key
        "1111";
  
     
		  
-- Line addressing
		                   --         Line  0                      Line   1                            Line   2               Line   3              Line   4                  Line  5              Line  6                  Line  7                                                                        
Line <= "01111111" when (Latch_ps2_code=INSER_SCANCCODE   or Latch_ps2_code=x"15"             or Latch_ps2_code=x"1D" or Latch_ps2_code=x"41" or Latch_ps2_code=x"4D" or Latch_ps2_code=x"46" or Latch_ps2_code=x"23" or Latch_ps2_code=x"4C") else  
        "10111111" when (                                    Latch_ps2_code=U_ARROW_SCANCCODE or Latch_ps2_code=x"49" or Latch_ps2_code=x"1E" or Latch_ps2_code=x"44" or Latch_ps2_code=x"3E" or Latch_ps2_code=x"2F" or Latch_ps2_code=x"4B") else 
        "11011111" when (Latch_ps2_code=D_ARROW_SCANCCODE or Latch_ps2_code=x"5A"             or Latch_ps2_code=x"16" or Latch_ps2_code=x"36" or Latch_ps2_code=x"43" or Latch_ps2_code=x"3D" or Latch_ps2_code=x"61" or Latch_ps2_code=x"42") else 
	    "11101111" when (Latch_ps2_code=R_ARROW_SCANCCODE                                     or Latch_ps2_code=x"32" or Latch_ps2_code=x"2E" or Latch_ps2_code=x"3C" or Latch_ps2_code=x"3A" or Latch_ps2_code=x"35" or Latch_ps2_code=x"33") else 
        "11110111" when (Latch_ps2_code=L_ARROW_SCANCCODE or Latch_ps2_code=CAPS_SCANCCODE    or Latch_ps2_code=x"2A" or Latch_ps2_code=x"25" or Latch_ps2_code=x"34" or Latch_ps2_code=x"5B" or Latch_ps2_code=x"2C" or Latch_ps2_code=x"3B") else 
        "11111011" when (                                    Latch_ps2_code=x"29"             or Latch_ps2_code=x"21" or Latch_ps2_code=x"26" or Latch_ps2_code=x"2B" or Latch_ps2_code=x"4A" or Latch_ps2_code=x"2D" or Latch_ps2_code=x"31") else 
        "11111101" when (                                    Latch_ps2_code=x"1C"             or Latch_ps2_code=x"22" or Latch_ps2_code=x"24" or Latch_ps2_code=x"5D" or Latch_ps2_code=x"45" or Latch_ps2_code=x"55" or Latch_ps2_code=SUPPR_SCANCCODE) else 
        "11111110" when (Latch_ps2_code=DEBUT_SCANCCODE   or Latch_ps2_code=x"0D"             or Latch_ps2_code=x"1A" or Latch_ps2_code=x"1B" or Latch_ps2_code=x"52"                         or Latch_ps2_code=x"4E" or Latch_ps2_code=x"54") else 
        "11111111";                         
    
end Behavioral;
