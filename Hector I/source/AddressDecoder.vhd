----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date:    21:16:26 22/11/2016 
-- Design Name: 
-- Module Name:    AddressDecoder - Behavioral 
-- Project Name: 
-- Target Devices: XC7A15T (ARTIX 7) 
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
           QDBG         : in  STD_LOGIC_VECTOR(7 downto 0);
           QRam         : in  STD_LOGIC_VECTOR(7 downto 0);
           QRom         : in  STD_LOGIC_VECTOR(7 downto 0);		
           QKeyboard    : in  STD_LOGIC_VECTOR(7 downto 0);
           Address      : in  STD_LOGIC_VECTOR(15 downto 0);
           RAM_WR       : out STD_LOGIC;
           REG_COLOURA  : out STD_LOGIC;
		   REG_COLOURB  : out STD_LOGIC;
		   Wr_IO        : out STD_LOGIC; 
		   K7           : out STD_LOGIC;
           Dout         : out STD_LOGIC_VECTOR(7 downto 0)
         );
end AddressDecoder;

architecture Behavioral of AddressDecoder is

-- MAPPING
constant CoulA_Address    : std_logic_vector(15 downto 0) :=x"1000";
constant CoulB_Address    : std_logic_vector(15 downto 0) :=x"1800";
constant IO_Address       : std_logic_vector(15 downto 0) :=x"3000";
constant Serial_Address   : std_logic_vector(15 downto 0) :=x"3004";
constant Keyboard_Address : std_logic_vector(15 downto 0) :=x"37FF";
constant Joystick_Address : std_logic_vector(15 downto 0) :=x"3807";
constant RAM_Address      : std_logic_vector(15 downto 0) :=x"3FFF";
constant ROM_DBG_A        : std_logic_vector(15 downto 0) :=x"8000";
constant ROM_DBG_B        : std_logic_vector(15 downto 0) :=x"8200";

-- Internal signals
signal CoulA_Cs : std_logic;
signal CoulB_Cs : std_logic;
signal IO_Cs    : std_logic;
signal Ram_Cs   : std_logic;

begin

----------------------------------------------------------------------------
--
--                          MAPPING
--
-- Memory address decoding:
-- $8000 - $81FF --> 512-byte RAM for DEBUG
-- $4000 - $7FFF --> 16KB RAM with built-in VIDEORAM
-- $3800 - $3806 --> Keyboard
-- $3807         --> Joystick movement button
-- $3001 - $3003 --> Rs232 management/tape management
-- $3000         --> Input/output register
-- $1800         --> Color register B
-- $1000         --> Color register A
-- $0000 - $0FFF --> 4KB ROM (ROM1+MONITOR)
----------------------------------------------------------------------------
process(Address, MREQ_n, WR_n, IORQ_n, QRam, QRom,   
        QKeyboard, QIO, Qtape, QDBG, QJoystick, Address)
begin
  -- Memory addresses are processed when MREQ_n=0 and IORQ_n=1
  if (MREQ_n=INACTIF and IORQ_n=ACTIF) then
    -- ROM addressing ($0000 - $0FFF)
    if (Address<CoulA_Address) then
      Dout     <= QRom;
      CoulA_Cs <= INACTIF;
      CoulB_Cs <= INACTIF;
      IO_Cs    <= INACTIF;
      Ram_Cs   <= INACTIF;
      K7       <= INACTIF;
		
    -- Color register A ($1000)
    elsif (Address=CoulA_Address) then
      Dout     <= (others=>'1');
      CoulA_Cs <= ACTIF;
      CoulB_Cs <= INACTIF;
      IO_Cs    <= INACTIF;
      Ram_Cs   <= INACTIF;
      K7       <= INACTIF;
      
    -- Color register B ($1800)
    elsif (Address=CoulB_Address) then
      Dout     <= (others=>'1');
      CoulA_Cs <= INACTIF;
      CoulB_Cs <= ACTIF;
      IO_Cs    <= INACTIF;
      Ram_Cs   <= INACTIF;
      K7       <= INACTIF;
      
    -- Input/output register ($3000)
    elsif (Address=IO_Address) then
      Dout     <= QIO;
      CoulA_Cs <= INACTIF;
      CoulB_Cs <= INACTIF;
      IO_Cs    <= ACTIF;
      Ram_Cs   <= INACTIF;
      K7       <= INACTIF;
      
    -- Serial link management register ($3001 - $3003)
    -- $3001 : transmit/receive control register,
    -- $3002 : Received data.
    -- $3003 : Data to transmit,
    elsif (Address>IO_Address and Address<Serial_Address) then
      Dout     <= QTape;
      K7       <= ACTIF;
      CoulA_Cs <= INACTIF;
      CoulB_Cs <= INACTIF;
      IO_Cs    <= INACTIF;
      Ram_Cs   <= INACTIF;
            
    -- Keyboard register ($3800 - $3806)
    -- The 3 least significant bits scan the keyboard columns
    elsif (Address>Keyboard_Address) and (Address<Joystick_Address) then
      -- Read the data returned by the keyboard
      Dout     <= QKeyboard;  
      CoulA_Cs <= INACTIF;
      CoulB_Cs <= INACTIF;
      IO_Cs    <= INACTIF;
      Ram_Cs   <= INACTIF;
      K7       <= INACTIF;
      
    -- Management of the two JOYSTICK hand controllers
    elsif (Address=Joystick_Address)then
        -- Read the data returned by the keyboard
        Dout     <= QJoystick;  
        CoulA_Cs <= INACTIF;
        CoulB_Cs <= INACTIF;
        IO_Cs    <= INACTIF;
        Ram_Cs   <= INACTIF;
        K7       <= INACTIF;
    
    -- RAM addressing ($4000 - $7FFF)
    -- VRAM addressing ($4000h - $499F)
    -- RAM addressing  ($49A0h - $7FFFh)
    elsif (Address>RAM_Address) and (Address<ROM_DBG_A)then
      Dout     <= QRAM;
      CoulA_Cs <= INACTIF;
      CoulB_Cs <= INACTIF;
      IO_Cs    <= INACTIF;
      Ram_Cs   <= ACTIF;
      K7       <= INACTIF;
      
    -- Debug RAM addressing ($8000 - $81FF)
    elsif (Address>=ROM_DBG_A and Address<ROM_DBG_B)then
      Dout     <= QDBG;
      CoulA_Cs <= INACTIF;
      CoulB_Cs <= INACTIF;
      IO_Cs    <= INACTIF;
      Ram_Cs   <= INACTIF;
      K7       <= INACTIF;
      
    -- Out of range
    else
      Dout     <= (others=>'1');
      CoulA_Cs <= INACTIF;
      CoulB_Cs <= INACTIF;
      IO_Cs    <= INACTIF;
      Ram_Cs   <= INACTIF;
      K7       <= INACTIF;
    end if;

  -- Out of range
  else
    Dout     <= (others=>'1');
    CoulA_Cs <= INACTIF;
    CoulB_Cs <= INACTIF;
    IO_Cs    <= INACTIF;
    Ram_Cs   <= INACTIF;
    K7       <= INACTIF;
  end if;
end process;

-- RAM read/write signal.
-- A write operation occurs when Ram_wr is ACTIVE; otherwise,
-- a read operation takes place.
RAM_WR <= ACTIF when(WR_n=INACTIF and Ram_Cs=ACTIF) else 
          INACTIF;
-- Write to I/O address $3000h
Wr_IO <= ACTIF when(WR_n=INACTIF and IO_Cs=ACTIF) else
         INACTIF;

-- Color register write
REG_COLOURA  <= ACTIF when(WR_n=INACTIF and CoulA_Cs=ACTIF) else 
                INACTIF; 
REG_COLOURB  <= ACTIF when(WR_n=INACTIF and CoulB_Cs=ACTIF) else 
                INACTIF; 

end Behavioral;

