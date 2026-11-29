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
-- Revision 0.02 - 29.11.2026: combinational again (no more Clk), every output
--                 assigned by default at the top of the process: no latch.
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
           QVram        : in  STD_LOGIC_VECTOR(7 downto 0);
           QRam         : in  STD_LOGIC_VECTOR(7 downto 0);
           QRam0        : in  STD_LOGIC_VECTOR(7 downto 0);
           QRom         : in  STD_LOGIC_VECTOR(7 downto 0);		
           QKeyboard    : in  STD_LOGIC_VECTOR(7 downto 0);
           Address      : in  STD_LOGIC_VECTOR(15 downto 0);
           VRAM_CS      : out STD_LOGIC;
           RAM_CS0      : out STD_LOGIC;
           RAM_CS       : out STD_LOGIC;
           LatchMode    : out STD_LOGIC;
           REG_COLOURA  : out STD_LOGIC;
		   REG_COLOURB  : out STD_LOGIC;
		   Wr_IO        : out STD_LOGIC; 
		   K7           : out STD_LOGIC;
		   LatchPage    : out STD_LOGIC;
		   LatchRes     : out STD_LOGIC;
		   RESMX80      : out STD_LOGIC; -- 80-column resolution
		   ROM_PAGE     : out STD_LOGIC_VECTOR(1 downto 0);
           Dout         : out STD_LOGIC_VECTOR(7 downto 0)
         );
end AddressDecoder;

architecture Behavioral of AddressDecoder is

-- We only keep the LSB of the address
alias AddressIO : std_logic_vector(7 downto 0) is Address(7 downto 0);

-- Resolution
constant HR_STD : std_logic:=INACTIF; -- HR resolution
constant RES80C : std_logic:=ACTIF;   -- 80-column resolution

-- MAPPING
constant PAGE_VRAM0       : std_logic_vector(15 downto 0) :=x"0800"; -- Paging
constant PAGE_VRAM1       : std_logic_vector(15 downto 0) :=x"0804";
constant PAGE_RAM0        : std_logic_vector(15 downto 0) :=x"0808";
constant PAGE_RAM1        : std_logic_vector(15 downto 0) :=x"080C";
constant CoulA_Address    : std_logic_vector(15 downto 0) :=x"1000";
constant CoulB_Address    : std_logic_vector(15 downto 0) :=x"1800";
constant IO_Address       : std_logic_vector(15 downto 0) :=x"3000";
constant Serial_Address   : std_logic_vector(15 downto 0) :=x"3004";
constant Keyboard_Address : std_logic_vector(15 downto 0) :=x"37FF";
constant Joystick_Address : std_logic_vector(15 downto 0) :=x"3807";

-- Port
constant ROM_PAGE0        : std_logic_vector(7 downto 0) :=x"40";
constant ROM_PAGE1        : std_logic_vector(7 downto 0) :=x"41";
constant ROM_PAGE2        : std_logic_vector(7 downto 0) :=x"42";
constant RESMX80_0        : std_logic_vector(7 downto 0) :=x"49";
constant RESMX80_1        : std_logic_vector(7 downto 0) :=x"4B";

constant BLOC1            : std_logic_vector(15 downto 0) :=x"4000";
constant BLOC2            : std_logic_vector(15 downto 0) :=x"8000";
constant BLOC3            : std_logic_vector(15 downto 0) :=x"C000";

-- Internal signals
signal CoulA_Cs : std_logic;
signal CoulB_Cs : std_logic;
signal IO_Cs    : std_logic;
signal Ram0     : std_logic;
signal Ram1     : std_logic;
signal Vram     : std_logic;
signal PAGE_RAM : std_logic;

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
process(Address, MREQ_n, IORQ_n, QVram, QRam, QRom,
        QRam0, QKeyboard, QIO, Qtape, QJoystick)
begin
  -- Default values: every output is assigned on each pass of the process,
  -- so that no latch is inferred. The branches below only activate what
  -- they decode. ROM_PAGE and RESMX80 are only read by Top_Level while
  -- LatchPage / LatchRes is active, so their default value does not matter.
  Dout      <= x"FF";
  PAGE_RAM  <= INACTIF;
  CoulA_Cs  <= INACTIF;
  CoulB_Cs  <= INACTIF;
  IO_Cs     <= INACTIF;
  Ram0      <= INACTIF;
  Ram1      <= INACTIF;
  Vram      <= INACTIF;
  K7        <= INACTIF;
  LatchPage <= INACTIF;
  LatchRes  <= INACTIF;
  ROM_PAGE  <= "00";
  RESMX80   <= HR_STD;

  -- Memory addresses are processed when MREQ_n=0 and IORQ_n=1
  if (MREQ_n=INACTIF and IORQ_n=ACTIF) then
    -- ROM addressing
    -- 0x0000h..0x3FFFh
    if (Address<BLOC1) then
      Dout <= QRom;

      -- Paging (PAGE0/PAGE1)
      -- 0x0800 : PAGE0
      -- 0x0804 : PAGE0
      -- 0x0808 : PAGE1
      -- 0x080C : PAGE1
      if (Address=PAGE_VRAM0) or (Address=PAGE_VRAM1) or (Address=PAGE_RAM0) or (Address=PAGE_RAM1) then
        PAGE_RAM <= ACTIF;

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
        Dout <= QKeyboard;

      -- Management of the two JOYSTICK hand controllers
      elsif (Address=Joystick_Address) then
        Dout <= QJoystick;
      end if;

    -- RAM addressing : 0x4000h..0x7FFFh
    elsif (Address<BLOC2) then
      Dout <= QRam0;
      Ram0 <= ACTIF;

    -- RAM addressing : 0x8000h..0xBFFFh
    elsif (Address<BLOC3) then
      Dout <= QRam;
      Ram1 <= ACTIF;

    -- VRAM addressing (HR) : 0xC000h..0xFFFFh
    else
      Dout <= QVram;
      Vram <= ACTIF;
    end if;

  -- I/O operations are handled when MREQ_n=1 and IORQ_n=0
  -- The I/O address is located in the LSB of the address
  -- and the data in the MSB.
  elsif (MREQ_n=ACTIF and IORQ_n=INACTIF) then
    -- ROM0 selection
    if (AddressIO=ROM_PAGE0) then
      LatchPage <= ACTIF;
      ROM_PAGE  <= "00";

    -- ROM1 selection and switch to standard resolution
    elsif (AddressIO=ROM_PAGE1) then
      LatchPage <= ACTIF;
      ROM_PAGE  <= "01";
      LatchRes  <= ACTIF;
      RESMX80   <= HR_STD; -- Standard resolution

    -- ROM2 selection
    elsif (AddressIO=ROM_PAGE2) then
      LatchPage <= ACTIF;
      ROM_PAGE  <= "10";

    -- Switch to 80-column resolution
    elsif (AddressIO=RESMX80_0) or (AddressIO=RESMX80_1) then
      LatchRes <= ACTIF;
      RESMX80  <= RES80C; -- 80 columns
    end if;
  end if;
end process;

---------------------------------------------------------
-- Write strobes: the internal selects are only        --
-- passed on while WR_n is active.                     --
-- The sensitivity list holds the signals that are     --
-- read (output ports cannot be read in VHDL-93).      --
---------------------------------------------------------
process(WR_n, Vram, Ram0, Ram1, IO_Cs, PAGE_RAM, CoulA_Cs, CoulB_Cs)
begin
  VRAM_CS     <= INACTIF;
  RAM_CS0     <= INACTIF;
  RAM_CS      <= INACTIF;
  Wr_IO       <= INACTIF;
  LatchMode   <= INACTIF; 
  REG_COLOURA <= INACTIF; 
  REG_COLOURB <= INACTIF;
  
  if(WR_n=INACTIF) then
    -- HR VRAM read/write signal.
    VRAM_CS <= Vram;
    
    -- BR VRAM read/write signal
    RAM_CS0 <= RAM0;
   
    -- RAM read/write signal
    RAM_CS <= RAM1;

    -- Write to I/O address 0x3000h
    Wr_IO <= IO_Cs;

    -- Paging latch signal
    LatchMode <= PAGE_RAM; 

    -- Color register write
    REG_COLOURA <= CoulA_Cs;
    REG_COLOURB <= CoulB_Cs;
  end if;
end process;

end Behavioral;

