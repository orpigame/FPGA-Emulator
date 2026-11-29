----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date:    21:16:26 22/11/2016 
-- Design Name: 
-- Module Name: Top_Level - Behavioral
-- Project Name: 
-- Target Devices: XC7A35T
-- Tool Versions: 
-- Description: 
-- 
-- Dependencies: 
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments:
-- Emulation of a HECTOR MX40 computer
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all;

entity Top_Level is
   port ( Clk         : in    std_logic; 
          Ps2_Clk     : in    std_logic; 
          Ps2_Data    : in    std_logic; 
          Rst         : in    std_logic; 
          RX          : in    std_logic; 
          TX          : out   std_logic; 
          LED0        : out   std_logic; 
          LED1        : out   std_logic; 
          Tone        : out   std_logic; 
          VGA_HSYNC_n : out   std_logic; 
          VGA_VSYNC_n : out   std_logic;
          rgb         : out   std_logic_vector(11 downto 0)
        );
end Top_Level;

architecture BEHAVIORAL of Top_Level is
  
  -- Paging of the 0xC000h..0xFFFFh address range
  -- PAGE0 : VIDEO RAM
  constant VIDEO_RAM  : std_logic:='0'; 
  -- PAGE1 : PROGRAM RAM
  constant PROG_RAM   : std_logic:='1';
  
  -- ROM PAGE
  constant ROM_PAGE0  : std_logic_vector(1 downto 0):="00";  
  constant ROM_PAGE1  : std_logic_vector(1 downto 0):="01"; 
  constant ROM_PAGE2  : std_logic_vector(1 downto 0):="10"; 
   
  signal ClkCPU        : std_logic:=INACTIF;
  signal Clk50Mhz      : std_logic;
  signal IORQ_n        : std_logic;
  signal MREQ_n        : std_logic;
  signal RD_n          : std_logic;
  signal WR_n          : std_logic;
  signal Rst_System    : std_logic;
  signal Reset_n       : std_logic;
  signal Reset_PLL     : std_logic;
  signal ResetCPU      : std_logic;
  signal Rst_n         : std_logic;
  signal nINT          : std_logic;
  signal VRAMBR_CS     : std_logic;
  signal RAM_CS        : std_logic;
  signal RAM_CS1       : std_logic;
  signal VRAMHR_CS     : std_logic;
  signal VRAMHR_CS1    : std_logic;
  signal REG_COLOURA   : std_logic;
  signal REG_COLOURB   : std_logic;
  signal HalfTone      : std_logic;
  signal Wr_IO         : std_logic;
  signal K7            : std_logic;
  signal TopPot        : std_logic;
  signal RED           : std_logic;
  signal GREEN         : std_logic;
  signal BLUE          : std_logic;
  signal LatchMode     : std_logic;
  signal Page          : std_logic;
  signal LatchPage     : std_logic;
  signal Int_VSYNC_n   : std_logic;
 
  signal MAE           : std_logic_vector(1 downto 0):="00";  
  signal Fire          : std_logic_vector(1 downto 0);
  signal ROM_PAGE      : std_logic_vector(1 downto 0);
  signal ROM_PAGExx    : std_logic_vector(1 downto 0);
  signal Resolution    : std_logic_vector(1 downto 0);
  signal POT           : std_logic_vector(3 downto 0);
  signal Joy_Cmd       : std_logic_vector(4 downto 0);
  signal POT0          : std_logic_vector(6 downto 0);
  signal POT1          : std_logic_vector(6 downto 0);
  signal DI            : std_logic_vector(7 downto 0);
  signal DO            : std_logic_vector(7 downto 0);
  signal QJoystick     : std_logic_vector(7 downto 0);
  signal QIO           : std_logic_vector(7 downto 0);
  signal QKeyboard     : std_logic_vector(7 downto 0);
  signal QTape         : std_logic_vector(7 downto 0);
  signal QVramBR       : std_logic_vector(7 downto 0);
  signal QRam          : std_logic_vector(7 downto 0);
  signal QRam1         : std_logic_vector(7 downto 0);
  signal QVramHR       : std_logic_vector(7 downto 0);
  signal QVRam         : std_logic_vector(7 downto 0);
  signal QRom          : std_logic_vector(7 downto 0); 
  signal QRom0         : std_logic_vector(7 downto 0); 
  signal QRom1         : std_logic_vector(7 downto 0); 
  signal QRom2         : std_logic_vector(7 downto 0); 
  signal QVideo        : std_logic_vector(7 downto 0);
  signal QVideoBR      : std_logic_vector(7 downto 0);
  signal QVideoHR      : std_logic_vector(7 downto 0);

  signal VRAM_Addr     : std_logic_vector(13 downto 0);  
  signal A             : std_logic_vector(15 downto 0);
 
  -- Interrupt counter
  signal CntTop        : integer range 0 to T10us;
 
  -- Clock counters
  signal CntClockCPU : integer range 0 to H1Frequency:=0;
  signal CPUDivision : integer range 0 to H1Frequency;

begin
  -- CPU RESET
  Rst_n <= Reset_n;
  -- Module RESET
  Reset_PLL <= not Reset_n;
  -- Reset System
  Rst_System <= Rst or ResetCPU;
  
  -- Clock generator
  -- Clkin   => 12Mhz
  -- Clk_Out => 50Mhz
  SysClock : entity work.ClockGen
    port map (ClkIn    => Clk,
              Clk50Mhz => Clk50Mhz,
              Locked   => Reset_n, 
              Reset    => Rst_System
             );
  
  -- CPU T80 
  CPU : entity work.T80se
    port map ( BUSRQ_n => ACTIF,
               CLKEN   => ACTIF,
               CLK_n   => ClkCPU,
               DI      => DI,
               INT_n   => nINT,
               NMI_n   => ACTIF,
               RESET_n => Rst_n,
               WAIT_n  => ACTIF,
               A       => A,
               BUSAK_n => open,
               DO      => DO,
               HALT_n  => open,
               IORQ_n  => IORQ_n,
               MREQ_n  => MREQ_n,
               M1_n    => OPEN,
               RD_n    => RD_n,
               RFSH_n  => OPEN,
               WR_n    => WR_n
              );
  
  -- Video circuit
  Video_Controller : entity work.VDU 
    port map ( Rst         => Reset_PLL,
               CLK         => Clk50Mhz,
               REG_COLOURA => REG_COLOURA,
               REG_COLOURB => REG_COLOURB,
               Resolution  => Resolution,
               DI          => DO(6 downto 0),
               QVideo      => QVideo,
               RAMAddr     => VRAM_Addr,
               HalfTone    => HalfTone, -- Half-tone signal
               BLUE        => BLUE,
               GREEN       => GREEN,
               HSYNC_n     => VGA_HSYNC_n,
               RED         => RED,
               VSYNC_n     => Int_VSYNC_n
             );
             
   RGB_Converter : entity work.Basys3Converter             
   port map ( HalfTone => HalfTone,
              RED      => RED, 
              GREEN    => GREEN, 
              BLUE     => BLUE,
              RGB      => RGB 
            );

  -- Keyboard management
  PS2_Controler : entity work.Keyboard
    port map (Clk        => Clk50Mhz,
              Address    => A(2 downto 0),
              Ps2_clk    => Ps2_Clk,
              Ps2_data   => Ps2_Data,
              Reset      => Reset_PLL,
              RD_n       => RD_n,
              ResetCPU  => ResetCPU,
              Fire       => Fire, -- Joystick FIRE button
              POT        => POT,
              QJoystick  => QJoystick,
              KeyData    => QKeyboard
             );
  
  -- UART         
  UART : entity work.MiniUART
    port map ( Addr     => A(1 downto 0),
               Clk      => Clk50Mhz,
               Cs       => K7,
               Data_In  => DO,
               Rd_n     => RD_n,
               Rst      => Reset_PLL,
               Rw_n     => WR_n,
               Rx       => RX,
               Data_Out => QTape,
               TX       => TX
             );
  
  -- Address decoder
  Decoder   : entity work.AddressDecoder
    port map ( MREQ_n      => MREQ_n,
               IORQ_n      => IORQ_n,
               WR_n        => WR_n,
               QJoystick   => QJoystick,
               QIO         => QIO,
               QTape       => QTape,
               QVramHR     => QVramHR,
               QVramBR     => QVramBR, 
               QRam        => QRam, 
               QRom        => QRom, 
               QKeyboard   => QKeyboard,
               Address     => A,
               VRAMHR_CS   => VRAMHR_CS,
               VRAMBR_CS   => VRAMBR_CS,
               RAM_CS      => RAM_CS,
               LatchMode   => LatchMode, -- RAM/VRAM paging latch signal
               LatchPage   => LatchPage, -- PAGE_ROM latch signal
               ROM_PAGE    => ROM_PAGExx,
               REG_COLOURA => REG_COLOURA,
               REG_COLOURB => REG_COLOURB,
               Wr_IO       => Wr_IO,
               K7          => K7,
               Dout        => DI
              );

  ---------------------------------------------------------------------------------------------------------  
  -- The HECTOR MX40 uses a ROM_PAGE system to manage its ROMs.
  -- Three ROMs are available:
  -- ROM0, used for BASIC 3X,
  -- ROM1, used by default by the system,
  -- ROM2, used for ASSEMBLEX and MONITRIX.
  -- These PAGES are selected through the Z80 I/O PORT using OUT opcodes.
  -- 
  -- The following code snippets come from the program RAM
  --- BASIC 3X  
  -- PAGE ROM0 selected
  -- FE71 F3        DI     
  -- FE72 D340      OUT   (40),A  --> PAGE ROM0 selection
  -- FE74 C34100    JP    0041 
  --
  -- ASSEMBLEX  
  -- PAGE ROM2 selected
  -- FE94 D344      OUT   (44),A --> PAGE ROM2 selection
  -- FE96 C3243F    JP    3F24 
  --
  -- MONITRIX : 1st step
  -- PAGE ROM2 selected
  -- FE99 D344      OUT   (44),A --> PAGE ROM2 selection
  -- FE9B C3903F    JP    3F90 
  --
  -- Back to ROM1 by default
  -- PAGE ROM1 selected
  -- FE77 D341      OUT   (41),A --> PAGE ROM1 selection 
  -- FE79 FB        EI 
  -- FE7A C300C0    JP    C000 
  --
  -- The ROM_PAGE signal selects one of the 3 ROMs.
  --
  --   
  -- MAPPING HECTOR I
  -- ROM  : 0x0000h..0x3FFFh,   
  -- VRAM : 0x4000h..0x7FFFh, for the VDU+RAM interface
  -- RAM  : 0x8000h..0xBFFFh, user RAM
  -- RAM  : 0xC000h..0xFFFFh, system RAM
  
  -- MAPPING HECTOR MX40
  -- ROM   : 0x0000h..0x3FFFh,   
  -- RAM0  : 0x4000h..0x7FFFh, user RAM
  -- RAM1  : 0x8000h..0xBFFFh, user RAM
  -- VRAM  : 0xC000h..0xFFFFh, for the VDU+RAM interface
  -- 
  -- MEMORY PAGING
  -- The PAGE signal provides 16KB of RAM paging.
  -- If the signal is INACTIVE, the VRAM is accessible for read/write in the 0xC000h..0xFFFFh range (PAGE0),
  -- otherwise the RAM (SystemRAM1) is accessible for read/write (PAGE1).
  -- This technique allocates an additional 16KB memory area by hiding the VRAM from the CPU.

  -- 16KB PAGE_ROM0
  -- Located in the address range: 0x0000h..0x3FFFh
  MX40_ROM0: entity work.MX40C_PAGE0
    port map ( CLK  => ClkCPU,
               DO   => QRom0,
               ADDR => A(13 downto 0) 
              );  
             
  -- 16KB PAGE_ROM1
  -- Located in the address range: 0x0000h..0x3FFFh
  MX40_ROM1: entity work.MX40C_PAGE1
    port map ( CLK  => ClkCPU,
               DO   => QRom1,
               ADDR => A(13 downto 0) 
              ); 
              
  -- 16KB PAGE_ROM2
  -- Located in the address range: 0x0000h..0x3FFFh
  MX40_ROM2: entity work.MX40C_PAGE2
    port map ( CLK  => ClkCPU,
               DO   => QRom2,
               ADDR => A(13 downto 0) 
              );
              
  -- ROM selection according to the ROM_PAGE0 signal
  Qrom <= Qrom0 when(ROM_PAGE=ROM_PAGE0) else
          Qrom1 when(ROM_PAGE=ROM_PAGE1) else
          Qrom2;
          
  -- 16KB TRUE DUAL-PORT RAM
  -- This RAM is used as VRAM in the address range: 0x4000h..0x7FFFh.
  -- It provides the interface between the VDU and the CPU in HECTOR 1 low-resolution (BR) mode
  VRAMBR: entity work.VRAM
    port map ( CLKA   => ClkCPU,
               WEA(0) => VRAMBR_CS,
               ADDRA  => A(13 downto 0),
               DIA    => DO,
               DOA    => QVramBR,
               CLKB   => Clk50Mhz,
               WEB(0) => INACTIF,
               ADDRB  => VRAM_Addr, -- 16KB addressing
               DIB    => x"00",
               DOB    => QVideoBR               
             );

            
  -- 16KB RAM
  -- Located in the address range: 0x8000h..0xBFFFh
  SystemRAM: entity work.RAM
    port map ( CLK   => ClkCPU,
               WE(0) => RAM_CS,
               DI    => DO,
               DO    => QRam,
               ADDR  => A(13 downto 0) 
             );
 
  -- 16KB TRUE DUAL-PORT RAM
  -- This RAM is used as VRAM in the address range: 0xC000h..0xFFFFh
  -- It provides the interface between the VDU and the CPU in HECTOR HRX high-resolution (HR) mode
  VRAMHR: entity work.VRAM
    port map ( CLKA   => ClkCPU,
               WEA(0) => VRAMHR_CS1,
               ADDRA  => A(13 downto 0),
               DIA    => DO,
               DOA    => QVRam,
               CLKB   => Clk50Mhz,
               WEB(0) => INACTIF,
               ADDRB  => VRAM_Addr, -- 16KB addressing
               DIB    => x"00",
               DOB    => QVideoHR               
              );
               
  -- 16KB RAM
  -- Located at address 0xC000h..0xFFFFh, it maps the VRAM as PROGRAM RAM
   SystemRAM1: entity work.RAM
     port map ( CLK   => ClkCPU,
                WE(0) => RAM_CS1,
                DI    => DO,
                DO    => QRam1,
                ADDR  => A(13 downto 0) 
              );
 
-- VRAM output selection according to the resolution
QVideo <= QVideoHR when(Resolution=HighResolution) else 
          QVideoBR; 

-- Paging of the program RAM or of the VRAM, according to
-- the PAGE signal.
VRAMHR_CS1 <= VRAMHR_CS when(Page=VIDEO_RAM) else 
              INACTIF;
RAM_CS1    <= VRAMHR_CS when(Page=PROG_RAM) else 
              INACTIF;
QVRamHR    <= QVRam when(Page=VIDEO_RAM) else 
              QRam1;

----------------------------------------------------
-- Latch of the ROM to use                        --
-- ROM PAGE used by the MENU applications         --
-- ASSEMBLEX --> ROM2 selected                    --
-- BASIC 3X  --> ROM0 selected                    --
-- MONITRIX  --> ROM2 selected                    --
-- ROM1 is used by default                        --
----------------------------------------------------
process(Reset_PLL, ClkCPU, LatchPage, WR_n) 
begin
  if (Reset_PLL=ACTIF) then
    ROM_PAGE <= ROM_PAGE0;
  -- Rising edge
  elsif rising_edge(ClkCPU) then
    if (LatchPage=ACTIF and WR_n=INACTIF) then
      ROM_PAGE <= ROM_PAGExx;
    end if;
  end if;
end process;
 
------------------------------------------------------
--            LATCHMODE System management           --
--                                                  --
-- The Resolution signal switches between           --
-- BR and HR modes.                                 --
-- The Page signal selects the VRAM                 --
-- or the RAM located at 0xC000h..0xFFFFh.          --
-- Paging this memory area makes it possible        --
-- to increase the user memory by 16KB              --
--                                                  --
-- Address 0x0800h : VRAM selection                 --
--                                                  --
-- Address 0x0804h : VRAM selection                 --
--                   BR resolution                  --
--                                                  --
-- Address 0x0808h : RAM selection                  --
--                   HR resolution                  --
--                                                  --
-- Address 0x080Ch : RAM selection                  --
--                   BR resolution                  --
--                                                  --
-- In ROM_PAGE1, the resolution is switched to HR   --
------------------------------------------------------
process(ClkCPU) 
begin
  -- Sampled on the Z80 clock (no more clock made by the bus decoding):
  -- the T80 keeps WR_n low during exactly one ClkCPU cycle with a stable
  -- address, so LatchMode is seen once at the next rising edge.
  if rising_edge(ClkCPU) then
   if (LatchMode=ACTIF) then
    -- HR mode if bits 3..0 are INACTIVE (0x0800h)
    -- VIDEO RAM selected
    if (A(3 downto 0)="0000") then
      Page <= VIDEO_RAM; -- VRAM select

    -- BR mode if bit 2 is ACTIVE (0x0804h)
    -- VIDEO RAM selected
    elsif (A(3 downto 0)="0100") then
      Resolution <= LowResolution; -- BR resolution
      Page       <= VIDEO_RAM;     -- VRAM select

    -- HR mode if bit 3 is ACTIVE (0x0808h)
    -- RAM selected 0xC000h..0xFFFFh
    elsif (A(3 downto 0)="1000") then
      Resolution <= HighResolution; -- HR resolution
      Page       <= PROG_RAM;       -- RAM select

    -- BR mode and page selected if BIT3=BIT2=ACTIVE (0x080Ch)
    -- RAM selected 0xC000h..0xFFFFh
    elsif (A(3 downto 0)="1100") then
      Resolution <= LowResolution;  -- HR resolution
      Page       <= PROG_RAM;       -- RAM select
    end if; 
   end if;
  end if;
end process;

-----------------------------------------------------------------------
--                         CPU clock                                 --
--                                                                   --                     
-- CPU clock generation according to the selected resolution.        --
-- The frequency is 1.781250Mhz for HECTOR 1, and 5Mhz               --
--  for HECTOR HRX                                                   --
-----------------------------------------------------------------------
process(Clk50Mhz, CntClockCPU) 
begin
  if rising_edge(Clk50Mhz) then
    if (CntClockCPU=CPUDivision) then
      CntClockCPU <= 0;
      ClkCPU      <= not ClkCPU;  
    else
      CntClockCPU <= CntClockCPU + 1;
    end if;
  end if;
end process;

-- Divider selection to generate the frequency:
-- HECTOR 1 frequency 1.78Mhz,
-- HECTOR HRX frequency 5Mhz.
CPUDivision <= H1Frequency when(Resolution=LowResolution) else -- 1.781250Mhz
               H2Frequency; -- 5Mhz

-------------------------------------------  
-- Joystick FIRE button management       --
-------------------------------------------
process(ClkCPU, Wr_IO)
begin
  if rising_edge(ClkCPU) then
    -- Write to address $3000h for joystick processing
    if (Wr_IO=ACTIF) then
      Joy_Cmd <= DO(7 downto 3); -- Keep only the last 5 bits
    end if;      
  end if;
end process;  

-----------------------------------------------------
-- Increment/decrement of the counters             --
-- tied to the port0 and port1 joystick            --
-- potentiometers.                                 --
-----------------------------------------------------
process(Reset_PLL, Clk50Mhz, TopPot)
begin
  if (Reset_PLL=ACTIF) then
    POT0 <= "1000000";
    POT1 <= "1000000";
  -- Clock rising edge
  elsif rising_edge(Clk50Mhz) then
    -- Update of the potentiometer values
    if (TopPot=ACTIF) then
      -- POT0 left
      if (POT(0)=ACTIF) then
        -- POT0 clamping
        if (POT0)>"0000000" then
          POT0 <= POT0-1;
        end if;
      -- POT0 right
      elsif (POT(1)=ACTIF) then
        -- POT0 clamping
        if (POT0)<"1111111" then
          POT0 <= POT0+1;
        end if;
      end if;
      
      -- POT1 left
      if (POT(2)=ACTIF) then
        -- POT1 clamping
        if (POT1)>"0000000" then
          POT1 <= POT1-1;
        end if;
      -- POT1 right
      elsif (POT(3)=ACTIF) then
        -- POT1 clamping
        if (POT1)<"1111111" then
          POT1 <= POT1+1;
        end if;
      end if;
    end if;
  end if;
end process;

-- Joystick FIRE/POTENTIOMETER button management
--            X                 Y
--   $B0  --> 10110000       $5FFCh  --> SPARE  
--   $A8  --> 10101000       $5FFBh  --> RIGHT JOYSTICK POTENTIOMETER
--   $A0  --> 10100000       $5FFAh  --> RIGHT JOYSTICK FIRE
--   $98  --> 10011000       $5FF9h  --> SPARE
--   $90  --> 10010000       $5FF8h  --> LEFT JOYSTICK POTENTIOMETER
--   $88  --> 10001000       $5FF7h  --> LEFT JOYSTICK FIRE
--
-- X corresponds to the addressing of the ea9708 ADC
-- bit7 : RAMP START, start of conversion
-- bit6 : C, selection input
-- bit5 : B, selection input
-- bit4 : A, selection input
-- bit3 : sb
-- bit7 : sa
QIO <= Fire(1)&"0000000" when(Joy_Cmd="10100") else -- x"A0"
       Fire(0)&"0000000" when(Joy_Cmd="10001") else -- x"88"
       '0'&POT1          when(Joy_Cmd="10101") else -- x"A8"    
       '0'&POT0          when(Joy_Cmd="10010") else -- x"90"         
       x"00"             when(Joy_Cmd="10110") else -- x"B0"   
       x"00"             when(Joy_Cmd="10011") else -- x"98"  
       x"80";

-- Activity LED
LED0 <= ACTIF when(Joy_Cmd="10001") else 
        INACTIF; 

-- BR/HR switching LED
LED1 <= Resolution(0); 
   
-- Generation of the nINT interrupt signal and of the tick for the
-- potentiometer management.
-- The interrupt lasts 10us and is triggered on the falling edge
-- of the VGA vertical sync signal, i.e. every 60Hz rather than 50Hz.
process(Reset_PLL, Clk50Mhz,Int_VSYNC_n)
begin
  if (Reset_PLL=ACTIF) then
    nINT   <= INACTIF;
    TopPot <= INACTIF;
  --  
  elsif rising_edge(Clk50Mhz) then
    if(MAE="00") then
      nINT <= ACTIF;
      if(Int_VSYNC_n=INACTIF) then
        TopPot <= ACTIF;
        MAE    <= "01";
      end if;
    --
    elsif(MAE="01") then
      MAE    <= "10";  
    --
    elsif(MAE="10") then
      TopPot <= INACTIF;
      CntTop <= T10us;
      MAE    <= "11";  
    --    
    -- 10us interrupt pulse, then wait for the end of the vertical
    -- sync (64us) before re-arming: one interrupt and one
    -- potentiometer tick per frame.
    else
      if(CntTop=0) then
        nINT <= ACTIF;
        if(Int_VSYNC_n=ACTIF) then
          MAE <= "00";
        end if;
      else
        nINT   <= INACTIF;
        CntTop <= CntTop - 1;
      end if;
    end if;
  end if;     
end process;

-----------------------------------------------------------------------
--                         Sound section                             --
--                                                                   --
-- SN76477 driven by the audio bus (writes at 0x2000 / 0x2800), the  --
-- mixer select (bits 2..0 of 0x3000) and the 1-bit sound (bit 7 of  --
-- 0x1800). 1-bit sigma-delta output for the passive buzzer on Tone. --
-----------------------------------------------------------------------
Sound : entity work.HectorSound
  port map ( Rst    => Reset_PLL,
             Clk    => Clk50Mhz,
             A      => A,
             DO     => DO,
             MREQ_n => MREQ_n,
             WR_n   => WR_n,
             Wr_IO  => Wr_IO,
             WrColB => REG_COLOURB,
             Tone   => Tone,
             Sample => open
           );
 
-- Vertical sync
VGA_VSYNC_n <= Int_VSYNC_n;
 
end BEHAVIORAL;

