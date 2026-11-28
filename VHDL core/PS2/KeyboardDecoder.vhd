----------------------------------------------------------------------------------
-- Engineer:       Denis Laurens
-- 
-- Create Date: 11.05.2025 12:23:47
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
-----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.define.all;

entity KeyboardDecoder is
    Port ( Clk      : in  std_logic;
           Reset    : in  std_logic;
		   ps2_new  : in  std_logic;
		   A0       : in  std_logic;
           IO80W_n  : in  std_logic; 
           IOC0W_n  : in  std_logic; 
           IOE0R_n  : in  std_logic; 
		   ps2_code : in  std_logic_vector(7 downto 0);
           KeyData  : out std_logic_vector(7 downto 0) 
          );
end KeyboardDecoder;

architecture Behavioral of KeyboardDecoder is

signal BREAKCODE    : std_logic;
signal Fd_IOC0W     : std_logic;
signal Fd_IO80W     : std_logic;
signal FIRE         : std_logic;
signal Q_A          : std_logic;
signal Z_W          : std_logic;
signal K_LEFT       : std_logic;
signal K_RIGHT      : std_logic;
signal K_UP         : std_logic;
signal K_DOWN       : std_logic;
signal BUTTON       : std_logic_vector(1 downto 0);
signal DATA         : std_logic_vector(3 downto 0);
signal KEYBOARD     : std_logic_vector(3 downto 0);
signal JOYSTICK     : std_logic_vector(3 downto 0);
signal Key          : std_logic_vector(7 downto 0);   

-- ScanCode touche systeme
constant LEFT       : std_logic_vector(7 downto 0) := x"6B"; -- ScanCode de la touche LEFT
constant RIGHT      : std_logic_vector(7 downto 0) := x"74"; -- ScanCode de la touche RIGHT
constant UP         : std_logic_vector(7 downto 0) := x"75"; -- ScanCode de la touche UP
constant DOWN       : std_logic_vector(7 downto 0) := x"72"; -- ScanCode de la touche DOWN
constant E          : std_logic_vector(7 downto 0) := x"24"; -- ScanCode de la touche E
constant A          : std_logic_vector(7 downto 0) := x"1C"; -- ScanCode de la touche A
constant Z          : std_logic_vector(7 downto 0) := x"1A"; -- ScanCode de la touche Z
constant R          : std_logic_vector(7 downto 0) := x"2D"; -- ScanCode de la touche R
constant Q          : std_logic_vector(7 downto 0) := x"15"; -- ScanCode de la touche Q
constant W          : std_logic_vector(7 downto 0) := x"1D"; -- ScanCode de la touche W
constant KEYPAD_0   : std_logic_vector(7 downto 0) := x"70"; -- ScanCode de la touche keypad 0
constant KEYPAD_1   : std_logic_vector(7 downto 0) := x"69"; -- ScanCode de la touche keypad 1
constant KEYPAD_2   : std_logic_vector(7 downto 0) := x"72"; -- ScanCode de la touche keypad 2
constant KEYPAD_3   : std_logic_vector(7 downto 0) := x"7A"; -- ScanCode de la touche keypad 3
constant KEYPAD_4   : std_logic_vector(7 downto 0) := x"6B"; -- ScanCode de la touche keypad 4
constant KEYPAD_5   : std_logic_vector(7 downto 0) := x"73"; -- ScanCode de la touche keypad 5
constant KEYPAD_6   : std_logic_vector(7 downto 0) := x"74"; -- ScanCode de la touche keypad 6
constant KEYPAD_7   : std_logic_vector(7 downto 0) := x"6C"; -- ScanCode de la touche keypad 7
constant KEYPAD_8   : std_logic_vector(7 downto 0) := x"75"; -- ScanCode de la touche keypad 8
constant KEYPAD_9   : std_logic_vector(7 downto 0) := x"7D"; -- ScanCode de la touche keypad 9
constant KEYPAD_E   : std_logic_vector(7 downto 0) := x"7C"; -- ScanCode de la touche keypad *
constant KEYPAD_S   : std_logic_vector(7 downto 0) := x"4A"; -- ScanCode de la touche keypad /

begin
-----------------------------------------------
-- Detection du touche et mise a jours des   --
-- flags MakeCode, BreakCode et touches      --
-- speciales.                                --
-- Codage des touches :                      --
-- SCANCODE F0 SCANCODE                      --
-- E0 SCANCODE E0 F0 SCANCODE                --
-- Ex: Touche A  enfoncee 1C                 --
--     Touche A  relachee F0 1C              --
--     Touche <- enfoncee E0 1F              -- 
--     Touche <- relachee E0 F0 1F           -- 
-- Touche multiple SHIFT                     --
--     12 F0 12                              --
-- Touche SHIFT + A                          --
--     12 1A                                 --
-- Touche SHIFT + A relachee                 --
--     12 1A F0 1A F0 12                     --
--                                           --
-- Key multiple :                            --
-- A and Z pressed                           --
-- 1C 1A                                     --
-- Keys released                             --
-- 1C F0 1A F0                               --
------------------------------------------------
process(Reset, Clk, ps2_new, ps2_code, BUTTON,
        JOYSTICK, K_LEFT, K_RIGHT, K_UP, K_DOWN)
begin
  if(Reset=ACTIF) then
    BREAKCODE <= INACTIF;
    JOYSTICK  <= (others=>'1');
    BUTTON    <= (others=>'1');
  --
  elsif rising_edge(Clk) then
    -- Waiting for new sancode
    if(ps2_new=ACTIF) then
      -- ScanCode E0 XX, extended keys, no action
      if(ps2_code=x"E0") then
        NULL;
        
      -- Filtrage des touches relachees 
      -- Break Code --> F0 XX (BreakCode signalant une touche relachee)
      elsif(ps2_code=x"F0") then
        BREAKCODE <= ACTIF;     
           
      -- Filtrage des touches relachees 
      -- Break Code --> F0 XX (BreakCode signalant une touche relachee)
      elsif(BREAKCODE=ACTIF) then
        BREAKCODE <= INACTIF;
        -- FIRE
        if(Q_A=ACTIF) then
          BUTTON(0) <= ACTIF;
        -- FIRE
        elsif(Z_W=ACTIF) then
          BUTTON(1) <= ACTIF;
        -- JOY LEFT
        elsif(K_LEFT=ACTIF) then
          JOYSTICK(3) <= ACTIF;       
        -- JOY RIGHT
        elsif(K_RIGHT=ACTIF) then
          JOYSTICK(1) <= ACTIF;  
        -- JOY UP
        elsif(K_UP=ACTIF) then
          JOYSTICK(0) <= ACTIF;       
        -- JOY DOWN
        elsif(K_DOWN=ACTIF) then
          JOYSTICK(2) <= ACTIF;
        --
        else
          -- Set key
          Key <= (others=>'1'); 
        end if;

      -- Others keys  
      else
        -- FIRE
        if(Q_A=ACTIF) then
          BUTTON(0) <= INACTIF;
        -- FIRE
        elsif(Z_W=ACTIF) then
          BUTTON(1) <= INACTIF;
        -- JOY LEFT
        elsif(K_LEFT=ACTIF) then
          JOYSTICK(3) <= INACTIF;       
          JOYSTICK(1) <= ACTIF;  
        -- JOY RIGHT
        elsif(K_RIGHT=ACTIF) then
          JOYSTICK(3) <= ACTIF;       
          JOYSTICK(1) <= INACTIF;  
        -- JOY UP
        elsif(K_UP=ACTIF) then
          JOYSTICK(0) <= INACTIF;       
          JOYSTICK(2) <= ACTIF;  
        -- JOY DOWN
        elsif(K_DOWN=ACTIF) then
          JOYSTICK(0) <= ACTIF;       
          JOYSTICK(2) <= INACTIF;
        --
        else
          -- Latch key PS2 code
          Key <= ps2_code; 
        end if;
      end if;
    end if;
  end if;
end process;

------------------------------------
--  Flip-flop  IOC0W_n/ IO80W_n   --
------------------------------------ 
process(Reset, Clk, IOC0W_n, IO80W_n)
begin
  if(Reset=ACTIF) then
    Fd_IOC0W <= ACTIF;
    Fd_IO80W <= ACTIF;
  --
  elsif rising_edge(Clk) then
    -- IOC0W_n
    if(IOC0W_n=INACTIF) then
      Fd_IOC0W <= INACTIF;
      Fd_IO80W <= ACTIF;  
    -- IO80W_n
    elsif(IO80W_n=INACTIF) then
      Fd_IOC0W <= ACTIF;
      Fd_IO80W <= INACTIF;  
    --
    else
      Fd_IOC0W <= Fd_IOC0W;
      Fd_IO80W <= Fd_IO80W;       
    end if;  
  end if;
end process;

-------------------------------------------------------
--               SCANCODE MANAGEMENT                 --
------------------------------------------------------- 
process(Reset, Clk, IOE0R_n, Fd_IOC0W, Fd_IO80W, 
        A0, BUTTON, KEYBOARD, JOYSTICK)
begin
  if (Reset=ACTIF) then
    FIRE <= ACTIF;
	Data <= (others=>'1');
  -- Read low state
  elsif (IOE0R_n=INACTIF and A0=INACTIF) then
    -- Keyboard CTRL
    if(Fd_IO80W=INACTIF) then 
      Data <= KEYBOARD;  
      FIRE <= BUTTON(0);
    -- joystick
    elsif(Fd_IOC0W=INACTIF) then   
      Data <= JOYSTICK;  
      FIRE <= BUTTON(1); 
    --
    else
      Data <= (others=>'1');  
      FIRE <= ACTIF;
    end if; 
  --
  else
    FIRE <= ACTIF;
    Data <= (others=>'1');  
  end if;
end process;

KeyData <= '0'&FIRE&"11"&Data;

-- Keyboard 
KEYBOARD <= x"8" when(Key=E) else
            x"4" when(Key=R) else
            x"A" when(Key=KEYPAD_0) else
            x"D" when(Key=KEYPAD_1) else
            x"7" when(Key=KEYPAD_2) else
            x"C" when(Key=KEYPAD_3) else
            x"2" when(Key=KEYPAD_4) else
            x"3" when(Key=KEYPAD_5) else
            x"E" when(Key=KEYPAD_6) else
            x"5" when(Key=KEYPAD_7) else
            x"1" when(Key=KEYPAD_8) else
            x"B" when(Key=KEYPAD_9) else
            x"6" when(Key=KEYPAD_S) else
            x"9" when(Key=KEYPAD_E) else
            x"F";
            
--QWERTY management key, using A or Q key following type of the keyboard
Q_A <= ACTIF when(Ps2_code=A or Ps2_code=Q) else
       INACTIF;
       
Z_W <= ACTIF when(Ps2_code=Z or Ps2_code=W) else
       INACTIF;  
       
-- Joystick
K_LEFT  <= ACTIF when(ps2_code=LEFT) else
           INACTIF;

K_RIGHT <= ACTIF when(ps2_code=RIGHT) else
           INACTIF;

K_UP    <= ACTIF when(ps2_code=UP) else
           INACTIF;

K_DOWN  <= ACTIF when(ps2_code=DOWN) else
           INACTIF;     
  
end Behavioral;
