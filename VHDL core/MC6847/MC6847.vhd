----------------------------------------------------------------------------------
-- Author: D Laurens 
-- 
-- Create Date: 03.11.2016 12:13:54
-- Design Name: 
-- Module Name: MC6847 - Behavioral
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
-- 
-- MC6847 circuit emulation
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity MC6847 is
   port ( an_g        : in    std_logic; 
          an_s        : in    std_logic; 
          CLK         : in    std_logic; 
          css         : in    std_logic; 
          gm0         : in    std_logic; 
          gm1         : in    std_logic; 
          gm2         : in    std_logic; 
          intn_ext    : in    std_logic; 
          inv_Char    : in    std_logic; 
          RAMData     : in    std_logic_vector (7 downto 0); 
          VGA_BLUE    : out   std_logic; 
          VGA_GREEN   : out   std_logic; 
          VGA_HSYNC_n  : out   std_logic; 
          VGA_RED     : out   std_logic; 
          VGA_VSYNC_n : out   std_logic;
          RAMAddr     : out   std_logic_vector (12 downto 0)
         );
end MC6847;

architecture BEHAVIORAL of MC6847 is
   signal ROMAddr   : std_logic_vector (8 downto 0);
   signal ROMData   : std_logic_vector (7 downto 0);
   
begin
   CHARROM : entity work.VDU_ROM
      port map (ADDR => ROMAddr,
                CLK  => CLK,
                DATA => ROMData
               );
   
   Controller : entity work.MC6847_VDU
      port map (an_g     => an_g,
                an_s     => an_s,
                Clock    => CLK,
                css      => css,
                gm0      => gm0,
                gm1      => gm1,
                gm2      => gm2,
                intn_ext => intn_ext,
                inv_Char => inv_Char,
                RamData  => RAMData,
                RomData  => ROMData,
                blue     => VGA_BLUE,
                green    => VGA_GREEN,
                h_sync_n => VGA_HSYNC_n,
                RamAddr  => RAMAddr,
                red      => VGA_RED,
                RomAddr  => ROMAddr,
                v_sync_n => VGA_VSYNC_n
               );
   
end BEHAVIORAL;

