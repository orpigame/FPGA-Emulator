----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date:    14:49:30 05/19/2016 
-- Design Name: 
-- Module Name:    Top_Level - Behavioral 
-- Project Name: 
-- Target Devices: XC7A35T
-- Tool versions: 
-- Description: 
--
-- Dependencies:  
--
-- Revision: 
-- Revision 1.00 - File Created
-- Additional Comments: 
--
-- Emulation of the VG5000 on a Xilinx Spartan-7 FPGA.
-- Display on a VGA screen at a resolution of 1024x768 at 60Hz.
-- Support for a PS/2 keyboard as an input interface.
-- Program transmission and reception are handled via a serial link,
-- utilizing CLOAD/CSAVE routines.
-- System RAM is implemented using the FPGA's internal block RAM.
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all; 

library UNISIM;
use UNISIM.Vcomponents.ALL;


entity Top_Level is
  port ( Clk         : in    std_logic; 
         Ps2_Clk     : in    std_logic; 
         Ps2_Data    : in    std_logic; 
         Rst         : in    std_logic; 
         RX          : in    std_logic; 
         TONE        : out   std_logic; 
         TX          : out   std_logic; 
         VGA_HSYNC_n : out   std_logic; 
         VGA_VSYNC_n : out   std_logic;
         rgb         : out   std_logic_vector(11 downto 0) 
        );
end Top_Level;

architecture BEHAVIORAL of Top_Level is
  
-- Time constant for VSYNC resynchronization
-- calculated based on Clk4Mhz
  constant VsyncHighLevel: integer := 14000-1; -- 4Mhz/14000-1 = 286, i.e. 1/286 = 3.49ms
  constant VsyncLowLevel : integer := 500;     -- 4Mhz/500 = 8000, i.e. 1/8000 = 125us
  
  signal Count           : integer range 0 to VsyncHighLevel;
  
  -- Signals
  signal Clk4Mhz           : std_logic;
  signal Clk130Mhz         : std_logic;
  signal Clk32Mhz          : std_logic;
  signal Hard_Rst_n        : std_logic;
  signal IORQ_n            : std_logic;
  signal IRam_wr           : std_logic;
  signal IRam_wr0          : std_logic;
  signal K7                : std_logic;
  signal MREQ_n            : std_logic;
  signal RD_n              : std_logic;
  signal DS                : std_logic;
  signal AS                : std_logic;
  signal WR_n_VDU          : std_logic;
  signal Reset             : std_logic;
  signal Reset_n           : std_logic;
  signal RFSH_n            : std_logic;
  signal SynchroFrame      : std_logic:=ACTIF;
  signal TopVsync          : std_logic;
  signal Tone_Cs           : std_logic;
  signal WR_n              : std_logic;
  signal VGA_VSYNC_DUMMY_n : std_logic;
  signal Overlay           : std_logic;
        
  signal DI                : std_logic_vector(7 downto 0);
  signal DO                : std_logic_vector(7 downto 0);
  signal QEF9345           : std_logic_vector(7 downto 0);
  signal QIntRam           : std_logic_vector(7 downto 0);
  signal QIntRam0          : std_logic_vector(7 downto 0);
  signal QKeyboard         : std_logic_vector(7 downto 0);
  signal Qrom              : std_logic_vector(7 downto 0);
  signal QTape             : std_logic_vector(7 downto 0);
  signal A                 : std_logic_vector(15 downto 0);
   
  signal RisingVsync       : std_logic_vector(1 downto 0) :="00";
  signal STEP              : std_logic_vector(1 downto 0) :="00";
 
  -- Clock counter 
  signal CntClockCPU       : std_logic_vector(2 downto 0);
   
   -- AS and DS signals for VDU management
   signal fAS              : std_logic;
   signal RisingAS         : std_logic_vector(1 downto 0); 
  
   -- alias
  alias RED                : std_logic is RGB(3);
  alias GREEN              : std_logic is RGB(7);
  alias BLUE               : std_logic is RGB(11);

begin
  -- Not reset
  Reset <= not Reset_n; 
             
   -- Clock system 32Mhz MCU, 130Mhz VDU
   SysClock : entity work.ClockGen
     port map (reset     => INACTIF,
               ClkIn     => Clk, 
               Clk130Mhz => Clk130Mhz,
               Clk32Mhz  => Clk32Mhz,
               Locked    =>  Reset_n
              );
  
  -- Z80  
  CPU : entity work.T80se
    port map ( BUSRQ_n => ACTIF,
               CLKEN   => ACTIF,
               CLK_n   => Clk4Mhz,
               DI      => DI,
               INT_n   => SynchroFrame,
               NMI_n   => Hard_Rst_n,
               RESET_n => Reset_n,
               WAIT_n  => ACTIF,
               A       => A,
               BUSAK_n => open,
               DO      => DO,
               HALT_n  => open,
               IORQ_n  => IORQ_n,
               MREQ_n  => MREQ_n,
               M1_n    => open,
               RD_n    => RD_n,
               RFSH_n  => RFSH_n,
               WR_n    => WR_n
             );
  
  
  -- Address decoder
  Decodeur : entity work.AddressDecoder
  port map ( Address   => A,
             IORQ_n    => IORQ_n,
             MREQ_n    => MREQ_n,
             QEF9345   => QEF9345,
             QIntRam   => QIntRam,
             QIntRam0  => QIntRam0,
             QKeyboard => QKeyboard,
             Qrom      => Qrom,
             QTape     => QTape,
             RFSH_n    => RFSH_n,
             WR_n      => WR_n,
             RD_n      => RD_n,
             WR_n_VDU  => WR_n_VDU,
             Dout      => DI,
             AS        => AS,
             DS        => DS,
             IRam_wr   => IRam_wr,
             IRam_wr0  => IRam_wr0,
             K7        => K7,
             Tone      => Tone_Cs
           );
           
  -- ROM system 0x0000h..0x3FFFh --> 16KB
  SystemROM : entity work.ROM
    port map ( ADDR => A(13 downto 0),
               CLK  => Clk4Mhz,
               DO   => Qrom
              );
                       
  -- RAM system 0x4000h..0xBFFFh --> 32KB RAM
  SystemRAM0 : entity work.RAM0
    port map ( ADDR  => A(14 downto 0),
               CLK   => Clk4Mhz,
               DI    => DO,
               WE(0) => IRam_wr,
               DO    => QIntRam
             );  
  
  -- RAM system 0xC000h..0xFFFFh --> 16KB RAM
  SystemRAM1 : entity work.RAM1
    port map ( ADDR  => A(13 downto 0),
               CLK   => Clk4Mhz,
               DI    => DO,
               WE(0) => IRam_wr0,
               DO    => QIntRam0
             );
           
  -- EF9345 custom
  VDU : entity work.EF9345
    port map ( AS         => fAS, 
               Clk        => Clk130Mhz,
               CS_n       => INACTIF,
               Data_In    => DO,
               DS         => DS, 
               RW         => WR_n_VDU,
               BLUE       => BLUE,
               Data_Out   => QEF9345,
               GREEN      => GREEN,
               H_Sync_n   => VGA_HSYNC_n,
               RED        => RED,
               Overlay    => Overlay,
               HP         => OPEN,
               V_Sync_n   => VGA_VSYNC_DUMMY_n
             );
  
  -- Keyboard
  PS2 : entity work.Keyboard
    port map ( A          => A(2 downto 0),
               Clk        => Clk32Mhz,
               Ps2_clk    => Ps2_Clk,
               Ps2_data   => Ps2_data,
               RD_n       => RD_n,
               Reset      => Reset,
               Hard_Rst_n => Hard_Rst_n,
               KeyData    => QKeyboard
             );
  
  -- Tape and debug UART 
  UART : entity work.MiniUART
    port map ( Addr     => A(1 downto 0),
               Clk      => Clk32Mhz,
               Cs       => K7,
               Data_In  => DO,
               Rd_n     => RD_n,
               Rst      => Reset,
               Rw_n     => WR_n,
               Rx       => RX,
               Data_Out => QTape,
               TX       => TX
             );

---------------------------------------------
--               Clock 4Mhz                --
---------------------------------------------
process(Reset, Clk32Mhz, CntClockCPU) 
begin
  if(Reset=ACTIF) then
    CntClockCPU <= (others=>'1');
  --
  elsif rising_edge(Clk32Mhz) then
    CntClockCPU <= CntClockCPU - 1;
  end if;
end process;

Clk4Mhz <= CntClockCPU(2);

--------------------------------------------------------------------
-- Synchronization of AS signal for the EF9345 module
--          ____      ____
--         | AS |    | DS |
--_________|    |____|    |________________________________________
--
--
process(Clk32Mhz)
begin
  if rising_edge(Clk32Mhz) then
    -- Shift registers
    RisingAS  <= RisingAS(0)&AS; 
  end if;    
end process;

-- AS signal synchronous to the 32 MHz clock
fAS  <= ACTIF when(RisingAS="01") else 
        INACTIF;

---------------------------------------------
--           Sound management              --
---------------------------------------------
process(DO(3), WR_n, Tone_Cs)
begin
  -- Locking of bit 3 of the data bus
  if (Tone_Cs=ACTIF and WR_n=INACTIF) then
    Tone <= DO(3);
  end if;
end process; 

-----------------------------------------------------
--                                                 --
-- VSYNC signal resynchronization routine          --
--                                                 --
-- To ensure the interrupt routine executes        --
-- correctly during the VBLANK period, this signal --
-- is delayed by a few milliseconds.               --
-- Incorrect timing results in the appearance of   --
-- unwanted horizontal lines in the border area    --
-- whenever the keyboard is accessed.              --
--                                                 --
-----------------------------------------------------
process(Clk4Mhz, STEP, TopVsync, Count)
begin
  if rising_edge(Clk4Mhz) then
    -- SHIFT signal VGA_VSYNC_DUMMY
    RisingVsync <= RisingVsync(0)&VGA_VSYNC_DUMMY_n;
    if (STEP="00") then
      SynchroFrame <= ACTIF;
      -- Waiting for the VBLANK synchronization signal
      if (TopVsync=ACTIF) then 
        -- Counter reset
        Count <= 0;
        STEP  <= "01";
      end if;
    -- Synchro Frame signal status
    elsif (STEP="01") then
      if (Count=VsyncHighLevel) then
        SynchroFrame <= INACTIF;
        Count        <= 0;
        STEP         <= "10";
      -- Counter
      else
       Count <= Count + 1;
     end if;
    -- Low state of the counter
    else
      if (Count=VsyncLowLevel) then
        -- Counter reset
        Count <= 0;
        STEP <= "00";
      -- Counter
      else
        Count <= Count + 1;
      end if;
    end if;  
  end if;
end process;

-- Trigger on the falling edge of the VBLANK signal
TopVsync <= ACTIF when(RisingVsync="01") else 
            INACTIF;
 
-- VGA control
VGA_VSYNC_n <= VGA_VSYNC_DUMMY_n;  
 
  
--RGB(2 downto 0)  <= "11"&overlay; -- RED
--RGB(6 downto 4)  <= "11"&overlay; -- GREEN 
--RGB(10 downto 8) <= "111"; -- BLUE 

RGB(2 downto 0)  <= "111"; -- RED
RGB(6 downto 4)  <= "111"; -- GREEN 
RGB(10 downto 8) <= "111"; -- BLUE 

end BEHAVIORAL;