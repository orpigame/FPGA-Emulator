----------------------------------------------------------------------------------
-- Author: D.LAURENS  
-- 
-- Create Date:    17:23:50 03/23/2015 
-- Design Name: 
-- Module Name:    Timer - Behavioral 
-- Project Name: 
-- Target Devices: XC7A35T 
-- Tool versions: 
-- Description: 
--
-- Dependencies: DEFINE.VHD  
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments: 
--
-- Timer implementation:
-- 1) 16-bit free-running timer clocked by Clk (E)
-- 2) 16-bit output register used to generate programmable signals
--    based on the free-running timer,
-- 3) 16-bit input register used to measure signals based on the
--    free-running timer.
--
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use work.define.all;

entity timer is
	port ( clk     : in  std_logic;
          rst      : in  std_logic;
          cs       : in  std_logic;
          rw       : in  std_logic;
          ICR_In   : in  std_logic;
          Addr     : in  std_logic_vector(2 downto 0);
          data_in  : in  std_logic_vector(7 downto 0);
          irq_icf  : out std_logic;
          irq_ocf  : out std_logic;
          irq_tof  : out std_logic;
          OCF_Out  : out std_logic;
          data_out : out std_logic_vector(7 downto 0)
        );
end;

architecture timer_arch of timer is
signal ICR               : std_logic_vector(1 downto 0);
signal timer_control     : std_logic_vector(4 downto 0);
signal timer_status      : std_logic_vector(7 downto 0);
signal timer_compare     : std_logic_vector(15 downto 0);
signal timer_capture     : std_logic_vector(15 downto 0);
signal Real_Timer        : std_logic_vector(15 downto 0);
signal Edge_ICR_In       : std_logic; -- Timer Input Capture
signal icf_reset         : std_logic; -- reset input capture flag
signal ocf_reset         : std_logic; -- reset input capture flag
signal tof_reset         : std_logic; -- reset timer overflow flag
--
-- Timer control/status register bits
--
constant TSCR_ICF  : integer := 7; -- Input Capture
constant TSCR_OCF  : integer := 6; -- Output Compare Flag
constant TSCR_TOF  : integer := 5; -- Timer Over Flow
constant TSCR_EICI : integer := 4; -- Enable Input Capture Interrupt
constant TSCR_EOCI : integer := 3; -- Enable Output Compare Interrupt
constant TSCR_ETOI : integer := 2; -- Enable Timer Overflow Interrupt
constant TSCR_IEDG : integer := 1; -- Input Edge
constant TSCR_OLVL : integer := 0; -- Output Level

constant TSCR       : std_logic_vector(2 downto 0) := "000"; -- Timer control and status register
constant COUNTER_H  : std_logic_vector(2 downto 0) := "001"; -- Counter MSB
constant COUNTER_L  : std_logic_vector(2 downto 0) := "010"; -- Counter LSB
constant OUT_COMP_H : std_logic_vector(2 downto 0) := "011"; -- Output compare MSB
constant OUT_COMP_L : std_logic_vector(2 downto 0) := "100"; -- Output compare LSB
constant INP_CAP_H  : std_logic_vector(2 downto 0) := "101"; -- Input capture MSB
constant INP_CAP_L  : std_logic_vector(2 downto 0) := "110"; -- Input capture LSB

--             Timer status and control register $08
-----------+--------+--------+--------+--------+--------+--------+--------+
--   ICF   |  OCF   |   TOF  |  EICI  |  EOCI  |  ETOI  |  IEDG  |  OLVL  |
-----------+--------+--------+--------+--------+--------+--------+--------+
--
--
--                           Free-running counter 
--                 $09                                 $0A
-----------+--------+--------+--------+--------+--------+--------+--------+
--             HIGH BYTE              |           LOW BYTE                |
-----------+--------+--------+--------+--------+--------+--------+--------+
--
--
--                           Output register 
--                 $0B                                 $0C
-----------+--------+--------+--------+--------+--------+--------+--------+
--             HIGH BYTE              |           LOW BYTE                |
-----------+--------+--------+--------+--------+--------+--------+--------+
--
--
--                           Input register 
--                 $0D                                 $0E
-----------+--------+--------+--------+--------+--------+--------+--------+
--             HIGH BYTE              |           LOW BYTE                |
-----------+--------+--------+--------+--------+--------+--------+--------+

begin

------------------------------------
-- Free-running counter management
------------------------------------
process(Rst, Clk, Cs, Rw, Addr)
-- System counter
variable Real_Cnt : std_logic_vector(15 downto 0);
begin
  if (Rst=ACTIF) then
    Real_Cnt := (others=>'0');
  elsif Rising_Edge(Clk) then
    Real_Cnt := Real_Cnt + 1;
    -- Free-running counter write management
    if (CS=ACTIF) and (Rw=INACTIF)then
      -- $0009 Counter high byte
      if (Addr="001") then
        Real_Cnt := x"FFF8";
      end if;
    end if;
    -- Free-running timer update
    Real_Timer <= Real_Cnt; 
  end if;
end process;

---------------------------------------------------------------------
--                                                                 --
--                     Register write                              --
--                                                                 --
---------------------------------------------------------------------
process(Clk, Rst, Cs, Rw, Addr, data_in, timer_control, timer_compare)
begin
  if (Rst=ACTIF) then
    timer_control <= (others=>'0');
    timer_compare <= (others=>'1');
    ocf_reset     <= INACTIF;
    
  elsif Rising_Edge(Clk) then
    if (cs=ACTIF and rw=INACTIF) then
      -- Write to the status register $08
      if (Addr=TSCR) then
        timer_control <= data_in(4 downto 0);
        
      -- Write to the output compare register (high byte) $0B
      elsif (Addr=OUT_COMP_H) then
        -- If the flag is set, it is reset
        if (timer_status(TSCR_OCF)=ACTIF) then
		  ocf_reset <= ACTIF;
		end if;
        timer_compare(15 downto 8) <= data_in;
        
      -- Write to the output compare register (low byte) $0C
      elsif (Addr=OUT_COMP_L) then
        -- If the flag is set, it is reset
        if (timer_status(TSCR_OCF)=ACTIF) then
		  ocf_reset <= ACTIF;
		end if;
        timer_compare(7 downto 0) <= data_in;
      end if;
    else
      ocf_reset <= INACTIF;
    end if;
  end if;
end process;

-----------------------------------------------------------------------------
--                                                                         --
--                     Register read                                       --
--                                                                         --
-----------------------------------------------------------------------------
process(Cs, Rw, addr, Real_Timer, timer_status, timer_compare, timer_capture)
begin
  -- Read request
  if (Cs=ACTIF) and (Rw=ACTIF) then
    case Addr is
      -- Read register $08
      when TSCR =>
        data_out <= timer_status;
      -- Read register $09, free-running timer MSB
      when COUNTER_H =>
        if (timer_status(TSCR_TOF)=ACTIF) then
          tof_reset <= ACTIF;
        end if;
        data_out <= Real_Timer(15 downto 8);
      -- Read register $0A, free-running timer LSB
      when COUNTER_L =>
        data_out <= Real_Timer(7 downto 0);
      -- Read compare register $0B MSB
      when OUT_COMP_H => 
        data_out <= timer_compare(15 downto 8);
      -- Read compare register $0C LSB
      when OUT_COMP_L =>
        data_out <= timer_compare(7 downto 0);
      -- Read capture register $0D MSB
      when INP_CAP_H =>
        if (timer_status(TSCR_ICF)=ACTIF) then
          icf_reset <= ACTIF;
        end if;
        data_out <= timer_capture(15 downto 8);
      -- Read capture register $0E LSB
      when INP_CAP_L =>
        data_out <= timer_capture(7 downto 0);
      -- Out of range
      when others =>
        tof_reset <= INACTIF;
        icf_reset <= INACTIF;
        data_out  <= (others=>'0');
    end case;
  -- Out of range
  else
    tof_reset <= INACTIF;
    icf_reset <= INACTIF;
    data_out  <= (others=>'0');
  end if;
end process;


-- ICR_In capture and synchronization
process(Clk, ICR_In) 
begin
  if Rising_Edge(Clk) then
    ICR <= ICR(0)&ICR_In;
  end if;
end process;

-- Edge detection according to IEDG
Edge_ICR_In <= ACTIF when (ICR="01" and timer_control(TSCR_IEDG)=ACTIF)  else  -- Rising edge
               ACTIF when (ICR="10" and timer_control(TSCR_IEDG)=INACTIF) else -- Falling edge
               INACTIF;
 
---------------------------------------------------------------------
--                                                                 --
--                     Input capture management                    --
--                                                                 --
---------------------------------------------------------------------
process(Rst, Clk, Addr, Real_Timer, Edge_ICR_In)
begin
  if (rst=ACTIF) then
    timer_status(TSCR_ICF) <= INACTIF;      
	timer_capture          <= (others=>'0');
  --
  elsif Rising_Edge(Clk) then
    -- An edge has been detected
    if (Edge_ICR_In=ACTIF) then
	  timer_capture          <= Real_Timer;
	  timer_status(TSCR_ICF) <= ACTIF;
    -- Flag reset according to icf_reset
 	elsif (icf_reset=ACTIF) then
	  timer_status(TSCR_ICF) <= INACTIF;
	end if;
  end if;
end process;

----------------------------------------------------------
--                                                      --
--             Output compare timer management          --
--                                                      --
----------------------------------------------------------
process(Rst, Clk, timer_status, Real_Timer, timer_compare, ocf_reset)
begin
  if (rst=ACTIF) then
    timer_status(TSCR_OCF) <= INACTIF;
    OCF_Out                <= INACTIF; 
  --
  elsif Rising_Edge(Clk) then
    -- Equality test between the free-running counter and the compare register
    if (Real_Timer=timer_compare) then
	   timer_status(TSCR_OCF) <= ACTIF;
      -- The OLVL bit level is driven on the output
      OCF_Out <= timer_control(TSCR_OLVL); 
    -- Flag reset according to ocf_reset
	elsif (ocf_reset=ACTIF) then
      timer_status(TSCR_OCF) <= INACTIF;
	end if;
  end if;
end process;

------------------------------------------
--                                      --
-- Free-running timer overflow          --
--                                      --
------------------------------------------
process(Clk, Rst, Real_Timer, timer_status, 
        tof_reset)
begin
  if (rst=ACTIF) then
    timer_status(TSCR_TOF) <= INACTIF;
  elsif Rising_Edge(Clk) then
    if (Real_Timer=x"FFFF") then
	  timer_status(TSCR_TOF) <= ACTIF;
      -- Clear the overflow flag if it is set
	elsif (tof_reset=ACTIF) then
	  timer_status(TSCR_TOF) <= INACTIF;
    end if;
  end if;
end process;

--------------------------------------------------------------------
--                                                                --
--                   Interrupt generation                         --
--                                                                --
---------------------------------------------------------------------
process(timer_status, timer_control)
begin
  irq_tof <= timer_control( TSCR_ETOI ) and timer_status( TSCR_TOF );
  irq_ocf <= timer_control( TSCR_EOCI ) and timer_status( TSCR_OCF );
  irq_icf <= timer_control( TSCR_EICI ) and timer_status( TSCR_ICF );
end process;

timer_status(4 downto 0) <= timer_control(4 downto 0);

end timer_arch;
	
