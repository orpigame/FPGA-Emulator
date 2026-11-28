----------------------------------------------------------------------------------
-- Engineer:       Denis Laurens
-- 
-- Create Date: 11.05.2025 12:23:47
-- Design Name: 
-- Module Name:    KeyboardDecoder - Behavioral 
-- Project Name: 
-- Target Devices: XC7A15T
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
-- DRAGON 32 microcomputer.
-- The keyboard scan is very simple; it uses 2 buses coming from PIA0.
-- PB7..PB0 is the output bus corresponding to the columns.
-- PA7..PA0 is the input bus corresponding to the rows.
-- PB scans the columns bit by bit as shown below
--
-- PORTB data timing diagram (PB7..PB0).
-- 
--      __________     _____________________________________________
-- (PB0)          |___|
--      ______________     _________________________________________
-- (PB2)              |___|
--      _____________________     __________________________________
-- (PB3)                     |___|
--      __________________________     _____________________________
-- (PB4)                          |___|
--      ______________________________     _________________________
-- (PB5)                              |___|
--      __________________________________     _____________________
-- (PB6)                                  |___|
--      _______________________________________     ________________
-- (PB7)                                       |___|
--
--                                                                     
-- PA7..PA0 |   7   |   6   |   5   |   4   |   3   |   2   |   1   |   0   | Column (PB7..PB0)
-- -------- |-------|-------|-------|-------|-------|-------|-------|-------|-------
-- Row 0    |   7   |   6   |   5   |   4   |   3   |   2   |   1   |   0   |  000
-- Row 1    |   /   |   .   |   -   |   ,   |   ;   |   :   |   9   |   8   |  001
-- Row 2    |   G   |   F   |   E   |   D   |   C   |   B   |   A   |   @   |  010
-- Row 3    |   O   |   N   |   M   |   L   |   K   |   J   |   I   |   H   |  011
-- Row 4    |   W   |   V   |   U   |   T   |   S   |   R   |   Q   |   P   |  100
-- Row 5    | SPACE | RIGHT | LEFT  | DOWN  |   UP  |   Z   |   Y   |   X   |  101
-- Row 6    | SHIFT |  N/C  |  N/C  |  N/C  |  N/C  | BREAK |  CLR  |  ENT  |  101
-- Row 7    |                          NOT USED                             |  
-----------------------------------------------------------------------------------
--
-- Then, when a key is pressed, PORTA, which is an input, identifies
-- which key is currently pressed.
-----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all;

entity KeyboardDecoder is
    Port ( Clk      : in    STD_LOGIC;
           Reset    : in    STD_LOGIC;
		   ps2_new  : in    STD_LOGIC;
           FIRE1    : in    STD_LOGIC; 
           FIRE2    : in    STD_LOGIC; 
		   PA0_OE   : in    STD_LOGIC_VECTOR (6 downto 0);
		   ps2_code : in    STD_LOGIC_VECTOR (7 downto 0);
		   Column   : in    STD_LOGIC_VECTOR (7 downto 0);
           Row      : inout STD_LOGIC_VECTOR(6 downto 0)
          );
end KeyboardDecoder;

architecture Behavioral of KeyboardDecoder is

signal BreakCode  : boolean;   -- Key released flag
signal MakeCode   : boolean;   -- Key pressed flag
signal Spc_SHIFT  : boolean;   -- SHIFT key flag
signal E0_SPC     : boolean;
signal E0_Enable  : boolean;

signal DUMMY      : std_logic_vector(6 downto 0);
signal Row_Out    : std_logic_vector(6 downto 0);
signal Key        : std_logic_vector(7 downto 0); -- Latched ScanCode
signal Row_Int    : std_logic_vector(7 downto 0); -- Column counter
signal Col_Int    : std_logic_vector(8 downto 0); -- Line counter


-- System key ScanCode
constant L_SHIFT_SCANCCODE : std_logic_vector(7 downto 0) := x"12"; -- LEFT SHIFT key ScanCode
constant R_SHIFT_SCANCCODE : std_logic_vector(7 downto 0) := x"59"; -- RIGHT SHIFT key ScanCode
constant LEFT_SCANCCODE    : std_logic_vector(7 downto 0) := x"6B"; -- LEFT key ScanCode
constant RIGHT_SCANCCODE   : std_logic_vector(7 downto 0) := x"74"; -- RIGHT key ScanCode
constant UP_SCANCCODE      : std_logic_vector(7 downto 0) := x"75"; -- UP key ScanCode
constant DOWN_SCANCCODE    : std_logic_vector(7 downto 0) := x"72"; -- DOWN key ScanCode
constant DELETE_SCANCCODE  : std_logic_vector(7 downto 0) := x"71"; -- DELETE key ScanCode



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
-- Repeated SHIFT key                      --
--     12 F0 12                            --
-- SHIFT + A keys                          --
--     12 1A                               --
-- SHIFT + A keys released                 --
--     12 1A F0 1A F0 12                   --
---------------------------------------------
process(Reset, Clk, ps2_new, ps2_code, BreakCode)
begin
  if(Reset=ACTIF) then
    Spc_SHIFT <= FALSE;
    MakeCode  <= FALSE;
    BreakCode <= FALSE;
    E0_Enable <= FALSE;
 
  elsif rising_edge(Clk) then
    if (ps2_new = ACTIF) then
      -- Special scancode processing
      -- ScanCode E0 XX.
      if (ps2_code=x"E0") then
        E0_Enable <= TRUE;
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
        if (ps2_code = L_SHIFT_SCANCCODE) then
          Spc_SHIFT <= FALSE;
        --
        elsif (ps2_code = R_SHIFT_SCANCCODE) then
          Spc_SHIFT <= FALSE;
        end if;
         
        BreakCode <= FALSE;  
        E0_Enable <= FALSE;
        
      -- Processing of keys with an E0 code
      elsif(E0_Enable) then
        if(E0_SPC) then
          Key <= ps2_code;
          -- Key active
          MakeCode <= TRUE; 
        end if;
             
      -- SHIFT key processing
      elsif (ps2_code=L_SHIFT_SCANCCODE) then
        Spc_SHIFT <= TRUE;
        
      -- SHIFT key processing
      elsif (ps2_code=R_SHIFT_SCANCCODE) then
        Spc_SHIFT <= TRUE;

      -- Other keys
      else
        -- Latch key PS2 code
        Key <= ps2_code;
        -- Key active
        MakeCode <= TRUE;
      end if;
    end if;
  end if;
end process;

---------------------------------------------------------
--                 JOY1 management                 --
--------------------------------------------------------- 
process(Reset, Clk, MakeCode)
begin
  if (Reset=ACTIF) then
	Row_Out <= (others=>'1');
  -- Clock rising edge
  elsif rising_edge(Clk) then
    -- Wait for a key read
	if (MakeCode) then
	  -- Unknown key
	  if(Col_Int="111111111") then
        -- No key pressed
		Row_Out <= (others=>'1');	  
      -- Scan the current address using the column addressing.
      -- The test of Column against x"00" is required for proper operation,
      -- because the scan alternates between Column=x"00", then
      -- a delay and Column=x"FF". This alternation starts
      -- the bit-by-bit scan that identifies the selected key.
      -- This mode of operation also debounces the keys.
      elsif(Column=Col_Int(7 downto 0)) or (Column=x"00") then
        -- Return the code of the identified key
	    Row_Out <= Row_Int(6 downto 0);
	  -- No key pressed
	  else
        -- No key pressed
		Row_Out <= (others=>'1');
	  end if;
    -- End of keyboard scan
	else
      -- No key pressed
      Row_Out <= (others=>'1');
    end if;
  end if;
end process;

-- FIRE 1
DUMMY(0) <= INACTIF when(FIRE1=INACTIF) else
            Row_Out(0);
            
-- FIRE 2
DUMMY(1) <= INACTIF when(FIRE2=INACTIF) else
            Row_Out(1);
            
-- Others
DUMMY(2) <= Row_Out(2);
DUMMY(6 downto 3) <= Row_Out(6 downto 3);

---------------------------------------------
--                                         --
-- Row Output                              --
--                                         --
---------------------------------------------
process (DUMMY, PA0_OE, Spc_SHIFT, Column)
variable count : integer;
begin
  for count in 0 to 6 loop
    if(PA0_OE(count)=INACTIF) then
      -- To handle the SHIFT key, its position is checked
      -- and the bit is reset.
      -- SHIFT is located at bit 7 of PORTB, column 6.
      if(Spc_SHIFT and Column(7)=INACTIF and Count=6) then 
        Row(6) <= INACTIF;
      --
      else
        Row(count) <= DUMMY(count);
      end if;
    --
    else
      Row(count) <= 'Z';
    end if;
  end loop;
end process;

-- Special key with an E0 code
E0_SPC <= TRUE when(ps2_code=LEFT_SCANCCODE)   else
          TRUE when(ps2_code=RIGHT_SCANCCODE)  else
          TRUE when(ps2_code=UP_SCANCCODE)     else
          TRUE when(ps2_code=DOWN_SCANCCODE)   else
          TRUE when(ps2_code=DELETE_SCANCCODE) else
          FALSE;

-- QWERTY keyboard on the DRAGON 32; the A Z Q W keys are remapped to match an AZERTY keyboard
-- Row
--          Key                   7            6             5            4            3           2            1            0 
Row_Int <= "11111110" when (Key=x"3D" or Key=x"36" or Key=x"2E" or Key=x"25" or Key=x"26" or Key=x"1E" or Key=x"16" or Key=x"45") else
           -- Key                 /            .            -            ,             ;           :            9            8  
           "11111101" when (Key=x"4A" or Key=x"49" or Key=x"4E" or Key=x"3A" or Key=x"41" or Key=x"55" or Key=x"46" or Key=x"3E") else -- : --> =
           -- Key                 G            F            E            D             C           B            A            @ 
           "11111011" when (Key=x"34" or Key=x"2B" or Key=x"24" or Key=x"23" or Key=x"21" or Key=x"32" or Key=x"15" or Key=x"5B") else -- @ --> )
           -- Key                 O            N            M            L             K           J            I            H
           "11110111" when (Key=x"44" or Key=x"31" or Key=x"4C" or Key=x"4B" or Key=x"42" or Key=x"3B" or Key=x"43" or Key=x"33") else
           -- Key                 W            V            U            T             S           R            Q            P 
           "11101111" when (Key=x"1A" or Key=x"2A" or Key=x"3C" or Key=x"2C" or Key=x"1B" or Key=x"2D" or Key=x"1C" or Key=x"4D") else
           -- Key                SPACE        RIGHT        LEFT          DOWN          UP           Z            Y            X
           "11011111" when (Key=x"29" or Key=x"74" or Key=x"6B" or Key=x"72" or Key=x"75" or Key=x"1D" or Key=x"35" or Key=x"22") else
           -- Key               LSHIFT         N/C         RSHIFT           N/C       N/C         BREAK         CLR          ENT
           "10111111" when (Key=x"12" or              Key=x"59" or                           Key=x"76" or Key=x"66" or Key=x"5A") else -- CLR --> Backspace
           -- Nothing
           "11111111"; 

-- Column 
--                              Row 0        Row 1        Row 2        Row 3        Row 4        Row 5        Row 6                                                                         
Col_Int <= "101111111" when (Key=x"3D" or Key=x"4A" or Key=x"34" or Key=x"44" or Key=x"1A" or Key=x"29" or Key=x"12") else   
           "110111111" when (Key=x"36" or Key=x"49" or Key=x"2B" or Key=x"31" or Key=x"2A" or Key=x"74"             ) else 
           "111011111" when (Key=x"2E" or Key=x"4E" or Key=x"24" or Key=x"4C" or Key=x"3C" or Key=x"6B"             ) else  
           "111101111" when (Key=x"25" or Key=x"3A" or Key=x"23" or Key=x"4B" or Key=x"2C" or Key=x"72"             ) else 
           "111110111" when (Key=x"26" or Key=x"41" or Key=x"21" or Key=x"42" or Key=x"1B" or Key=x"75"             ) else 
           "111111011" when (Key=x"1E" or Key=x"55" or Key=x"32" or Key=x"3B" or Key=x"2D" or Key=x"1D" or Key=x"76") else 
           "111111101" when (Key=x"16" or Key=x"46" or Key=x"15" or Key=x"43" or Key=x"1C" or Key=x"35" or Key=x"66") else 
           "111111110" when (Key=x"45" or Key=x"3E" or Key=x"5B" or Key=x"33" or Key=x"4D" or Key=x"22" or Key=x"5A") else 
           "111111111";
  
end Behavioral;
