-- Vhdl test bench created from schematic C:\Alice32K\Top_Level.sch - Sun Aug 09 16:41:26 2015
--
-- Notes: 
-- 1) This testbench template has been automatically generated using types
-- std_logic and std_logic_vector for the ports of the unit under test.
-- Xilinx recommends that these types always be used for the top-level
-- I/O of a design in order to guarantee that the testbench will bind
-- correctly to the timing (post-route) simulation model.
-- 2) To use this template as your testbench, change the filename to any
-- name of your choice with the extension .vhd, and use the "Source->Add"
-- menu in Project Navigator to import the testbench. Then
-- edit the user defined section below, adding code to generate the 
-- stimulus for your design.
--
LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
USE ieee.numeric_std.ALL;
LIBRARY UNISIM;
USE UNISIM.Vcomponents.ALL;

ENTITY Top_Level_tb IS
END Top_Level_tb;
ARCHITECTURE behavioral OF Top_Level_tb IS 

   COMPONENT Top_Level is
   PORT(  Clk	      : IN  STD_LOGIC;
          Reset   	  : IN  STD_LOGIC; 
          Ps2_Clk	  : IN  STD_LOGIC; 
          Ps2_Data	  : IN  STD_LOGIC; 
          TONE        : OUT STD_LOGIC; 
          VGA_HSYNC_n : OUT STD_LOGIC; 
          VGA_VSYNC_n : OUT STD_LOGIC; 
          rgb         : OUT std_logic_vector(11 downto 0);
          PORTB       : inout std_logic_vector(4 downto 0)
          ); 
   END COMPONENT;

   SIGNAL Reset    	  : STD_LOGIC;
   SIGNAL Ps2_Clk 	  : STD_LOGIC;
   SIGNAL Ps2_Data    : STD_LOGIC;
   SIGNAL TONE   	  : STD_LOGIC;
   SIGNAL VGA_HSYNC_n : STD_LOGIC;
   SIGNAL VGA_VSYNC_n : STD_LOGIC;
   SIGNAL Clk         : STD_LOGIC;
   SIGNAL rgb         : std_logic_vector(11 downto 0);
   SIGNAL PORTB       : std_logic_vector(4 downto 0);
   
   constant Clock_period : time := 10ns;

BEGIN

   UUT: Top_Level 
     PORT MAP(
		Reset       => Reset, 
		Ps2_Clk     => Ps2_Clk, 
		Ps2_Data    => Ps2_Data, 
		PORTB       => PORTB, 
		TONE        => TONE, 
		VGA_HSYNC_n => VGA_HSYNC_n, 
		VGA_VSYNC_n => VGA_VSYNC_n, 
		rgb         => rgb,
		Clk         => Clk 
   );

   
   	Clock_process :process
	begin
	  Clk <= '0';
	  wait for Clock_period/2;
	  Clk <= '1';
	  wait for Clock_period/2;
	end process;

-- *** Test Bench - User Defined Section ***
   tb : PROCESS
   BEGIN
	   Reset<= '1';
      
	   wait for 40 ns;
	   Reset <= '0';

      WAIT; -- will wait forever
   END PROCESS;
-- *** End Test Bench - User Defined Section ***

END;
