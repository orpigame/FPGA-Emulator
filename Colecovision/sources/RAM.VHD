-- BRAMGenerator 1.3 (Denis Laurens (c)2025) 
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use ieee.numeric_std.all;

Library UNIMACRO;
use UNIMACRO.vcomponents.all;

entity RAM is
  port (
         CLK  : in  std_logic;
         WE   : in  std_logic_vector(1 downto 0);
         DI   : in  std_logic_vector(7 downto 0);
         ADDR : in  std_logic_vector(9 downto 0);
         DO   : out std_logic_vector(7 downto 0)
       );
end;

architecture RTL of RAM is

signal DOUT0 : std_logic_vector(15 downto 0);
signal DIN0  : std_logic_vector(15 downto 0);

begin  

DO    <= DOUT0(7 downto 0);
DIN0  <= "00000000"&DI;

RAM0 : BRAM_SINGLE_MACRO
      generic map (
        BRAM_SIZE   => "18Kb", -- Target BRAM, "18Kb" or "36Kb"
        DEVICE      => "7SERIES", -- Target Device: "VIRTEX5", "7SERIES", "VIRTEX6, "SPARTAN6"
        WRITE_WIDTH => 16,   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
        READ_WIDTH  => 16   -- Valid values are 1-72 (37-72 only valid when BRAM_SIZE="36Kb")
      )
      port map ( DI    => DIN0(15 downto 0),
                 DO    => DOUT0(15 downto 0),
                 RST   => '0',
                 REGCE => '0',
                 ADDR  => ADDR,
                 CLK   => CLK,
                 EN    => '1',
                 WE    => WE
               );

end RTL;
