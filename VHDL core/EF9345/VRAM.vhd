-----------------------------------------------------------------------------------
-- Author: D.LAURENS                                                             -- 
--                                                                               --
-- Create Date:    14:49:30 05/19/2015                                           --
-- Design Name:                                                                  --
-- Module Name:    RAMVIDEO - Behavioral                                         --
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
--                                                                               --
-- Purpose : Implements the dual-port video memory subsystem used by the         --
--           EF9345 display engine.                                              --
--                                                                               --
-- Memory Organization                                                           --
--                                                                               --
-- The video memory is implemented using two True Dual-Port (TDP) RAM blocks,    --
-- each organized as 32-bit x 1K words, together with three 64-bit distributed   --
-- RAM blocks.                                                                   --
--                                                                               --
-- This organization provides storage for 26 display lines of 40 characters      --
-- per VRAM bank.                                                                --
--                                                                               --
-- Special Line Selection                                                        --
--                                                                               --
-- The EnableLine signal selects the 26th display line whenever register R4      --
-- or R6 contains an odd value less than 8.                                      --
--                                                                               --
-- Port Organization                                                             --
--                                                                               --
-- Port A : Host CPU interface.                                                  --
--          Supports both read and write accesses initiated by the host CPU.     --
--                                                                               --
-- Port B : Video pipeline interface.                                            --
--          Continuously supplies display data to the video pipeline for display --
--          generation.                                                          --
--                                                                               --
-----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

Library UNIMACRO;
use UNIMACRO.vcomponents.all;

entity VRAM is
    Port ( Clk          : in  STD_LOGIC;
           EnableLine   : in  STD_LOGIC; -- Validation of line 1 of the even RAM blocks
           WE           : in  STD_LOGIC_VECTOR(7 downto 0);  
           VRAM_Ad_MCU  : in  STD_LOGIC_VECTOR(9 downto 0);  -- VRAM MCU address
           VRAM_Ad_DISP : in  STD_LOGIC_VECTOR(9 downto 0);  -- Display VRAM address
           QinMCUVRAM   : in  STD_LOGIC_VECTOR(63 downto 0); -- MCU input data 
           QOutMCUVRAM  : out STD_LOGIC_VECTOR(63 downto 0); -- MCU output data              
           QOutDisplay  : out STD_LOGIC_VECTOR(63 downto 0)  -- Video display data     
          );
end VRAM;

architecture Behavioral of VRAM is
-- Signal declaration
signal WE_A            : std_logic_vector(2 downto 0);
signal WE_B            : std_logic_vector(2 downto 0);
signal WE_VRAM0        : std_logic_vector(3 downto 0);
signal QOutMCUVRAM_B   : std_logic_vector(23 downto 0);
signal QOutMCUVRAM_A   : std_logic_vector(31 downto 0);

-- Alias
alias WE_VRAM1         : std_logic_vector(3 downto 0) is WE(7 downto 4); 

begin

   ---------------------------------------------------------------------
   --  READ_WIDTH | BRAM_SIZE | READ Depth  | ADDR Width |            --
   -- WRITE_WIDTH |           | WRITE Depth |            |  WE Width  --
   -- ============|===========|=============|============|============--
   --    37-72    |  "36Kb"   |      512    |    9-bit   |    8-bit   --
   --    19-36    |  "36Kb"   |     1024    |   10-bit   |    4-bit   --
   --    19-36    |  "18Kb"   |      512    |    9-bit   |    4-bit   --
   --    10-18    |  "36Kb"   |     2048    |   11-bit   |    2-bit   --
   --    10-18    |  "18Kb"   |     1024    |   10-bit   |    2-bit   --
   --     5-9     |  "36Kb"   |     4096    |   12-bit   |    1-bit   --
   --     5-9     |  "18Kb"   |     2048    |   11-bit   |    1-bit   --
   --     3-4     |  "36Kb"   |     8192    |   13-bit   |    1-bit   --
   --     3-4     |  "18Kb"   |     4096    |   12-bit   |    1-bit   --
   --       2     |  "36Kb"   |    16384    |   14-bit   |    1-bit   --
   --       2     |  "18Kb"   |     8192    |   13-bit   |    1-bit   --
   --       1     |  "36Kb"   |    32768    |   15-bit   |    1-bit   --
   --       1     |  "18Kb"   |    16384    |   14-bit   |    1-bit   --
   ---------------------------------------------------------------------

   -- The eight 1 KB video VRAM banks are implemented using two 32-bit x 1024
   -- True Dual-Port (TDP) RAM blocks.                                            
   --                                                                             
   -- Each RAM block provides independent write-enable control for each byte,     
   -- allowing four independent 8-bit x 1 KB VRAM banks to be stored and
   -- accessed simultaneously.                                                   
   --                                                                             
   -- The RAM macro configuration derived from the table above is as follows:     
   ---------------------------------------------------------------------------
   --        19-36    |  "36Kb"   |     1024    |   10-bit   |    4-bit     --
   ---------------------------------------------------------------------------
  -- MACRO 32bits x 1024
  VIDEORAM0 : BRAM_TDP_MACRO
   generic map (
      BRAM_SIZE => "36Kb", -- Target BRAM, "18Kb" or "36Kb" 
      DEVICE => "7SERIES", -- Target Device: "VIRTEX5", "VIRTEX6", "7SERIES", "SPARTAN6" 
      READ_WIDTH_A => 32,   -- Valid values are 1-36 (19-36 only valid when BRAM_SIZE="36Kb")
      READ_WIDTH_B => 32,   -- Valid values are 1-36 (19-36 only valid when BRAM_SIZE="36Kb")
      WRITE_MODE_A => "WRITE_FIRST", -- "WRITE_FIRST", "READ_FIRST" or "NO_CHANGE" 
      WRITE_MODE_B => "WRITE_FIRST", -- "WRITE_FIRST", "READ_FIRST" or "NO_CHANGE" 
      WRITE_WIDTH_A => 32, -- Valid values are 1-36 (19-36 only valid when BRAM_SIZE="36Kb")
      WRITE_WIDTH_B => 32 -- Valid values are 1-36 (19-36 only valid when BRAM_SIZE="36Kb")
          )
   port map (                                                       
      DOA    => QOutMCUVRAM_A(31 downto 0),   
      DOB    => QOutDisplay(31 downto 0),     
      ADDRA  => VRAM_Ad_MCU(9 DOWNTO 0),   
      ADDRB  => VRAM_Ad_DISP(9 DOWNTO 0),  
      CLKA   => Clk,    
      CLKB   => Clk,    
      DIA    => QinMCUVRAM(31 downto 0),       
      DIB    => x"00000000",                   
      ENA    => '1',                           
      ENB    => '1',                           
      REGCEA => '0',
      REGCEB => '0', 
      RSTA   => '0',     
      RSTB   => '0',     
      WEA    => WE_VRAM0,
      WEB    => x"0"        
   );

  -- MACRO 32bits x 1024
  VIDEORAM1 : BRAM_TDP_MACRO
   generic map (
      BRAM_SIZE => "36Kb", -- Target BRAM, "18Kb" or "36Kb" 
      DEVICE => "7SERIES", -- Target Device: "VIRTEX5", "VIRTEX6", "7SERIES", "SPARTAN6" 
      READ_WIDTH_A => 32,   -- Valid values are 1-36 (19-36 only valid when BRAM_SIZE="36Kb")
      READ_WIDTH_B => 32,   -- Valid values are 1-36 (19-36 only valid when BRAM_SIZE="36Kb")
      WRITE_MODE_A => "WRITE_FIRST", -- "WRITE_FIRST", "READ_FIRST" or "NO_CHANGE" 
      WRITE_MODE_B => "WRITE_FIRST", -- "WRITE_FIRST", "READ_FIRST" or "NO_CHANGE" 
      WRITE_WIDTH_A => 32, -- Valid values are 1-36 (19-36 only valid when BRAM_SIZE="36Kb")
      WRITE_WIDTH_B => 32 -- Valid values are 1-36 (19-36 only valid when BRAM_SIZE="36Kb")
          )
   port map (
      DOA    => QOutMCUVRAM(63 downto 32),  
      DOB    => QOutDisplay(63 downto 32), 
      ADDRA  => VRAM_Ad_MCU(9 DOWNTO 0),  
      ADDRB  => VRAM_Ad_DISP(9 DOWNTO 0), 
      CLKA   => Clk,   
      CLKB   => Clk,   
      DIA    => QinMCUVRAM(63 downto 32),   
      DIB    => x"00000000",       
      ENA    => '1',       
      ENB    => '1',       
      REGCEA => '0',
      REGCEB => '0', 
      RSTA   => '0',     
      RSTB   => '0',     
      WEA    => WE_VRAM1,
      WEB    => x"0"        
   );

----------------------------------------
--                                    --
--          VRAM LINE BANK0           --
--                                    --
----------------------------------------
RAMLINE0 : entity work.RAM64X8 
   port map( clk     => Clk,
             we      => WE_B(0),
             Address => VRAM_Ad_MCU(5 downto 0),
             Q_in    => QinMCUVRAM(7 downto 0),
             Q_Out   => QOutMCUVRAM_B(7 downto 0)
           ); 
    
----------------------------------------
--                                    --
--          VRAM LINE BANK1           --
--                                    --
----------------------------------------
RAMLINE1 : entity work.RAM64X8 
   port map( clk     => Clk,
             we      => WE_B(1),
             Address => VRAM_Ad_MCU(5 downto 0),
             Q_in    => QinMCUVRAM(15 downto 8),
             Q_Out   => QOutMCUVRAM_B(15 downto 8)
           ); 
    
----------------------------------------
--                                    --
--          VRAM LINE BANK2           --
--                                    --
----------------------------------------
RAMLINE2 : entity work.RAM64X8 
   port map( clk     => Clk,
             we      => WE_B(2),
             Address => VRAM_Ad_MCU(5 downto 0),
             Q_in    => QinMCUVRAM(23 downto 16),
             Q_Out   => QOutMCUVRAM_B(23 downto 16)
           ); 
    
-- VRAM0 WE
WE_VRAM0 <= WE(3)&WE_A;

-- Dual-port VRAM write signal MUX
process(WE, EnableLine)
begin    
  WE_A <= (others=>'0');
  WE_B <= (others=>'0'); 
  
  if(EnableLine='0') then
    WE_A <= WE(2 downto 0);
  -- Line VRAM write signal MUX
  else
    WE_B <= WE(2 downto 0);  
  end if; 
end process;
        
-- Delay process
process(clk) 
begin
  if rising_edge(clk) then
    -- VRAM0 data
    QOutMCUVRAM(31 downto 24) <= QOutMCUVRAM_A(31 downto 24);
  
    -- Output data MUX for the dual-port VRAM and the line VRAM
    if(EnableLine='0') then
      QOutMCUVRAM(23 downto 0) <= QOutMCUVRAM_A(23 downto 0);
    --
    else
      QOutMCUVRAM(23 downto 0) <= QOutMCUVRAM_B;
    end if;
  end if;
end process;
                                                                 
end Behavioral;

