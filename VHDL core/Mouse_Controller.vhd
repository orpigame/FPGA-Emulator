----------------------------------------------------------------------------------
-- Company: 
-- Author: Denis Laurens 
-- 
-- Create Date:    09:41:40 11/05/2025
-- Design Name: 
-- Module Name:    Mouse_Controller - Behavioral 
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
-- 
-- COMMUNICATION PROTOCOL
-- Communication is synchronous serial, so there are 2 lines, one for
-- the clock (SCLK) and the other for the data (Data).
-- Transmission uses 11-bit words, made of a
-- START bit (0), 8 data bits, 1 parity bit and the stop bit.
-- The bits are latched on the falling edge of SCLK.
--
-- 3 or 4 frames of 11 bits are sent by the mouse device.
--
-- FRAME 1 : STATUS
--   Q7    Q6    Q5    Q4    Q3    Q2    Q1    Q0    
--   YY    XY    YS    XS    1     0     R     L
--
--  R and L correspond to the right and left buttons
--  Xs = sign of X (1 = negative)
--  Ys = sign of Y (1 = negative)
--  Xo = overflow bit on X
--  Yo = overflow bit on Y
--
-- FRAME 2 : X
--   Q7    Q6    Q5    Q4    Q3    Q2    Q1    Q0    
--   X7    X6    X5    X4    X3    X2    X1    X0
--   
--  X7-X0 = X movement in two's complement
--  (negative to the left, positive to the right)
--
-- FRAME 3 : Y
--   Q7    Q6    Q5    Q4    Q3    Q2    Q1    Q0    
--   Y7    Y6    Y5    Y4    Y3    Y2    Y1    Y0
--   
--  Y7-Y0 = Y movement in two's complement
--  (negative to the left, positive to the right)
--
--
-- The movement counters are 9-bit two's complement words. The MSB is the sign
-- bit, found in byte 1 of the frame, and the other 8 bits are in bytes 2 or 3.
-- These counters are updated when the mouse detects a movement. They contain the
-- sum of all movements made since the last frame transfer to the host.
-- Their value ranges from +255 to -256. On overflow, the overflow bits of
-- byte 1 are set and no increment or decrement is possible until the
-- frame is sent and the counters are subsequently reset.
--
-- Frame timing diagram
--
-- MOUSE CLK
--_____       ____      ____      ____      ____      ____      ____      ____      ____      ____      ____      ________ 
--     |     |    |    |    |    |    |    |    |    |    |    |    |    |    |    |    |    |    |    |    |    |            
--     |____ |    |____|    |____|    |____|    |____|    |____|    |____|    |____|    |____|    |____|    |____|
--
-- MOUSE DATA             
--_____         ____      ____      ____      ____      ____      ____       ____      ____       ____       ______________           
--     |       | D0 |    | D1 |    | D2 |    | D3 |    | D4 |    | D5 |     | D6 |    | D7 |     |    |     |      
--     |_______|    |____|    |____|    |____|    |____|    |____|    |_____|    |____|    |____ |    |____ |    
--     START BIT                                                                                 PARITY        STOP BIT
------------------------------------------------------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_UNSIGNED.all;
use work.define.all;

entity Mouse_Controller is
  port( Rst          : in  std_logic; 
        clk          : in  std_logic;                      
        SCLK         : in  std_logic;                     -- Mouse clock
        DATA         : in  std_logic;                     -- Mouse data
        Update       : out std_logic;                     -- Update signal 
        X            : out std_logic_vector(7 downto 0);
        y            : out std_logic_vector(7 downto 0); 
        STATUS       : out std_logic_vector(7 downto 0)       
       ); 
end Mouse_Controller;

architecture BEHAVIORAL of Mouse_Controller is
-- State list
type Liste_etat_MAE is    ( IDLE, 
                            GET_THREE_FRAMES,
                            GET_FOURTH_FRAME
                          );
 
 signal MAE : Liste_etat_MAE :=IDLE;                          

-- Maximum time allowed between two falling edges of SCLK: 1 ms at 50 MHz.
-- Inside a byte the edges are 60 to 100 us apart, but the counter also runs
-- across the gap between two bytes of a packet, so it must be well above one
-- bit period plus that gap. It must stay below the gap between two packets
-- (about 6 ms at the default 100 Hz sample rate): with a 3-byte mouse the
-- timeout is what brings the state machine back from GET_FOURTH_FRAME.
constant Delay_TimeOut : integer range 0 to 49999:=49999;

signal Parity1         : std_logic;      
signal Parity2         : std_logic; 
signal Parity3         : std_logic; 
signal StartBit_Error  : std_logic; 
signal RstCptBit       : std_logic;
signal ThreeFrames     : std_logic;
signal FourFrames      : std_logic;
signal EnableTimeOut   : std_logic;
signal Raz             : std_logic;
signal Timeout         : std_logic;
signal flipflops       : std_logic_vector(3 downto 0);
signal Q               : std_logic_vector(43 downto 0); -- Shift register for the deserialized bits

signal CPtBits         : integer range 0 to 44 :=0;
signal CptTimeout      : integer range 0 to Delay_TimeOut;

begin

-- Mouse clock synchronization
-- The vector depth is 4 in order to avoid possible glitches
-- that could corrupt the data deserialization.
process(Clk, SCLK) 
begin
  if rising_edge(Clk) then
    flipflops <= flipflops(2 downto 0)&SCLK;
  end if;
end process;

-- Deserialization of the data coming from the mouse
-- on a falling edge of the clock.
-- Only Rst resets the counter asynchronously. RstCptBit, which comes from the
-- state machine, is handled synchronously: combining both signals in a LUT
-- in front of the CLR/PRE pins could let a glitch clear the counter
-- (Vivado methodology check LUTAR-1).
process(Rst, Clk)
begin
  -- Rst
  if(Rst=ACTIF) then
    Raz     <= ACTIF;
    CPtBits <= 0;
  -- Rising edge
  elsif rising_edge(Clk) then
    -- Counter reset requested by the state machine
    if(RstCptBit=ACTIF) then
      Raz     <= ACTIF;
      CPtBits <= 0;
    -- Falling edge of SCLK
    elsif (flipflops = "1000") then
      Raz <= ACTIF;
      -- Bit deserialization
      Q       <= DATA&Q(43 downto 1); 
      CPtBits <= CPtBits + 1;
    --
    else
      Raz <= INACTIF;
    end if;    
  end if;
end process;

-- 3 frames counter reached
ThreeFrames <= ACTIF when(CPtBits=33) else
              INACTIF;

-- 4 frames counter reached
FourFrames <= ACTIF when(CPtBits=44) else
              INACTIF;
    
-- Check parity
-- Sum of data must be odd
-- Q + Parity :  Q(7)      Q(6)      Q(5)      Q(4)      Q(3)      Q(2)      Q(1)      Q(0)     Parity
Parity1 <= not (Q(20) xor Q(19) xor Q(18) xor Q(17) xor Q(16) xor Q(15) xor Q(14) xor Q(13) xor Q(12)); 
Parity2 <= not (Q(31) xor Q(30) xor Q(29) xor Q(28) xor Q(27) xor Q(26) xor Q(25) xor Q(24) xor Q(23)); 
Parity3 <= not (Q(42) xor Q(41) xor Q(40) xor Q(39) xor Q(38) xor Q(37) xor Q(36) xor Q(35) xor Q(34)); 

-- Error start Bit
StartBit_Error <= Q(33) or Q(22) or Q(11);

-- TimeOut counter
-- Fully synchronous: the clear conditions come from logic (EnableTimeOut,
-- Raz), so they must not drive the CLR pins through a LUT (LUTAR-1).
process(Clk)
begin
  if Rising_edge(Clk) then
    if(EnableTimeOut=INACTIF or Rst=ACTIF) then
      CptTimeout <= 0;
      TimeOut    <= INACTIF;  
    -- Reset
    elsif(Raz=ACTIF) then
      CptTimeout <= 0;
      TimeOut    <= INACTIF;
    --
    elsif(CptTimeout=Delay_TimeOut) then
      TimeOut <= ACTIF;
    --
    else
      CptTimeout <= CptTimeout + 1; 
    end if;
  end if;
end process;

-- Depending on the mouse used, there can be
-- 3 or 4 data frames:
-- Frame 1 : STATUS
-- Frame 2 : X
-- Frame 3 : Y
-- Frame 4 : Z or others
process(Rst, Clk, MAE, ThreeFrames, Timeout, FourFrames, 
        StartBit_Error, Parity1, Parity2, Parity3 ) 
begin 
  if(Rst=ACTIF) then
	Update        <= INACTIF;
	RstCptBit     <= ACTIF;
	EnableTimeOut <= INACTIF;
    MAE           <= IDLE;
    
  -- Rising edge sensitivity
  elsif rising_edge(clk) then  
    -- Wait start bit
    if(MAE=IDLE) then
      Update    <= INACTIF;
      RstCptBit <= INACTIF;
      if(CPtBits=1) then
        EnableTimeOut <= ACTIF;
	    MAE           <= GET_THREE_FRAMES;
	  end if;
      
    -- Get three data
    -- Status, X and Y
    elsif(MAE=GET_THREE_FRAMES) then
      -- Wait end of data
      if(ThreeFrames=ACTIF) then
        -- Check Parity and start bit
        if(StartBit_Error=ACTIF) or (Parity1=ACTIF) or (Parity2=ACTIF) or (Parity3=ACTIF) then
          RstCptBit     <= ACTIF;
          EnableTimeOut <= INACTIF; 
	      MAE           <= IDLE;           
        -- No error, Data updating
        else
          Update <= ACTIF; 
          STATUS <= Q(19 downto 12); -- Frame 1
          X      <= Q(30 downto 23); -- Frame 2	  
          Y      <= Q(41 downto 34); -- Frame 3	              
          MAE    <= GET_FOURTH_FRAME;     
	    end if;
	  -- Check TimeOut error
      elsif(TimeOut=ACTIF) then
        RstCptBit     <= ACTIF;
        EnableTimeOut <= INACTIF; 
	    MAE           <= IDLE;  
	  end if;
	    
    -- Get one data
    -- Whether the last frame is available depends on the type of mouse
    elsif(MAE=GET_FOURTH_FRAME) then
      Update <= INACTIF;	    
      -- Wait end of data
	  if(FourFrames=ACTIF) then
        RstCptBit     <= ACTIF;
        EnableTimeOut <= INACTIF;
	    MAE           <= IDLE;  
	  -- Check TimeOut
      elsif(TimeOut=ACTIF) then
        RstCptBit     <= ACTIF;
        EnableTimeOut <= INACTIF; 
	    MAE           <= IDLE;  
      end if;
    end if;
  end if;
end process;
  
end BEHAVIORAL;
