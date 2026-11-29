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
-- Emulation of a HECTOR I computer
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
          LED         : out   std_logic; 
          Tone        : out   std_logic; 
          VGA_HSYNC_n : out   std_logic; 
          VGA_VSYNC_n : out   std_logic;
          rgb         : out   std_logic_vector(11 downto 0)
        );
end Top_Level;

architecture BEHAVIORAL of Top_Level is
   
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
  signal RAM_WR        : std_logic;
  signal REG_COLOURA   : std_logic;
  signal REG_COLOURB   : std_logic;
  signal HalfTone      : std_logic;
  signal Wr_IO         : std_logic;
  signal K7            : std_logic;
  signal TopPot        : std_logic;
  signal RED           : std_logic;
  signal GREEN         : std_logic;
  signal BLUE          : std_logic;
  signal Int_VSYNC_n   : std_logic;
  signal MAE           : std_logic;
    
  signal Fire          : std_logic_vector(1 downto 0);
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
  signal QDBG          : std_logic_vector(7 downto 0);
  signal QRam          : std_logic_vector(7 downto 0);
  signal QRom          : std_logic_vector(7 downto 0); 
  signal QVideo        : std_logic_vector(7 downto 0);

  signal VIDEORAM_Addr : std_logic_vector(13 downto 0);  
  signal A             : std_logic_vector(15 downto 0);
   
  -- Interrupt counter
  signal CntTop        : integer range 0 to T10us;
   
  -- Clock counters
  signal CntClockCPU   : integer range 0 to H1Frequency:=0;
  signal CPUDivision   : integer range 0 to H1Frequency;
  
  -- VSYNC detection
  signal RisingVSYNC   : std_logic_vector(2 downto 0);
  signal Fd            : std_logic;

begin
  -- CPU RESET
  Rst_n <= Reset_n;
  -- Module RESET
  Reset_PLL <= not Reset_n;
  -- Reset System
  Rst_System <= Rst or ResetCPU;

  -- Clock generator
  -- Clkin   => 100Mhz
  -- Clk_Out => 50Mhz
  SysClock : entity work.ClockGen
    port map (ClkIn    => Clk,
              Clk50Mhz => Clk50Mhz,
              Locked   => Reset_n, 
              Reset    => Rst_System
             );
    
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
         
  Video_Controller : entity work.VDU 
   port map ( Rst         => Reset_PLL,
              CLK         => Clk50Mhz,
              Resolution  => LowResolution,
              REG_COLOURA => REG_COLOURA,
              REG_COLOURB => REG_COLOURB,
              DI          => DO(6 downto 0),
              QVideo      => QVideo,
              RAMAddr     => VIDEORAM_Addr,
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

  PS2_Controler : entity work.Keyboard
    port map (Clk        => Clk50Mhz,
              Address    => A(2 downto 0),
              Ps2_clk    => Ps2_Clk,
              Ps2_data   => Ps2_Data,
              Reset      => Reset_PLL,
              RD_n       => RD_n,
              ResetCPU   => ResetCPU,
              Fire       => Fire, -- Joystick FIRE button
              POT        => POT,
              QJoystick  => QJoystick,
              KeyData    => QKeyboard
             );
           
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
            
  Decodeur : entity work.AddressDecoder
    port map ( MREQ_n      => MREQ_n,
               IORQ_n      => IORQ_n,
               WR_n        => WR_n,
               QJoystick   => QJoystick,
               QIO         => QIO,
               QTape       => QTape,
               QDBG        => QDBG,
               QRam        => QRam,
               QRom        => QRom, 
               QKeyboard   => QKeyboard,
               Address     => A,
               RAM_WR      => RAM_WR,
               REG_COLOURA => REG_COLOURA,
               REG_COLOURB => REG_COLOURB,
               Wr_IO       => Wr_IO,
               K7          => K7,
               Dout        => DI
              );

  -- Main ROM : $0000..$FFF
  SystemROM: entity work.ROM
    port map ( CLK  => Clk50Mhz,
               DATA => QRom,
               ADDR => A(11 downto 0) 
             );

  -- RAM : $4000..$7FFF            
  SystemRAM: entity work.RAM
    port map ( CLKA   => Clk50Mhz,
               WEA(0) => RAM_WR,
               ADDRA  => A(13 downto 0),
               DIA    => DO,
               DOA    => QRam,
               CLKB   => Clk50Mhz,
               WEB(0) => INACTIF,
               ADDRB  => VIDEORAM_Addr,
               DIB    => x"00",
               DOB    => QVideo               
             );
  
  -- DEBUG ROM ($8000h -- $81FFh)
  Moniteur: entity work.ROM_DBG 
    port map ( CLK  => Clk50Mhz,
               ADDR => A(8 downto 0),
               DATA => QDBG
              );

-----------------------------------------------------------------------
--                         CPU clock                                 --
--                                                                   --                     
-- CPU clock generation; the frequency is 1.781250Mhz                --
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

-- HECTOR 1 frequency 1.78Mhz,
CPUDivision <= H1Frequency;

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
-- X corresponds to the addressing of the ua9708 ADC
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
LED <= ACTIF when(Joy_Cmd="10001") else 
       INACTIF; 

-- Generation of the nINT interrupt signal and of the tick for the
-- potentiometer management.
-- The interrupt lasts 10us and is triggered on the falling edge
-- of the VGA vertical sync signal, i.e. every 60Hz rather than 50Hz.
process(Reset_PLL, Clk50Mhz, Fd, Int_VSYNC_n)
begin
  if (Reset_PLL=ACTIF) then
    nINT <= ACTIF;
  --  
  elsif rising_edge(Clk50Mhz) then
    RisingVSYNC <= RisingVSYNC(1 downto 0)&Int_VSYNC_n;
    --
    if(MAE=INACTIF) then
      if(Fd=ACTIF) then
        nINT   <= INACTIF;
        CntTop <= T10us;
        MAE    <= ACTIF;
      --
      else
        nINT <= ACTIF;      
      end if;
    --
    else
      --
      if(CntTop=0) then
        MAE  <= INACTIF;
      --
      else
        CntTop <= CntTop - 1;
      end if;
    end if;
  end if;     
end process;

-- Falling edge
Fd <= ACTIF when(RisingVSYNC="100") else
      INACTIF;
      
-- Top trimmer
TopPot <= ACTIF when(RisingVSYNC="110" or RisingVSYNC="100") else
          INACTIF;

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

