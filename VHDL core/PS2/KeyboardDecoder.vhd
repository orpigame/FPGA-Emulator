----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date:    08:07:58 01/27/2016 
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
-- MICRONIQUE HECTOR microcomputer.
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
--
-- C6..C0 are the columns; they are scanned successively according to the values
-- of A2..A0.
--
-- During the column scan, the RD_N read signal is driven low in order to
-- read the LINE vector data. This vector provides the Z80 with the HEX code
-- of the expected key, according to the key pressed on the PS2 keyboard.
--
-- Specific processing is applied to the so-called "SPECIAL" keys, which is the case
-- for the CONTROL and SHIFT keys.
--
-- Pressing the BREAK key performs a CPU RESET.
-- The RESET lasts 10us at low level.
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
-- Col 0   | SHIFT | CTRL  |  LOCK |  BACK |  TAB  |  ENT  |  ESP  |  *    |  000
-- Col 1   |   +   |   ,   |   -   |   .   |   /   |   0   |   1   |   2   |  001
-- Col 2   |   3   |   4   |   5   |   6   |   7   |   8   |   9   |       |  010
-- Col 3   |   ;   |       |   =   |       |   ?   |       |   A   |   B   |  011
-- Col 4   |   C   |   D   |   E   |   F   |   G   |   H   |   I   |   J   |  100
-- Col 5   |   K   |   L   |   M   |   N   |   O   |   P   |   Q   |   R   |  101
-- Col 6   |   S   |  T    |   U   |   V   |   W   |   X   |   Y   |   Z   |  101
-----------------------------------------------------------------------------------
--         |   FE  |   FD  |   FB  |   F7  |   EF  |   DF  |   BF  |   7F  | HEX code

-- The PS2 keyboard interface also emulates the joysticks through
-- assigned keys.
--
-- The HECTOR has two joysticks, on port 0 and port 1.
-- The key assignment for the port 0 joystick is as follows:
-- bit0 --> Left arrow           --> move left
-- bit1 --> Right arrow          --> move right
-- bit2 --> Up arrow             --> move up
-- bit3 --> Down arrow           --> move down

-- The key assignment for the port 1 joystick is as follows:
-- bit4 --> Keypad arrow 4               --> move left
-- bit5 --> Keypad arrow 6               --> move right
-- bit6 --> Keypad arrow 8               --> move up
-- bit7 --> Keypad arrow 2               --> move down

-- The port 0 FIRE button corresponds to the right CTRL key
-- The port 1 FIRE button corresponds to the keypad ENTER key

-- The port 0 left potentiometer button corresponds to the F1 key
-- The port 0 right potentiometer button corresponds to the F2 key
-- The port 1 left potentiometer button corresponds to the F11 key
-- The port 1 right potentiometer button corresponds to the F12 key
 
---------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.define.all;

entity FR_KeyboardDecode is
    Port ( Clk        : in  STD_LOGIC;
           Reset      : in  STD_LOGIC;
		   RD_n       : in  STD_LOGIC;                    -- Read request
		   ps2_new    : in  STD_LOGIC;                    -- A key has been pressed/released
		   A          : in  STD_LOGIC_VECTOR(2 downto 0); -- Keyboard scan
		   ps2_code   : in  STD_LOGIC_VECTOR(7 downto 0); -- PS2 key code
		   ResetCPU   : out STD_LOGIC:=INACTIF;
		   Fire       : out STD_LOGIC_VECTOR(1 downto 0); -- Fire button
		   Pot        : out STD_LOGIC_VECTOR(3 downto 0); -- Joystick potentiometer
		   QJoystick  : out STD_LOGIC_VECTOR(7 downto 0); -- Arrow keys
           Data       : out STD_LOGIC_VECTOR(7 downto 0)  -- Data bus D7..D0
          );
end FR_KeyboardDecode;

architecture Behavioral of FR_KeyboardDecode is

-- System key ScanCode
constant BREAK_SCANCCODE : std_logic_vector(7 downto 0) := x"76"; -- BREAK key ScanCode
constant SHIFT_SCANCCODE : std_logic_vector(7 downto 0) := x"12"; -- SHIFT key ScanCode
constant CTRL_SCANCCODE  : std_logic_vector(7 downto 0) := x"14"; -- CONTROL key ScanCode

-- Arrow key ScanCodes for the port 0 joystick movement
-- Arrow keypad
constant U_ARROW_SCANCCODE : std_logic_vector(7 downto 0) := x"75"; -- Up arrow ScanCode
constant D_ARROW_SCANCCODE : std_logic_vector(7 downto 0) := x"72"; -- Down arrow ScanCode
constant R_ARROW_SCANCCODE : std_logic_vector(7 downto 0) := x"74"; -- Right arrow ScanCode
constant L_ARROW_SCANCCODE : std_logic_vector(7 downto 0) := x"6B"; -- Left arrow ScanCode

-- Arrow key ScanCodes for the port 1 joystick movement
-- Numeric keypad
constant KP8_SCANCCODE : std_logic_vector(7 downto 0) := x"75"; -- Up arrow ScanCode
constant KP2_SCANCCODE : std_logic_vector(7 downto 0) := x"72"; -- Down arrow ScanCode
constant KP6_SCANCCODE : std_logic_vector(7 downto 0) := x"74"; -- Right arrow ScanCode
constant KP4_SCANCCODE : std_logic_vector(7 downto 0) := x"6B"; -- Left arrow ScanCode

-- ScanCodes for the FIRE button management
constant RCTRL_SCANCCODE   : std_logic_vector(7 downto 0) := x"14"; -- Port 0 FIRE button ScanCode
constant KPENTER_SCANCCODE : std_logic_vector(7 downto 0) := x"5A"; -- Port 1 FIRE button ScanCode

-- Key ScanCodes for the joystick potentiometers
constant F1_SCANCCODE  : std_logic_vector(7 downto 0) := x"05"; -- pot0 move left
constant F2_SCANCCODE  : std_logic_vector(7 downto 0) := x"06"; -- pot0 move right
constant F11_SCANCCODE : std_logic_vector(7 downto 0) := x"78"; -- pot1 move left
constant F12_SCANCCODE : std_logic_vector(7 downto 0) := x"07"; -- pot1 move right


-- Line address of the special keys
constant LineCtrl  : std_logic_vector(7 downto 0) := "10111111"; -- CONTROL key
constant LineShift : std_logic_vector(7 downto 0) := "01111111"; -- SHIFT key

-- Signal E0
signal E0 : std_logic;

signal BreakCode : std_logic;   -- Key released flag
signal MakeCode  : std_logic;   -- Key pressed flag
signal BREAK     : std_logic;   -- BREAK key flag
signal CTRL      : std_logic;   -- CONTROL key flag
signal SHIFT     : std_logic;   -- SHIFT key flag

-- Port 0 joystick signals
signal U_ARROW : std_logic;
signal D_ARROW : std_logic;
signal R_ARROW : std_logic;
signal L_ARROW : std_logic;
signal Fire0   : std_logic;
signal GPot0   : std_logic;
signal DPot0   : std_logic;

-- Port 1 joystick signals
signal KP8   : std_logic;
signal KP4   : std_logic;
signal KP6   : std_logic;
signal KP2   : std_logic;
signal Fire1 : std_logic;
signal GPot1 : std_logic;
signal DPot1 : std_logic;

-- Signals for the RESET generation
signal fm    : std_logic_vector(1 downto 0) :="00";

signal Row            : std_logic_vector(2 downto 0);  -- Column counter
signal Line           : std_logic_vector(7 downto 0);  -- Line counter
signal Latch_ps2_code : std_logic_vector(7 downto 0);  -- Latched ScanCode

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
process(Reset, Clk, ps2_new, ps2_code, BreakCode, E0)
begin
  if (Reset=ACTIF) then
    E0        <= INACTIF;
    CTRL      <= INACTIF;
    SHIFT     <= INACTIF;
    BREAK     <= INACTIF;
    MakeCode  <= INACTIF;
    BreakCode <= INACTIF;
    GPot0     <= INACTIF;
    DPot0     <= INACTIF;
    GPot1     <= INACTIF;
    DPot1     <= INACTIF;
    Fire0     <= ACTIF;
    Fire1     <= ACTIF;
    U_ARROW   <= ACTIF;
    D_ARROW   <= ACTIF;
    R_ARROW   <= ACTIF;
    L_ARROW   <= ACTIF;
    KP8       <= ACTIF;
    KP4       <= ACTIF;
    KP6       <= ACTIF;
    KP2       <= ACTIF;

  elsif rising_edge(Clk) then
    if (ps2_new=ACTIF) then
      -- Special scancode processing
      -- ScanCode E0 XX.
      -- Ex : U ARROW --> E0 75
      if (ps2_code=x"E0") then
        E0        <= ACTIF;
        MakeCode  <= INACTIF;
        BreakCode <= INACTIF;
     
      -- Filtering of released keys
      -- Break Code --> F0 XX (BreakCode indicating a released key)
      -- Ex : A --> 15 F0 15
      elsif (ps2_code=x"F0") then
        -- Released key flag
        MakeCode  <= INACTIF;
        BreakCode <= ACTIF;
       
      -- BreakCode flag of the released key
	  -- All keys dedicated to control functions
	  -- or used for the joysticks are filtered.
      elsif (BreakCode=ACTIF) then
        -- Keys with an E0 HEADER are processed
        if (E0=ACTIF) then
          -- Joystick direction keys from the keyboard
          if (ps2_code=U_ARROW_SCANCCODE) then
            U_ARROW <= ACTIF; 
       
          elsif (ps2_code=D_ARROW_SCANCCODE) then
            D_ARROW <= ACTIF;       
                
          elsif (ps2_code=L_ARROW_SCANCCODE) then
            L_ARROW <= ACTIF;
  
          elsif (ps2_code=R_ARROW_SCANCCODE) then
            R_ARROW <= ACTIF;
            
          -- Port 0 FIRE key
          elsif (ps2_code=RCTRL_SCANCCODE) then
            Fire0 <= ACTIF; 
          
          -- Port 1 FIRE key
          elsif (ps2_code=KPENTER_SCANCCODE) then
            Fire1 <= ACTIF;  
          end if;
        
        -- Processing of keys without HEADER
        else
          if (ps2_code=BREAK_SCANCCODE) then
            BREAK <= INACTIF;
         
          elsif (ps2_code=CTRL_SCANCCODE) then
            CTRL <= INACTIF;
         
          elsif (ps2_code=SHIFT_SCANCCODE) then
            SHIFT <= INACTIF;
         
          elsif (ps2_code=KP8_SCANCCODE) then
            KP8 <= ACTIF; 
         
          elsif (ps2_code=KP2_SCANCCODE) then
            KP2 <= ACTIF;       
         
          elsif (ps2_code=KP6_SCANCCODE) then
            KP6 <= ACTIF;       
         
          elsif (ps2_code=KP4_SCANCCODE) then
            KP4 <= ACTIF;
            
          -- Potentiometer, pot0 left direction
          elsif (ps2_code=F1_SCANCCODE) then
            GPot0 <= INACTIF; 
    
          -- Potentiometer, pot0 right direction
          elsif (ps2_code=F2_SCANCCODE) then
            DPot0 <= INACTIF; 
         
          -- Potentiometer, pot1 left direction
          elsif (ps2_code=F11_SCANCCODE) then
            GPot1 <= INACTIF; 
          
          -- Potentiometer, pot1 right direction
          elsif (ps2_code=F12_SCANCCODE) then
            DPot1 <= INACTIF; 
          end if;
        end if;
        -- Flags cleared
        BreakCode <= INACTIF;
        E0        <= INACTIF;
        
      -- Processing of keys with an E0 HEADER
      elsif (E0=ACTIF) then
        -- Processing of the port 0 joystick keys
        -- bit0 --> Left arrow
        -- bit1 --> Right arrow
        -- bit2 --> Up arrow
        -- bit3 --> Down arrow
        -- Port 0 FIRE button, right CTRL key
        if (ps2_code=U_ARROW_SCANCCODE) then
          U_ARROW <= INACTIF; -- Up key enabled
          D_ARROW <= ACTIF;   -- Down key disabled
          
        elsif (ps2_code=D_ARROW_SCANCCODE) then
          D_ARROW <= INACTIF; -- Down key enabled
          U_ARROW <= ACTIF;   -- Up key disabled
  
        elsif (ps2_code=L_ARROW_SCANCCODE) then
          L_ARROW <= INACTIF; -- Left key enabled
          R_ARROW <= ACTIF;   -- Right key disabled
          
        elsif (ps2_code=R_ARROW_SCANCCODE) then
          R_ARROW <= INACTIF; -- Right key enabled
          L_ARROW <= ACTIF;   -- Left key disabled
        
        -- Port 0 FIRE key, right CTRL
        elsif (ps2_code=RCTRL_SCANCCODE) then
          Fire0 <= INACTIF; -- Port 0 FIRE button
        
        -- Port 1 FIRE key, keypad ENTER
        elsif (ps2_code=KPENTER_SCANCCODE) then
          Fire1 <= INACTIF; -- Port 1 FIRE button
        end if;
        -- Flag cleared
        E0 <= INACTIF;

      -- BREAK key processing
      elsif (ps2_code=BREAK_SCANCCODE) then
        BREAK <= ACTIF;

      -- CONTROL key processing
      elsif (ps2_code=CTRL_SCANCCODE) then
        CTRL <= ACTIF;
        
      -- SHIFT key processing
      elsif (ps2_code=SHIFT_SCANCCODE) then
        SHIFT <= ACTIF;
        
      -- Processing of the port 0 joystick keys
      -- bit4 --> Keypad arrow 4               --> move left
      -- bit5 --> Keypad arrow 6               --> move right
      -- bit6 --> Keypad arrow 8               --> move up
      -- bit7 --> Keypad arrow 2               --> move down
      -- Port 1 FIRE button
      elsif (ps2_code=KP8_SCANCCODE) then
        KP8 <= INACTIF; -- Up key enabled
        KP2 <= ACTIF;   -- Down key disabled
        
      elsif (ps2_code=KP2_SCANCCODE) then
        KP2 <= INACTIF; -- Down key enabled
        KP8 <= ACTIF;   -- Up key disabled
        
      elsif (ps2_code=KP6_SCANCCODE) then
        KP6 <= INACTIF; -- Right key enabled
        KP4 <= ACTIF;   -- Left key disabled
        
      elsif (ps2_code=KP4_SCANCCODE) then
        KP4 <= INACTIF; -- Left key enabled
        KP6 <= ACTIF;   -- Right key disabled
      
      -- Potentiometer, pot0 left direction
      elsif (ps2_code=F1_SCANCCODE) then
        GPot0 <= ACTIF; 
        DPot0 <= INACTIF;  

      -- Potentiometer, pot0 right direction
      elsif (ps2_code=F2_SCANCCODE) then
        DPot0 <= ACTIF; 
        GPot0 <= INACTIF;  
     
      -- Potentiometer, pot1 left direction
      elsif (ps2_code=F11_SCANCCODE) then
        GPot1 <= ACTIF; 
        DPot1 <= INACTIF; 
      
      -- Potentiometer, pot1 right direction
      elsif (ps2_code=F12_SCANCCODE) then
        DPot1 <= ACTIF; 
        GPot1 <= INACTIF;      
          
      -- Store the Make Code (key pressed)
      else
        Latch_ps2_code <= ps2_code;
        MakeCode       <= ACTIF;
        E0             <= INACTIF;
      end if;
    end if;
  end if;
end process;

---------------------------------------------------
--  Key management
--------------------------------------------------- 
process(Reset, Clk, RD_n, MakeCode, CTRL, SHIFT,
        Row, A)
begin
  if (Reset=ACTIF) then
	  Data <= (others=>'1');
  -- Clock rising edge
  elsif rising_edge(Clk) then
    -- Wait for a key read
	if (RD_n=INACTIF) then
      -- If MakeCode is ACTIVE, a key has been pressed
	  if (MakeCode=ACTIF) then
        -- CONTROL key processing
        if (CTRL=ACTIF) and (A="000") then
          Data <= LineCtrl;
        -- SHIFT key processing
        elsif (SHIFT=ACTIF) and (A="000") then
          Data <= LineShift;
        -- Scan the current address using the column addressing.
        elsif (A=Row) then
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
process(Reset, Clk, BREAK)
begin
  if (Reset=ACTIF) then
    fm <= "00";
  elsif rising_edge(Clk) then
    fm <= fm(0)&BREAK;
  end if;
end process;

-- ResetCPU is active when the edge is detected
ResetCPU <= ACTIF when(fm="01") else 
            INACTIF;

-- Keyboard column addressing
        -- Keys            SHIFT                 CTRL                   LOCK                    BACK SPACE                TAB                   ENT                    ESP                      * 
Row <=  "000" when (Latch_ps2_code=x"12" or Latch_ps2_code=x"14" or Latch_ps2_code=x"58" or Latch_ps2_code=x"66" or Latch_ps2_code=x"0D" or Latch_ps2_code=x"5A" or Latch_ps2_code=x"29" or Latch_ps2_code=x"5D") else
        -- Keys             +                   COMMA                    -                         .                     /                       0                     1                           2 
        "001" when (Latch_ps2_code=x"55" or Latch_ps2_code=x"3A" or Latch_ps2_code=x"4E" or Latch_ps2_code=x"49" or Latch_ps2_code=x"52" or Latch_ps2_code=x"45" or Latch_ps2_code=x"16" or Latch_ps2_code=x"1E") else
        -- Keys             3                      4                      5                       6                      7                       8                     9       
        "010" when (Latch_ps2_code=x"26" or Latch_ps2_code=x"25" or Latch_ps2_code=x"2E" or Latch_ps2_code=x"36" or Latch_ps2_code=x"3D" or Latch_ps2_code=x"3E" or Latch_ps2_code=x"46") else 
        -- Keys             ;                                             =                                                 ?                                              A                         B
        "011" when (Latch_ps2_code=x"41"                         or Latch_ps2_code=x"5B"                         or Latch_ps2_code=x"4A"                         or Latch_ps2_code=x"15" or Latch_ps2_code=x"32") else
        -- Keys              C                       D                        E                     F                        G                       H                     I                         J 
		"100" when (Latch_ps2_code=x"21" or Latch_ps2_code=x"23" or Latch_ps2_code=x"24" or Latch_ps2_code=x"2B" or Latch_ps2_code=x"34" or Latch_ps2_code=x"33" or Latch_ps2_code=x"43" or Latch_ps2_code=x"3B")  else
        -- Keys              K                       L                        M                     N                        O                       P                     Q                         R
        "101" when (Latch_ps2_code=x"42" or Latch_ps2_code=x"4B" or Latch_ps2_code=x"4C" or Latch_ps2_code=x"31" or Latch_ps2_code=x"44" or Latch_ps2_code=x"4D" or Latch_ps2_code=x"1C" or Latch_ps2_code=x"2D") else
        -- Keys              S                       T                        U                     V                        W                        X                    Y                         Z
        "110" when (Latch_ps2_code=x"1B" or Latch_ps2_code=x"2C" or Latch_ps2_code=x"3C" or Latch_ps2_code=x"2A" or Latch_ps2_code=x"1A" or Latch_ps2_code=x"22" or Latch_ps2_code=x"35" or Latch_ps2_code=x"1D")  else 
        -- Not used
        "111";
     		  
-- Line addressing
		                   --         Line  0             Line   1                Line   2               Line   3                 Line   4                Line  5                 Line  6                                                                                         
Line <= "01111111" when (Latch_ps2_code=x"12" or Latch_ps2_code=x"55" or Latch_ps2_code=x"26" or Latch_ps2_code=x"41" or Latch_ps2_code=x"21" or Latch_ps2_code=x"42" or Latch_ps2_code=x"1B") else  
        "10111111" when (Latch_ps2_code=x"14" or Latch_ps2_code=x"3A" or Latch_ps2_code=x"25"                         or Latch_ps2_code=x"23" or Latch_ps2_code=x"4B" or Latch_ps2_code=x"2C") else 
        "11011111" when (Latch_ps2_code=x"58" or Latch_ps2_code=x"4E" or Latch_ps2_code=x"2E" or Latch_ps2_code=x"5B" or Latch_ps2_code=x"24" or Latch_ps2_code=x"4C" or Latch_ps2_code=x"3C") else 
		"11101111" when (Latch_ps2_code=x"66" or Latch_ps2_code=x"49" or Latch_ps2_code=x"36"                         or Latch_ps2_code=x"2B" or Latch_ps2_code=x"31" or Latch_ps2_code=x"2A") else 
        "11110111" when (Latch_ps2_code=x"0D" or Latch_ps2_code=x"52" or Latch_ps2_code=x"3D" or Latch_ps2_code=x"4A" or Latch_ps2_code=x"34" or Latch_ps2_code=x"44" or Latch_ps2_code=x"1A") else 
        "11111011" when (Latch_ps2_code=x"5A" or Latch_ps2_code=x"45" or Latch_ps2_code=x"3E"                         or Latch_ps2_code=x"33" or Latch_ps2_code=x"4D" or Latch_ps2_code=x"22") else 
        "11111101" when (Latch_ps2_code=x"29" or Latch_ps2_code=x"16" or Latch_ps2_code=x"46" or Latch_ps2_code=x"15" or Latch_ps2_code=x"43" or Latch_ps2_code=x"1C" or Latch_ps2_code=x"35") else 
        "11111110" when (Latch_ps2_code=x"5D" or Latch_ps2_code=x"1E"                         or Latch_ps2_code=x"32" or Latch_ps2_code=x"3B" or Latch_ps2_code=x"2D" or Latch_ps2_code=x"1D") else 
        "11111111";   
        

Fire(0)      <= Fire0; -- Port 0 FIRE button
Fire(1)      <= Fire1; -- Port 1 FIRE button
Pot(0)       <= GPot0; -- Port 0 potentiometer
Pot(1)       <= DPot0; -- Port 0 potentiometer
Pot(2)       <= GPot1; -- Port 1 potentiometer
Pot(3)       <= DPot1; -- Port 1 potentiometer

-- Joystick signals (0x3807), active low:
-- port 0 = arrow keys (E0 prefix), port 1 = keypad 4/6/8/2
-- (the debug mapping KP4/KP6 on bits 0..1 and U/D_ARROW on bits 4..5
-- left the left and right arrows unconnected, 29.11.2026)
QJoystick(0) <= L_ARROW;  -- port 0 left
QJoystick(1) <= R_ARROW;  -- port 0 right
QJoystick(2) <= U_ARROW;  -- port 0 up
QJoystick(3) <= D_ARROW;  -- port 0 down
QJoystick(4) <= KP4;      -- port 1 left
QJoystick(5) <= KP6;      -- port 1 right
QJoystick(6) <= KP8;      -- port 1 up
QJoystick(7) <= KP2;      -- port 1 down
            
end Behavioral;
