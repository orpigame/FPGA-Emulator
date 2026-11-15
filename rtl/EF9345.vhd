-----------------------------------------------------------------------------------
-- Author: D.LAURENS                                                        --
--                                                                               --
-- Create Date:    14:49:30 01/07/2026                                           --  
-- Design Name:                                                                  --
-- Module Name:    EF9345 - Behavioral                                           -- 
-- Project Name:                                                                 --
-- Target Devices: XC7A35T                                                       --
-- Tool versions:                                                                --
-- Description:                                                                  --
--                                                                               --                                                                           
-- Dependencies:                                                                 --
--                                                                               --                                                                      
-- Revision:                                                                     --  
-- Revision 1.00 - File Created                                                  -- 
-- Additional Comments:                                                          -- 
--                                                                               -- 
-- Top level of the Thomson EF9345 VDU.                                          --  
--                                                                               --
-----------------------------------------------------------------------------------
--                                                                               --
--                     EF9345 FPGA Compatible Video Controller                   --
--                                                                               --
-- Module : EF9345                                                               --
--                                                                               --
-- Description : Top-level module of the EF9345 FPGA implementation.             --
--                                                                               --
-- Compatibility : Functionally compatible with the Thomson EF9345.              --
--                                                                               --
-- Notes : Internal implementation has been redesigned for FPGA technology       --
--         while preserving the externally observable behaviour expected by      --
--         the original hardware and software.                                   --
--                                                                               --
-----------------------------------------------------------------------------------

-----------------------------------------------------------------------------------
--                                                                               --
--                            Module Architecture                                --
--                                                                               --
-- Controller         : Video controller and command execution engine.            --
--                                                                               --
-- CharactersDecoder  : Character generator and character decoding logic.         --
--                                                                               --
-- VRAM               : Dual-port VRAM subsystem composed of multiple RAM blocks. --
--                                                                               --
-----------------------------------------------------------------------------------

-----------------------------------------------------------------------------------
--                                                                               --
--                           Clock and Video Timing                              --
--                                                                               --
-- Input Clock : 130 MHz                                                         --
--                                                                               --
-- The video output supports the XGA standard (1024 x 768 @ 60 Hz).              --
--                                                                               --
-- Pixel Clock      : 65 MHz                                                     --
-- Horizontal Rate  : 48.36 kHz                                                  --
-- Vertical Rate    : 60 Hz                                                      --
--                                                                               --
-- The 130 MHz system clock was selected to satisfy the internal processing      --
-- requirements imposed by the VGA video pipeline.                               --
--                                                                               --
-- This video resolution was chosen to preserve the original EF9345 display      --
-- aspect ratio while supporting both display modes.                             --
--                                                                               --
--  - 40 x 25 characters (320 x 250 pixels)                                      --
--  - 80 x 25 characters (480 x 250 pixels)                                      --
--                                                                               --
-- The pixel ratio between both modes is 3:2 because characters are encoded      --
-- using 8 pixels in 40-column mode and 6 pixels in 80-column mode.              --
--                                                                               --
-- To obtain identical display widths, character cells are internally expanded   --
-- to:                                                                           --
--                                                                               --
--   - 24 pixels (3 x 8) in 40-column mode                                       --
--   - 12 pixels (2 x 6) in 80-column mode                                       --
--                                                                               --
-- Both modes therefore produce an active display width of 960 pixels.           --
--                                                                               --
-- Each character is displayed over 30 scanlines (3 x 10), resulting in an       --
-- active display height of 750 pixels.                                          --
--                                                                               --
-----------------------------------------------------------------------------------

-----------------------------------------------------------------------------------
--                                                                               --
--                              VRAM Organization                                --
--                                                                               --
-- The implemented VRAM size is 8 KB instead of the 16 KB available in the       --
-- original EF9345.                                                              --
--                                                                               --
-- The memory subsystem is implemented using two 4 KB dual-port RAM blocks.      --
--                                                                               --
-- This architecture allows simultaneous video fetches and CPU read/write        --
-- accesses without memory arbitration conflicts.                                --
--                                                                               --
-----------------------------------------------------------------------------------

-----------------------------------------------------------------------------------
--                                                                               --
--                         Supported EF9345 Commands                             --
--                                                                               --
-- IND : Command execution                                                       --
-- VSM : Vertical blanking masking                                               --
-- VRM : S2 bit 2 reflects the VBLANK state                                      --
-- CLF : 24-bit page fill using registers R1, R2 and R3                          --
-- CLG : 16-bit page fill using registers R1, R2 and R3                          --
-- KRF : 24-bit / 16-bit character read or write (40-column mode)                --
-- KRL : 12-bit character read or write (80-column mode)                         --
-- OCT : Private memory byte read or write                                       --
-- MVB : Single buffer copy                                                      --
-- MVD : Double buffer copy                                                      --
-- MVT : Triple buffer copy                                                      --
-- INY : Increment Y register                                                    --
-- NOP : No operation                                                            --
--                                                                               --
-----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
library UNISIM;
use UNISIM.Vcomponents.ALL;

entity EF9345 is
   port ( Clk        : in    std_logic; 
          CS_n       : in    std_logic; 
          DS         : in    std_logic; 
          AS         : in    std_logic;
          RW         : in    std_logic; 
          Data_In    : in    std_logic_vector (7 downto 0); 
          BLUE       : out   std_logic; 
          GREEN      : out   std_logic; 
          RED        : out   std_logic;
          H_Sync_n   : out   std_logic; 
          V_Sync_n   : out   std_logic;
          Overlay    : out   std_logic;
          HP         : out   std_logic;
          Data_Out   : out   std_logic_vector (7 downto 0)
         );
end EF9345;

architecture BEHAVIORAL of EF9345 is

signal EnableLine    : std_logic;
signal VRAMWe        : std_logic_vector (7 downto 0);
signal QROM          : std_logic_vector (7 downto 0);
signal R1            : std_logic_vector (7 downto 0);
signal R2            : std_logic_vector (7 downto 0);
signal VRAM_Ad_MCU   : std_logic_vector (9 downto 0);
signal VRAM_Ad_DISP  : std_logic_vector (9 downto 0);
signal QinMCUVRAM    : std_logic_vector (63 downto 0);
signal QOutDisplay   : std_logic_vector (63 downto 0);
signal QOutMCUVRAM   : std_logic_vector (63 downto 0);
   
begin
   XLXI_5 : entity work.EF9345_Controller
      port map ( Clk           => Clk,
                 EnableLine    => EnableLine,
                 CS_n          => CS_n,
                 Data_In       => Data_In,
                 Data_Out      => Data_Out,
                 DS            => DS,
                 AS            => AS,
                 RW            => RW,
                 QInDisplay    => QOutDisplay,
                 QinMCUVRAM    => QOutMCUVRAM,
                 blue          => BLUE,
                 green         => GREEN,
                 H_Sync_n      => H_Sync_n,
                 red           => RED,
                 Overlay       => Overlay,
                 VRAM_Ad_MCU   => VRAM_Ad_MCU,
                 VRAM_Ad_DISP  => VRAM_Ad_DISP,
                 QOutMCUVRAM   => QinMCUVRAM,
                 VRAMWe        => VRAMWe,
                 V_Sync_n      => V_Sync_n,
                 HP            => HP
               );

   XLXI_8 : entity work.VRAM
      port map (Clk          => Clk,
                EnableLine   => EnableLine,
                WE           => VRAMWe,
                VRAM_Ad_DISP => VRAM_Ad_DISP,
                VRAM_Ad_MCU  => VRAM_Ad_MCU,
                QinMCUVRAM   => QinMCUVRAM,
                QOutMCUVRAM  => QOutMCUVRAM,
                QOutDisplay  => QOutDisplay
               );   
   
end BEHAVIORAL;