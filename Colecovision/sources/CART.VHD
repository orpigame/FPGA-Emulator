-- BRAMGenerator 1.3 (Denis Laurens (c)2025) 
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use ieee.numeric_std.all;

Library UNIMACRO;
use UNIMACRO.vcomponents.all;

entity CART is
  port (
         RDCLK  : in  std_logic;
         WE     : in  std_logic_vector(0 downto 0);
         DO     : out std_logic_vector(7 downto 0);
         RDADDR : in  std_logic_vector(14 downto 0);
         WRCLK  : in  std_logic;
         DI     : in  std_logic_vector(7 downto 0);
         WRADDR : in  std_logic_vector(14 downto 0)
       );
end;

architecture RTL of CART is


begin  


CART0 : BRAM_SDP_MACRO
      generic map (
        BRAM_SIZE   => "36Kb", -- Target BRAM, "18Kb" or "36Kb"
        DEVICE      => "7SERIES", -- Target Device: "VIRTEX5", "7SERIES", "VIRTEX6, "SPARTAN6"
        WRITE_WIDTH => 1,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        READ_WIDTH  => 1,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        WRITE_MODE  => "WRITE_FIRST" -- "WRITE_FIRST", "READ_FIRST" or "NO_CHANGE"
      )
      port map ( DI     => DI(0 downto 0),
                 DO     => DO(0 downto 0),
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

CART1 : BRAM_SDP_MACRO
      generic map (
        BRAM_SIZE   => "36Kb", -- Target BRAM, "18Kb" or "36Kb"
        DEVICE      => "7SERIES", -- Target Device: "VIRTEX5", "7SERIES", "VIRTEX6, "SPARTAN6"
        WRITE_WIDTH => 1,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        READ_WIDTH  => 1,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        WRITE_MODE  => "WRITE_FIRST" -- "WRITE_FIRST", "READ_FIRST" or "NO_CHANGE"
      )
      port map ( DI     => DI(1 downto 1),
                 DO     => DO(1 downto 1),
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

CART2 : BRAM_SDP_MACRO
      generic map (
        BRAM_SIZE   => "36Kb", -- Target BRAM, "18Kb" or "36Kb"
        DEVICE      => "7SERIES", -- Target Device: "VIRTEX5", "7SERIES", "VIRTEX6, "SPARTAN6"
        WRITE_WIDTH => 1,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        READ_WIDTH  => 1,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        WRITE_MODE  => "WRITE_FIRST" -- "WRITE_FIRST", "READ_FIRST" or "NO_CHANGE"
      )
      port map ( DI     => DI(2 downto 2),
                 DO     => DO(2 downto 2),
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

CART3 : BRAM_SDP_MACRO
      generic map (
        BRAM_SIZE   => "36Kb", -- Target BRAM, "18Kb" or "36Kb"
        DEVICE      => "7SERIES", -- Target Device: "VIRTEX5", "7SERIES", "VIRTEX6, "SPARTAN6"
        WRITE_WIDTH => 1,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        READ_WIDTH  => 1,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        WRITE_MODE  => "WRITE_FIRST" -- "WRITE_FIRST", "READ_FIRST" or "NO_CHANGE"
      )
      port map ( DI     => DI(3 downto 3),
                 DO     => DO(3 downto 3),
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

CART4 : BRAM_SDP_MACRO
      generic map (
        BRAM_SIZE   => "36Kb", -- Target BRAM, "18Kb" or "36Kb"
        DEVICE      => "7SERIES", -- Target Device: "VIRTEX5", "7SERIES", "VIRTEX6, "SPARTAN6"
        WRITE_WIDTH => 1,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        READ_WIDTH  => 1,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        WRITE_MODE  => "WRITE_FIRST" -- "WRITE_FIRST", "READ_FIRST" or "NO_CHANGE"
      )
      port map ( DI     => DI(4 downto 4),
                 DO     => DO(4 downto 4),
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

CART5 : BRAM_SDP_MACRO
      generic map (
        BRAM_SIZE   => "36Kb", -- Target BRAM, "18Kb" or "36Kb"
        DEVICE      => "7SERIES", -- Target Device: "VIRTEX5", "7SERIES", "VIRTEX6, "SPARTAN6"
        WRITE_WIDTH => 1,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        READ_WIDTH  => 1,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        WRITE_MODE  => "WRITE_FIRST" -- "WRITE_FIRST", "READ_FIRST" or "NO_CHANGE"
      )
      port map ( DI     => DI(5 downto 5),
                 DO     => DO(5 downto 5),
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

CART6 : BRAM_SDP_MACRO
      generic map (
        BRAM_SIZE   => "36Kb", -- Target BRAM, "18Kb" or "36Kb"
        DEVICE      => "7SERIES", -- Target Device: "VIRTEX5", "7SERIES", "VIRTEX6, "SPARTAN6"
        WRITE_WIDTH => 1,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        READ_WIDTH  => 1,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        WRITE_MODE  => "WRITE_FIRST" -- "WRITE_FIRST", "READ_FIRST" or "NO_CHANGE"
      )
      port map ( DI     => DI(6 downto 6),
                 DO     => DO(6 downto 6),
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

CART7 : BRAM_SDP_MACRO
      generic map (
        BRAM_SIZE   => "36Kb", -- Target BRAM, "18Kb" or "36Kb"
        DEVICE      => "7SERIES", -- Target Device: "VIRTEX5", "7SERIES", "VIRTEX6, "SPARTAN6"
        WRITE_WIDTH => 1,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        READ_WIDTH  => 1,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        WRITE_MODE  => "WRITE_FIRST" -- "WRITE_FIRST", "READ_FIRST" or "NO_CHANGE"
      )
      port map ( DI     => DI(7 downto 7),
                 DO     => DO(7 downto 7),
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
