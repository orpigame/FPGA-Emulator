----------------------------------------------------------------------------------
-- Author:       D.LAURENS
-- 
-- Create Date: 30.01.2026 18:57:22
-- Design Name: 
-- Module Name: ClockGen - Behavioral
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
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

library UNISIM;
use UNISIM.VCOMPONENTS.ALL;

entity ClockGen is
    Port ( ClkIn     : in  STD_LOGIC;
           Reset     : in  STD_LOGIC;
           Clk130Mhz : out STD_LOGIC;
           Clk32Mhz  : out STD_LOGIC;
           LOCKED    : out STD_LOGIC
         );
end ClockGen;

architecture Behavioral of ClockGen is

signal clko_ibufg : std_logic;
signal CLKFBIN    : std_logic;
signal CLKOUT0    : std_logic;
signal CLKOUT1    : std_logic;
signal CLKFBOUT   : std_logic;

begin

-- Input frequency = 12Mhz
-- Output frequency 1 = 130Mhz --> (FreqIn*CLKFBOUT_MULT_F)/CLKOUT0_DIVIDE_F
-- Output frequency 2 = 32Mhz  --> (FreqIn*CLKFBOUT_MULT_F)/CLKOUT1_DIVIDE_F
mmcm_base_inst: unisim.vcomponents.MMCME2_base
   generic map (
      BANDWIDTH       => "OPTIMIZED",  -- Jitter programming (OPTIMIZED, HIGH, LOW)
      DIVCLK_DIVIDE   => 5,            -- Master division value (1-106)
      CLKFBOUT_MULT_F => 50.375,    -- Multiply value for all CLKOUT (2.000-64.000).
      CLKFBOUT_PHASE  => 0.0,          -- Phase offset in degrees of CLKFB (-360.000-360.000).
      CLKIN1_PERIOD   => 10.000000,    -- Input clock period in ns to ps resolution (i.e. 33.333 is 30 MHz).
         -- CLKOUT0_DIVIDE - CLKOUT6_DIVIDE: Divide amount for each CLKOUT (1-128)
      CLKOUT0_DIVIDE_F => 7.750,    -- Divide amount for CLKOUT0 (1.000-128.000).
      CLKOUT1_DIVIDE   => 31,
      CLKOUT2_DIVIDE   => 1,
      CLKOUT3_DIVIDE   => 1,
      CLKOUT4_DIVIDE   => 1,
      CLKOUT5_DIVIDE   => 1,
      CLKOUT6_DIVIDE   => 1,
      -- CLKOUT0_DUTY_CYCLE - CLKOUT6_DUTY_CYCLE: Duty cycle for each CLKOUT (0.01-0.99).
      CLKOUT0_DUTY_CYCLE => 0.5,
      CLKOUT1_DUTY_CYCLE => 0.5,
      CLKOUT2_DUTY_CYCLE => 0.5,
      CLKOUT3_DUTY_CYCLE => 0.5,
      CLKOUT4_DUTY_CYCLE => 0.5,
      CLKOUT5_DUTY_CYCLE => 0.5,
      CLKOUT6_DUTY_CYCLE => 0.5,
      -- CLKOUT0_PHASE - CLKOUT6_PHASE: Phase offset for each CLKOUT (-360.000-360.000).
      CLKOUT0_PHASE   => 0.0,
      CLKOUT1_PHASE   => 0.0,
      CLKOUT2_PHASE   => 0.0,
      CLKOUT3_PHASE   => 0.0,
      CLKOUT4_PHASE   => 0.0,
      CLKOUT5_PHASE   => 0.0,
      CLKOUT6_PHASE   => 0.0,
      CLKOUT4_CASCADE => FALSE,      -- Cascade CLKOUT4 counter with CLKOUT6 (FALSE, TRUE)
      REF_JITTER1     => 0.010000,   -- Reference input jitter in UI (0.000-0.999).
      STARTUP_WAIT    => FALSE       -- Delays DONE until MMCM is locked (FALSE, TRUE)
   )
   port map (
      -- Clock Outputs: 1-bit (each) output: User configurable clock outputs
      CLKOUT0   => CLKOUT0,      -- 1-bit output: CLKOUT0
      CLKOUT0B  => open,         -- 1-bit output: Inverted CLKOUT0
      CLKOUT1   => CLKOUT1,      -- 1-bit output: CLKOUT1
      CLKOUT1B  => open,         -- 1-bit output: Inverted CLKOUT1
      CLKOUT2   => open,         -- 1-bit output: CLKOUT2
      CLKOUT2B  => open,         -- 1-bit output: Inverted CLKOUT2
      CLKOUT3   => open,         -- 1-bit output: CLKOUT3
      CLKOUT3B  => open,         -- 1-bit output: Inverted CLKOUT3
      CLKOUT4   => open,         -- 1-bit output: CLKOUT4
      CLKOUT5   => open,         -- 1-bit output: CLKOUT5
      CLKOUT6   => open,         -- 1-bit output: CLKOUT6
      -- Feedback Clocks: 1-bit (each) output: Clock feedback ports
      CLKFBOUT  => CLKFBOUT,     -- 1-bit output: Feedback clock
      CLKFBOUTB => open,         -- 1-bit output: Inverted CLKFBOUT
      -- Status Ports: 1-bit (each) output: MMCM status ports
      LOCKED    => LOCKED,       -- 1-bit output: LOCK
      -- Clock Inputs: 1-bit (each) input: Clock input
      CLKIN1    => clko_ibufg,   -- 1-bit input: Clock
      -- Control Ports: 1-bit (each) input: MMCM control ports
      PWRDWN    => '0',          -- 1-bit input: Power-down
      RST       => Reset,        -- 1-bit input: Reset
      -- Feedback Clocks: 1-bit (each) input: Clock feedback ports
      CLKFBIN   => CLKFBIN       -- 1-bit input: Feedback clock
   );

ClkIn_ibufg: IBUFG
  generic map(IOSTANDARD => "DEFAULT"
             )
    port map ( I => ClkIn,
               O => clko_ibufg -- Clock buffer output
             );

clkf_buf: BUFG
    port map (I => CLKFBOUT,  -- 1-bit input: Clock input
              O => CLKFBIN    -- 1-bit output: Clock output
             );
             
clkout1_buf: BUFG
    port map ( O => Clk130Mhz,   -- 1-bit output: Clock output
               I => CLKOUT0      -- 1-bit input: Clock input
             );
             
clkout2_buf: BUFG
    port map ( O => Clk32Mhz,   -- 1-bit output: Clock output
               I => CLKOUT1     -- 1-bit input: Clock input
             );

end Behavioral;
