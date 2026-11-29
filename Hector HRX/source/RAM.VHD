-- BRAMGenerator (Denis Laurens (c)2017) 
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use ieee.numeric_std.all;

Library UNIMACRO;
use UNIMACRO.vcomponents.all;

entity RAM is
  port (
         CLK  : in  std_logic;
         WE   : in  std_logic_vector(0 downto 0);
         DI   : in  std_logic_vector(7 downto 0);
         DO   : out std_logic_vector(7 downto 0);
         ADDR : in  std_logic_vector(13 downto 0)
       );
end;

architecture RTL of RAM is


begin  


RAM0 : BRAM_SINGLE_MACRO
      generic map (
        BRAM_SIZE   => "36Kb", -- Target BRAM, "18Kb" or "36Kb"
        DEVICE      => "7SERIES", -- Target Device: "VIRTEX5", "7SERIES", "VIRTEX6, "SPARTAN6"
        WRITE_WIDTH => 2,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb"
        READ_WIDTH  => 2    -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb"
      )
      port map ( DI    => DI(1 downto 0),
                 DO    => DO(1 downto 0),
                 RST   => '0',
                 REGCE => '0',
                 ADDR  => ADDR,
                 CLK   => CLK,
                 EN    => '1',
                 WE    => WE
               );

RAM1 : BRAM_SINGLE_MACRO
      generic map (
        BRAM_SIZE   => "36Kb", -- Target BRAM, "18Kb" or "36Kb"
        DEVICE      => "7SERIES", -- Target Device: "VIRTEX5", "7SERIES", "VIRTEX6, "SPARTAN6"
        WRITE_WIDTH => 2,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb"
        READ_WIDTH  => 2    -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb"
      )
      port map ( DI    => DI(3 downto 2),
                 DO    => DO(3 downto 2),
                 RST   => '0',
                 REGCE => '0',
                 ADDR  => ADDR,
                 CLK   => CLK,
                 EN    => '1',
                 WE    => WE
               );

RAM2 : BRAM_SINGLE_MACRO
      generic map (
        BRAM_SIZE   => "36Kb", -- Target BRAM, "18Kb" or "36Kb"
        DEVICE      => "7SERIES", -- Target Device: "VIRTEX5", "7SERIES", "VIRTEX6, "SPARTAN6"
        WRITE_WIDTH => 2,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb"
        READ_WIDTH  => 2    -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb"
      )
      port map ( DI    => DI(5 downto 4),
                 DO    => DO(5 downto 4),
                 RST   => '0',
                 REGCE => '0',
                 ADDR  => ADDR,
                 CLK   => CLK,
                 EN    => '1',
                 WE    => WE
               );

RAM3 : BRAM_SINGLE_MACRO
      generic map (
        BRAM_SIZE   => "36Kb", -- Target BRAM, "18Kb" or "36Kb"
        DEVICE      => "7SERIES", -- Target Device: "VIRTEX5", "7SERIES", "VIRTEX6, "SPARTAN6"
        WRITE_WIDTH => 2,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb"
        READ_WIDTH  => 2    -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb"
      )
      port map ( DI    => DI(7 downto 6),
                 DO    => DO(7 downto 6),
                 RST   => '0',
                 REGCE => '0',
                 ADDR  => ADDR,
                 CLK   => CLK,
                 EN    => '1',
                 WE    => WE
               );

end RTL;
