---------------------------------------------------------------------------
-- Author: D.LAURENS   
-- 
-- Create Date:    14:49:30 02/07/2026 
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
-- Emulation of an ALICE 32/90 computer
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use ieee.numeric_std.ALL;

entity Top_Level is
   port ( Clk         : in    std_logic; 
          Ps2_Clk     : in    std_logic; 
          Ps2_Data    : in    std_logic; 
          Reset       : in    std_logic; 
          TONE        : out   std_logic; 
          VGA_HSYNC_n : out   std_logic; 
          VGA_VSYNC_n : out   std_logic;  
          rgb         : out   std_logic_vector(11 downto 0); 
          PORTB       : inout std_logic_vector(4 downto 0)); -- PORTB[4]=TX, PORTB[3]=RX
end Top_Level;

architecture BEHAVIORAL of Top_Level is

   -- Constant definition
   constant  INACTIF   : std_logic:='0';
   constant  ACTIF     : std_logic:='1';
   
   -- Clock signals
   signal E             : std_logic; -- MCU clock around 1Mhz
   signal E_n           : std_logic; -- negative MCU clock around 1Mhz
   signal Clk32Mhz      : std_logic; -- Internal clock 32Mhz

   -- Signal definition   
   signal Clk130Mhz     : std_logic;
   signal EF9345_Cs_n   : std_logic;
   signal RW            : std_logic;
   signal vma           : std_logic;
   signal AS            : std_logic;
   signal Sound_Cs      : std_logic;
   signal RAM_CS        : std_logic;  
   signal Key_CS        : std_logic;
   signal Mode          : std_logic;
   signal Overlay       : std_logic;  
                 
   signal KeyData       : std_logic_vector(5 downto 0);
   signal AD            : std_logic_vector(7 downto 0);
   signal PORTA         : std_logic_vector(7 downto 0);
   signal QEF9345       : std_logic_vector(7 downto 0);
   signal QRAMDBG       : std_logic_vector(7 downto 0);
   signal QRAM          : std_logic_vector(7 downto 0);
   signal Rom_Data_Out  : std_logic_vector(7 downto 0);
   signal Cpu_Data_In   : std_logic_vector(7 downto 0);
   signal Cpu_Data_Out  : std_logic_vector(7 downto 0);      
   signal Cpu_Addr      : std_logic_vector(15 downto 0);

   -- AS and DS signals for VDU management
   signal fmE           : std_logic;
   signal Shift_E       : std_logic_vector(2 downto 0); 
       
   -- alias
   alias RED            : std_logic is RGB(3);
   alias GREEN          : std_logic is RGB(7);
   alias BLUE           : std_logic is RGB(11);
 
begin
   -- Clock 32Mhz MCU, 130Mhz VDU
   SysClock : entity work.ClockGen
     port map (reset     => INACTIF,
               ClkIn     => Clk, 
               Clk130Mhz => Clk130Mhz,
               Clk32Mhz  => OPEN
              );

   -- Keyboard
   Keyboard : entity work.Keyboard
     port map (Clk      => Clk32Mhz,
               PORTA    => PORTA,
               Ps2_clk  => Ps2_Clk,
               Ps2_data => Ps2_Data,
               Reset    => Reset,
               Rw       => RW,
               Key_cs   => Key_cs,
               Mode     => Mode,
               KeyData  => KeyData,
               SHIFT    => PORTB(1)
              );
   
   CUSTOM_MC6801 : entity work.CustomMCU6801
     port map (Clk      => Clk32Mhz,
               Data_In  => Cpu_Data_In,
               NMI      => INACTIF,
               IRQ      => INACTIF,
               Rst      => Reset,
               Address  => Cpu_Addr,
               Data_Out => Cpu_Data_Out,
               rw       => RW,
               vma      => vma,
               E        => E,
               PORTA    => PORTA,
               PORTB    => PORTB
              );
            
   DECODER : entity work.AddressDecoder
     port map (Address      => Cpu_Addr,
               QEF9345      => QEF9345,
               QKeyboard    => KeyData,
               Qram         => QRAM,
               QramDBG      => QRAMDBG,
               Qrom         => Rom_Data_Out,
               RW           => RW,
               vma          => vma,
               Key_CS       => Key_CS,
               Data_Out     => Cpu_Data_In,
               EF9345_cs_n => EF9345_Cs_n,
               Sound_Cs    => Sound_Cs,
               RAM_CS      => RAM_CS
               );
   
   -- System ROM $FFFF - $C000 --> 16 KB external ROM
   ROM_SYSTEM : entity work.ROM
     port map (ADDR => Cpu_Addr(13 downto 0),
               CLK  => Clk32Mhz,
               DO   => Rom_Data_Out
              );
   
   -- DEBUG monitor address ($2E00 - $2FFF)
   ROM_MONITOR : entity work.ROM_MONITOR
     port map (ADDR => Cpu_Addr(8 downto 0),
               CLK  => Clk32Mhz,
               DATA => QRAMDBG
              );

   -- System RAM addressing ($3000 - $AFFF) --> 32 KB                
   RAM_SYSTEM : entity work.RAM32K
     port map (CLK   => Clk32Mhz,
               WE(0) => RAM_CS,
               ADDR  => Cpu_Addr(14 downto 0),
               DI    => Cpu_Data_Out,
               DO    => QRAM
              );
       
   VDU_EF9345 : entity work.EF9345
     port map ( Clk        => Clk130Mhz,
                CS_n       => EF9345_Cs_n,
                Data_In    => AD,
                DS         => E_n,
                AS         => AS,
                RW         => RW,
                BLUE       => BLUE,
                Data_Out   => QEF9345,
                GREEN      => GREEN,
                H_Sync_n   => VGA_HSYNC_n,
                RED        => RED,
                V_Sync_n   => VGA_VSYNC_n,
                HP         => Clk32Mhz,
                Overlay    => Overlay
               );

--------------------------------------------
--              Mode                      --
--------------------------------------------

-- Mode is ACTIVE when address 0xF86C
-- is pointed to in ROM.
-- This address points to the instruction bsr POLCA,
-- which is the routine for processing a key
-- from the keyboard.
Mode <= ACTIF when(Cpu_Addr=x"F86C") else 
        INACTIF; 
        
--------------------------------------------
--              Sound module              --
--------------------------------------------
process(E, Sound_Cs)
begin
  if rising_edge(E) then
    if (Sound_Cs=ACTIF) then
      Tone <= Cpu_Data_Out(7);
    end if;
  end if;      
end process; 

-------------------------------------------------------------------------------------
--  AS and DS pulse generation                                                     --
--                                                                                 --
--                                                                                 --
--         ____________________________________                                    --
--        |                                    |                                 | --
-- E      |                                    |_________________________________| --
--                                                                                 --
--                                                                                 --
--                                                                                 --
--                                              _________________________________  --
--        |                                    |                                 | --
-- DS     |____________________________________|                                 | --
--                                                                                 --
--                                                                                 --
--                  ____                                                           --
-- AS              | AS |                                                          --
--        _________|    |__________________________________________________________--
--                                                                                 --
--                                                                                 --
--        _________          __________________________________________________    --
-- CS    |         |        |                                                      --
--       |         |________|                                                      --
--                                                                                 --
--                                                                                 --                        
--                  _________                        ______                        --
-- READ            | ADDRESS |                      | DATA |                       --
-- WRITE  _________|  7:0    |______________________| 7:0  |______________________ --
--                                                                                 --
--  AS/DS pulse generation                                                         --
-------------------------------------------------------------------------------------
process(Reset, Clk32Mhz, Shift_E, fmE, AS, Cpu_Addr, Cpu_Data_Out)
variable go  : std_logic;
variable MAE : integer range 0 to 4;
   
begin
  if(Reset=ACTIF) then
    AS  <= INACTIF;
    Go  := INACTIF;
    MAE := 0;
      
  -- Rising-edge sensitivity
  elsif rising_edge(Clk32Mhz) then
    -- Shift register
    Shift_E <= Shift_E(1 downto 0)&E;
    --
    case MAE is
      when 0 => 
        if(fmE=ACTIF) then
          -- High level AS
          AS  <= ACTIF;
          AD  <= Cpu_Addr(7 downto 0);
        end if;
      --  
      when 1  =>
        AD <= Cpu_Addr(7 downto 0); 

      -- Low level AS
      when 2|3 => 
        AS <= INACTIF;
         
      -- Low level AS
      when others =>
        AD  <= Cpu_Data_Out;
        Go  := INACTIF;
        AS  <= INACTIF;

    end case; 
    
    -- Second FSM case
    if(fmE=ACTIF) then
      Go  := ACTIF;
      MAE := 1;
    -- FSM counter
    elsif(Go=ACTIF) then
      MAE := MAE + 1;
    -- Counter reset
    else
      MAE := 0;
    end if;
  end if;
end process;

-- Rising-edge sensitivity on clock E
fmE <= ACTIF when(Shift_E="001") else 
       INACTIF;
        
-- DS VDU signal       
E_n <= not E;

RGB(2 downto 0)  <= "11"&overlay; -- RED
RGB(6 downto 4)  <= "11"&overlay; -- GREEN 
RGB(10 downto 8) <= "111";        -- BLUE 
   
end BEHAVIORAL;