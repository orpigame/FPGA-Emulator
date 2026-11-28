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
   PORT(  Clk	    : IN  STD_LOGIC;
          Reset      	: IN  STD_LOGIC; 
          Ps2_Clk	: IN  STD_LOGIC; 
          Ps2_Data	: IN  STD_LOGIC; 
--          sw0       : IN  STD_LOGIC;
          RX        : IN  STD_LOGIC; 
--          TX        : OUT STD_LOGIC; 
          TONE      : OUT STD_LOGIC; 
          VGA_HSYNC	: OUT STD_LOGIC; 
          VGA_VSYNC	: OUT STD_LOGIC; 
--          P0        : out   std_logic;
--          P1        : out   std_logic;
--          P2        : out   std_logic;
--          P3        : out   std_logic;
--          P4        : out   std_logic;
--          P5        : out   std_logic;
--          P6        : out   std_logic;
--          P7        : out   std_logic;
          rgb       : OUT std_logic_vector(11 downto 0)
          ); 
   END COMPONENT;

   SIGNAL Rst    	:	STD_LOGIC;
   SIGNAL Ps2_Clk 	:	STD_LOGIC;
   SIGNAL Ps2_Data  :	STD_LOGIC;
--   SIGNAL sw0	    :	STD_LOGIC; 
   SIGNAL RX	    :	STD_LOGIC;
--   SIGNAL TX	    :	STD_LOGIC;
   SIGNAL TONE   	:	STD_LOGIC;
   SIGNAL VGA_HSYNC	:	STD_LOGIC;
   SIGNAL VGA_VSYNC	:	STD_LOGIC;
   SIGNAL Clk      	:	STD_LOGIC;
--   SIGNAL P0        :   std_logic;
--   SIGNAL P1        :   std_logic;
--   SIGNAL P2        :   std_logic;
--   SIGNAL P3        :   std_logic;
--   SIGNAL P4        :   std_logic;
--   SIGNAL P5        :   std_logic;
--   SIGNAL P6        :   std_logic;
--   SIGNAL P7        :   std_logic;
   SIGNAL rgb       : std_logic_vector(11 downto 0);
   
   constant Clock_period : time := 10ns;

BEGIN

   UUT: Top_Level 
     PORT MAP(
		Reset       => Rst, 
		Ps2_Clk   => Ps2_Clk, 
		Ps2_Data  => Ps2_Data, 
--        sw0       => sw0,
		RX        => RX, 
--		TX        => TX, 
		TONE      => TONE, 
		VGA_HSYNC => VGA_HSYNC, 
		VGA_VSYNC => VGA_VSYNC, 
		rgB       => rgb,
		Clk       => Clk
--		P0        => P0,
--		P1        => P1,
--		P2        => P2,
--		P3        => P3,
--		P4        => P4,
--		P5        => P5,
--		P6        => P6,	
--		P7        => P7													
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
	   Rst<= '1';
      
	   wait for 40 ns;
	   Rst <= '0';

      WAIT; -- will wait forever
   END PROCESS;
-- *** End Test Bench - User Defined Section ***

END;
