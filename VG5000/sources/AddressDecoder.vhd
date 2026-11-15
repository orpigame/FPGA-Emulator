----------------------------------------------------------------------------------
-- Author:       D.LAURENS
-- 
-- Create Date:    21:16:26 01/05/2016 
-- Design Name: 
-- Module Name:    AddressDecoder - Behavioral 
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
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.define.all; 

entity AddressDecoder is
    Port ( MREQ_n    : in  STD_LOGIC;
           IORQ_n    : in  STD_LOGIC;
           WR_n      : in  STD_LOGIC;
           RD_n      : in  STD_LOGIC;
           RFSH_n    : in  STD_LOGIC;
           QIntRam   : in  STD_LOGIC_VECTOR(7 downto 0);
           QIntRam0  : in  STD_LOGIC_VECTOR(7 downto 0);
           Qrom      : in  STD_LOGIC_VECTOR(7 downto 0);			  
           QEF9345   : in  STD_LOGIC_VECTOR(7 downto 0); 
           QKeyboard : in  STD_LOGIC_VECTOR(7 downto 0);
		   QTape     : in  STD_LOGIC_VECTOR(7 downto 0);
           Address   : in  STD_LOGIC_VECTOR(15 downto 0);
		   IRam_wr   : out STD_LOGIC;
		   IRam_wr0  : out STD_LOGIC;
		   AS        : out STD_LOGIC;
	       DS        : out STD_LOGIC;
   	       K7        : out STD_LOGIC;
           Tone      : out STD_LOGIC; 
           WR_n_VDU  : out STD_LOGIC; 
           Dout      : out STD_LOGIC_VECTOR(7 downto 0)
         );
end AddressDecoder;

architecture Behavioral of AddressDecoder is

-- End address of memory area
constant ROM_Address     : std_logic_vector(15 downto 0) :=x"4000";
constant IntRAM_Address  : std_logic_vector(15 downto 0) :=x"C000";

-- We only keep the LSB of the address
alias AddressIO : std_logic_vector(7 downto 0) is Address(7 downto 0);

-- Internal signal
signal Iram_Cs    : std_logic;
signal Iram0_Cs   : std_logic;
signal IEF9345_AS : std_logic;
signal IEF9345_DS : std_logic;

begin
----------------------------------------------------------------------
--
--                          Memory decoder
--
-- Memory address decoding:
--
-- $4000 - $FFFF --> 48 KB internal RAM
-- $0000 - $3FFF --> 16 KB internal ROM
--
-- I/O address decoding based solely on the LSB of the address bus
-- $80 - $9F --> EF9345 management and keyboard scanning
-- $A0 - $BF --> Sound management
-- $C0 - $DF --> Data read/write management for the EF9345
-- $E0 - $E3 --> Tape management
----------------------------------------------------------------------
process(Address, RFSH_n, MREQ_n, IORQ_n, QIntRam, Qrom, 
        AddressIO, QKeyboard, QTape, QEF9345, QIntRam0)
begin
  -- Memory addresses are processed when MREQ_n=0 and IORQ_n=1
  if (MREQ_n=INACTIF and IORQ_n=ACTIF and RFSH_n=ACTIF) then
    IEF9345_AS <= INACTIF;
    IEF9345_DS <= INACTIF;
    K7         <= INACTIF;
    Tone       <= INACTIF;  
    -- ROM addressing ($0000 - $3FFF) 
    if (Address<ROM_Address) then
      Dout     <= QROM;
      Iram_Cs  <= INACTIF;
      Iram0_Cs <= INACTIF;
		
    -- RAM addressing ($4000 - $BFFF)  
    elsif (Address<IntRAM_Address) then
      Dout     <= QIntRam;
      Iram_Cs  <= ACTIF;
      Iram0_Cs <= INACTIF;
      
    -- RAM addressing ($C000 - $FFFF)  
    else 
      Dout     <= QIntRam0;
      Iram0_Cs <= ACTIF;
      Iram_Cs  <= INACTIF;
    end if;
	 
  -- I/O operations are handled when MREQ_n=1 and IORQ_n=0
  -- The I/O address is located in the LSB of the address
  -- and the data in the MSB.
  elsif (MREQ_n=ACTIF and IORQ_n=INACTIF) then
    Iram_Cs  <= INACTIF;
    Iram0_Cs <= INACTIF;
    -- Address zone ($80 - $9F)
    -- On write: address latching for the EF9345 (AS)
    -- On read: keyboard scanning
    if (AddressIO>x"7F" and AddressIO<x"A0") then
      Dout       <= QKeyboard;	   
      IEF9345_AS <= ACTIF;
      K7         <= INACTIF;
      Tone       <= INACTIF;
      IEF9345_DS <= INACTIF;		
      
    -- Zone addressing ($A0 - $BF) -- During write operations, bit 3 is locked for sound generation.
    elsif (AddressIO>x"9F" and AddressIO<x"C0") then
      Dout       <= (others=>'1');	    
      IEF9345_AS <= INACTIF;
      K7         <= INACTIF;
      Tone       <= ACTIF;
      IEF9345_DS <= INACTIF;
		
    -- Zone addressing ($C0 - $DF)
    -- Writing data to the EF9345
    -- Reading data from the EF9345
    -- Data latching via the DS signal
    elsif (AddressIO>x"BF" and AddressIO<x"E0") then
      Dout       <= QEF9345;
      IEF9345_AS <= INACTIF;	   
      Tone       <= INACTIF;
      K7         <= INACTIF; 
      IEF9345_DS <= ACTIF;

    -- Addressing zone ($E0 - $E3)
    -- Serial link management
    -- $E0: Command register
    -- $E1: Status and control register
    -- $E2: Receive register
    -- $E3: Transmit register    
    elsif (AddressIO>x"DF" and AddressIO<x"E4") then
      Dout       <= QTape;	   
      Tone       <= INACTIF;
      IEF9345_AS <= INACTIF;
      IEF9345_DS <= INACTIF;
      K7         <= ACTIF;
		
    -- We are outside the addressing scope
    else
      Dout       <= (others=>'1');	   
      IEF9345_AS <= INACTIF;
      K7         <= INACTIF;
      Tone       <= INACTIF;
      IEF9345_DS <= INACTIF;
    end if;  	 
	 
  -- We are outside the addressing scope
  else
    Dout       <= (others=>'1');
    Iram_Cs    <= INACTIF;
    Iram0_Cs   <= INACTIF;
    IEF9345_AS <= INACTIF;
    K7         <= INACTIF;
    Tone       <= INACTIF; 
    IEF9345_DS <= INACTIF; 
  end if;
end process;

-- Internal RAM read/write signal.
-- A write operation occurs when IRam_wr is ACTIVE; otherwise,
-- a read operation takes place.
IRam_wr <= ACTIF when(WR_n=INACTIF and RFSH_n=ACTIF and IRam_Cs=ACTIF) else 
           INACTIF;
           
-- Write signal for the second RAM block
IRam_wr0 <= ACTIF when(WR_n=INACTIF and RFSH_n=ACTIF and IRam0_Cs=ACTIF) else 
            INACTIF;
            
-- AS EF9345
AS <= ACTIF when(WR_n=INACTIF and IEF9345_AS=ACTIF) else 
      INACTIF;
      
-- AS EF9345
DS <= INACTIF when(RD_n=INACTIF and IEF9345_DS=ACTIF) else 
      ACTIF;
      
WR_n_VDU <= INACTIF when(WR_n=INACTIF and IEF9345_DS=ACTIF) else 
            ACTIF;
      
end Behavioral;

