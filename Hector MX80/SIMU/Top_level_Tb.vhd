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
   PORT(  Rst      	:	IN	STD_LOGIC; 
          Ps2_Clk	  :	IN	STD_LOGIC; 
          Ps2_Data	:	IN	STD_LOGIC; 
          RX        : IN  STD_LOGIC; 
          TX        : OUT STD_LOGIC; 
          LED       : OUT STD_LOGIC; 
          TONE      : OUT STD_LOGIC; 
          VGA_HSYNC	:	OUT	STD_LOGIC; 
          VGA_VSYNC	:	OUT	STD_LOGIC; 
          VGA_RED	  :	OUT	STD_LOGIC; 
          VGA_GREEN	:	OUT	STD_LOGIC; 
          VGA_BLUE	:	OUT	STD_LOGIC; 
          Test      : out   std_logic_vector(7 downto 0);
          Clk	      :	IN	STD_LOGIC
          ); 
   END COMPONENT;

   SIGNAL Rst    	  :	STD_LOGIC;
   SIGNAL Ps2_Clk 	:	STD_LOGIC;
   SIGNAL Ps2_Data  :	STD_LOGIC;
   SIGNAL RX	      :	STD_LOGIC;
   SIGNAL TX	      :	STD_LOGIC;
   signal LED       :	STD_LOGIC;
   SIGNAL TONE   	  :	STD_LOGIC;
   SIGNAL VGA_HSYNC	:	STD_LOGIC;
   SIGNAL VGA_VSYNC	:	STD_LOGIC;
   SIGNAL VGA_RED	  :	STD_LOGIC;
   SIGNAL VGA_GREEN	:	STD_LOGIC;
   SIGNAL VGA_BLUE	:	STD_LOGIC;
   SIGNAL Clk      	:	STD_LOGIC;
   SIGNAL Test      : std_logic_vector(7 downto 0);
   
   constant Clock_period : time := 83ns;

BEGIN

   UUT: Top_Level PORT MAP(
		Rst => Rst, 
		LED=>LED,
		Test=>Test(7 downto 0),
		Ps2_Clk => Ps2_Clk, 
		Ps2_Data => Ps2_Data, 
		RX => RX, 
		TX => TX, 
		TONE => TONE, 
		VGA_HSYNC => VGA_HSYNC, 
		VGA_VSYNC => VGA_VSYNC, 
		VGA_RED => VGA_RED, 
		VGA_GREEN => VGA_GREEN, 
		VGA_BLUE => VGA_BLUE, 
		Clk => Clk 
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
