----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date:    21:16:26 22/11/2016 
-- Design Name: 
-- Module Name:    AddressDecoder - Behavioral 
-- Project Name: 
-- Target Devices: XC7A35T (ARTIX 7) 
-- Tool versions: 
-- Description: 
--
-- Dependencies: DEFINE.VHD 
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments: 
--
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.define.all; 

entity AddressDecoder is
    Port ( MREQ_n       : in  STD_LOGIC;
           IORQ_n       : in  STD_LOGIC;
           WR_n         : in  STD_LOGIC;
           QJoystick    : in  STD_LOGIC_VECTOR(7 downto 0);
           QTape        : in  STD_LOGIC_VECTOR(7 downto 0);
           QIO          : in  STD_LOGIC_VECTOR(7 downto 0);
           QVramBR      : in  STD_LOGIC_VECTOR(7 downto 0);
           QRam         : in  STD_LOGIC_VECTOR(7 downto 0);
           QVramHR      : in  STD_LOGIC_VECTOR(7 downto 0);
           QRom         : in  STD_LOGIC_VECTOR(7 downto 0);		
           QKeyboard    : in  STD_LOGIC_VECTOR(7 downto 0);
           Address      : in  STD_LOGIC_VECTOR(15 downto 0);
           VRAMHR_CS    : out STD_LOGIC;
           VRAMBR_CS    : out STD_LOGIC;
           RAM_CS       : out STD_LOGIC;
           LatchMode    : out STD_LOGIC;
           REG_COLOURA  : out STD_LOGIC;
		   REG_COLOURB  : out STD_LOGIC;
	       Wr_IO        : out STD_LOGIC; 
	       K7           : out STD_LOGIC;
		   LatchPage    : out STD_LOGIC;
		   ROM_PAGE     : out STD_LOGIC_VECTOR(1 downto 0);
           Dout         : out STD_LOGIC_VECTOR(7 downto 0)
         );
end AddressDecoder;

architecture Behavioral of AddressDecoder is

-- We only keep the LSB of the address
alias AddressIO : std_logic_vector(7 downto 0) is Address(7 downto 0);

-- MAPPING
constant PAGE0            : std_logic_vector(15 downto 0) :=x"0800"; -- Paging
constant BR_PAGE0         : std_logic_vector(15 downto 0) :=x"0804";
constant HR_PAGE1         : std_logic_vector(15 downto 0) :=x"0808";
constant BR_PAGE1         : std_logic_vector(15 downto 0) :=x"080C";
constant CoulA_Address    : std_logic_vector(15 downto 0) :=x"1000";
constant CoulB_Address    : std_logic_vector(15 downto 0) :=x"1800";
constant IO_Address       : std_logic_vector(15 downto 0) :=x"3000";
constant Serial_Address   : std_logic_vector(15 downto 0) :=x"3004";
constant Keyboard_Address : std_logic_vector(15 downto 0) :=x"37FF";
constant Joystick_Address : std_logic_vector(15 downto 0) :=x"3807";

-- Port
constant ROM_PAGE0        : std_logic_vector(7 downto 0) :=x"40";
constant ROM_PAGE1        : std_logic_vector(7 downto 0) :=x"41";
constant ROM_PAGE2        : std_logic_vector(7 downto 0) :=x"44";

constant BLOC1            : std_logic_vector(15 downto 0) :=x"4000";
constant BLOC2            : std_logic_vector(15 downto 0) :=x"8000";
constant BLOC3            : std_logic_vector(15 downto 0) :=x"C000";

-- Internal signals
signal CoulA_Cs : std_logic;
signal CoulB_Cs : std_logic;
signal IO_Cs    : std_logic;
signal VramBR   : std_logic;
signal Ram1     : std_logic;
signal VramHR   : std_logic;
signal BR_HR    : std_logic;

begin

----------------------------------------------------------------------------
--
--                          MAPPING
--
-- Address decoding:
-- 0xC000h..0xFFFFh : 16KB high-resolution VRAM for the VDU
-- 0x8000h..0xBFFFh : 16KB RAM for
-- 0x4000h..0x7FFFh : 16KB low-resolution VRAM for the VDU
-- 0x3FFFh..0x0000h : 16KB system ROM

--                ROM MAPPING
-- 0x3807h          : Joystick movement button
-- 0x3800h..0x3806h : Keyboard
-- 0x3001h..0x3003h : Rs232 management/tape management
-- 0x3000h          : Input/output register
-- 0x1800h          : Color register B
-- 0x1000h          : Color register A
-- 0x80Ch           : PAGE1 + BR 
-- 0x808h           : PAGE1 + HR 
-- 0x804h           : PAGE0 + BR 
-- 0x800h           : PAGE0 
----------------------------------------------------------------------------
process(Address, MREQ_n, WR_n, IORQ_n, QVramBR, QRam, QRom,   
        QVramHR, QKeyboard, QIO, Qtape, QJoystick, Address)
begin
  -- Default value, so that no latch is built for ROM_PAGE: Top_Level only
  -- reads it while LatchPage is active (OUT to 0x40, 0x41 or 0x44).
  ROM_PAGE <= "00";
  -- Memory addresses are processed when MREQ_n=0 and IORQ_n=1
  if (MREQ_n=INACTIF and IORQ_n=ACTIF) then
    -- Always INACTIVE
    LatchPage <= INACTIF;
    -- ROM addressing
    -- 0x0000h..0x3FFFh
    if (Address<BLOC1) then
      Dout      <= QRom;
      BR_HR     <= INACTIF;
      VramBR    <= INACTIF;
      VramHR    <= INACTIF;
      Ram1      <= INACTIF; 
      CoulA_Cs  <= INACTIF;
      CoulB_Cs  <= INACTIF;
      IO_Cs     <= INACTIF;
      K7        <= INACTIF; 
          
      -- Switch to low or high resolution (BR/HR) and paging (PAGE0/PAGE1)
      -- 0x0800 : PAGE0                  
      -- 0x0804 : PAGE0 + BR                
      -- 0x0808 : PAGE1 + HR                 
      -- 0x080C : PAGE1 + BR                  
      if  (Address=PAGE0) or (Address=BR_PAGE0) or (Address=BR_PAGE1) or (Address=HR_PAGE1) then 
        BR_HR <= ACTIF;
		
      -- Color register A (0x1000h)
      elsif (Address=CoulA_Address) then
        CoulA_Cs <= ACTIF;
      
      -- Color register B (0x1800h)
      elsif (Address=CoulB_Address) then
        CoulB_Cs <= ACTIF;
      
      -- Input/output register (0x3000h)
      elsif (Address=IO_Address) then
        Dout  <= QIO;
        IO_Cs <= ACTIF;
      
      -- Serial link management register (0x3001h - 0x3003h)
      -- 0x3001h : transmit/receive control register,
      -- 0x3002h : Received data.
      -- 0x3003h : Data to transmit,
      elsif (Address>IO_Address and Address<Serial_Address) then
        Dout <= QTape;
        K7   <= ACTIF;
            
      -- Keyboard register (0x3800h - 0x3806h)
      -- The 3 least significant bits scan the keyboard columns
      elsif (Address>Keyboard_Address) and (Address<Joystick_Address) then
        -- Read the data returned by the keyboard
        Dout <= QKeyboard;  
      
      -- Management of the two JOYSTICK hand controllers
      elsif (Address=Joystick_Address)then
        -- Read the data returned by the keyboard
        Dout <= QJoystick;  
      end if;
    
    -- RAM/VRAM addressing (BR) : 0x4000h..0x7FFFh
    elsif (Address<BLOC2) then
      Dout      <= QVramBR;
      BR_HR     <= INACTIF;
      CoulA_Cs  <= INACTIF;
      CoulB_Cs  <= INACTIF;
      IO_Cs     <= INACTIF;
      VramBR    <= ACTIF;
      VramHR    <= INACTIF;
      Ram1      <= INACTIF;
      K7        <= INACTIF;

    -- RAM addressing : 0x8000h..0xBFFFh
    elsif (Address<BLOC3) then 
      Dout      <= QRam;
      BR_HR     <= INACTIF;
      CoulA_Cs  <= INACTIF;
      CoulB_Cs  <= INACTIF;
      IO_Cs     <= INACTIF;
      VramBR    <= INACTIF;
      Ram1      <= ACTIF;
      VramHR    <= INACTIF;
      K7        <= INACTIF;    

    -- VRAM addressing (HR) : 0xC000h..0xFFFFh
    else
      Dout      <= QVramHR;
      BR_HR     <= INACTIF;
      CoulA_Cs  <= INACTIF;
      CoulB_Cs  <= INACTIF;
      IO_Cs     <= INACTIF;
      VramBR    <= INACTIF; 
      Ram1      <= INACTIF;
      VramHR    <= ACTIF; 
      K7        <= INACTIF; 
    end if;
    
  -- I/O operations are handled when MREQ_n=1 and IORQ_n=0
  -- The I/O address is located in the LSB of the address
  -- and the data in the MSB.
  elsif (MREQ_n=ACTIF and IORQ_n=INACTIF) then
    Dout     <= x"FF";
    BR_HR    <= INACTIF;
    CoulA_Cs <= INACTIF;
    CoulB_Cs <= INACTIF;
    IO_Cs    <= INACTIF;
    VramHR   <= INACTIF;
    VramBR   <= INACTIF;
    Ram1     <= INACTIF;
    K7       <= INACTIF;
    
    -- ROM0 selection
    if (AddressIO=ROM_PAGE0) then
      LatchPage <= ACTIF;
      ROM_PAGE  <= "00";
      
    -- ROM1 selection
    elsif (AddressIO=ROM_PAGE1) then
      LatchPage <= ACTIF;
      ROM_PAGE  <= "01";  
      
    -- ROM2 selection
    elsif (AddressIO=ROM_PAGE2) then
      LatchPage <= ACTIF;
      ROM_PAGE  <= "10"; 
     
    -- 
    else
      LatchPage <= INACTIF;
    end if;   

  -- Out of range
  else
    Dout      <= x"FF";
    BR_HR     <= INACTIF;
    CoulA_Cs  <= INACTIF;
    CoulB_Cs  <= INACTIF;
    IO_Cs     <= INACTIF;
    VramHR    <= INACTIF;
    VramBR    <= INACTIF;
    Ram1      <= INACTIF;
    K7        <= INACTIF;
    LatchPage <= INACTIF;
  end if;
end process;

-- HR VRAM read/write signal.
VRAMHR_CS <= ACTIF when(WR_n=INACTIF and VramHR=ACTIF) else 
             INACTIF;

-- BR VRAM read/write signal
VRAMBR_CS <= ACTIF when(WR_n=INACTIF and VramBR=ACTIF) else 
             INACTIF;

-- RAM read/write signal
RAM_CS <= ACTIF when(WR_n=INACTIF and RAM1=ACTIF) else 
          INACTIF;

-- Write to I/O address 0x3000h
Wr_IO <= ACTIF when(WR_n=INACTIF and IO_Cs=ACTIF) else 
         INACTIF;

-- BR/HR mode + paging latch signal
LatchMode <= ACTIF when(WR_n=INACTIF and BR_HR=ACTIF) else 
             INACTIF; 

-- Color register write
REG_COLOURA <= ACTIF when(WR_n=INACTIF and CoulA_Cs=ACTIF) else 
               INACTIF; 
REG_COLOURB <= ACTIF when(WR_n=INACTIF and CoulB_Cs=ACTIF) else 
               INACTIF; 

end Behavioral;

