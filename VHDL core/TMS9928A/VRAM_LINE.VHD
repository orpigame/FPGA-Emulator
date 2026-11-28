-- BRAMGenerator 1.3 (Denis Laurens (c)2025) 
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use ieee.numeric_std.all;

Library UNIMACRO;
use UNIMACRO.vcomponents.all;

entity VRAM_LINE is
  port (
         RDCLK  : in  std_logic;
         WE     : in  std_logic_vector(0 downto 0);
         DO     : out std_logic_vector(3 downto 0);
         RDADDR : in  std_logic_vector(11 downto 0);
         WRCLK  : in  std_logic;
         DI     : in  std_logic_vector(3 downto 0);
         WRADDR : in  std_logic_vector(11 downto 0)
       );
end;

architecture RTL of VRAM_LINE is


begin  


VRAM_LINE0 : BRAM_SDP_MACRO
      generic map (
        BRAM_SIZE   => "18Kb", -- Target BRAM, "18Kb" or "36Kb"
        DEVICE      => "7SERIES", -- Target Device: "VIRTEX5", "7SERIES", "VIRTEX6, "SPARTAN6"
        WRITE_WIDTH => 4,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        READ_WIDTH  => 4,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        WRITE_MODE  => "WRITE_FIRST" -- "WRITE_FIRST", "READ_FIRST" or "NO_CHANGE"
      )
      port map ( DI     => DI(3 downto 0),
                 DO     => DO(3 downto 0),
                 RST    => '0',
                 REGCE  => '0',
                 RDADDR => RDADDR,
                 WRADDR => WRADDR,
                 RDCLK  => RDCLK,
                 WRCLK  => WRCLK,
                 RDEN   => '1',
                 WREN   => '1',
                 WE     => WE
               );

end RTL;
