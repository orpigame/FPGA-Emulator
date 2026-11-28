----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date: 01.04.2025 12:45:50
-- Design Name: 
-- Module Name: Top_Level - Behavioral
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
-- Emulation of a DRAGON 32 computer.
-- MC6809 module from John E. Kent 
-- MC6847 custom,
-- MC6883 custom,
-- 16KB system ROM,
-- 32KB user RAM,
-- 4KB VDP RAM
-- 256-byte debug monitor ROM
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all;

entity Top_Level is
   port ( Reset       : in    std_logic;
          Clk         : in    std_logic; 
          SCLK_Mouse  : in    std_logic; 
          Dout_Mouse  : in    std_logic; 
          Ps2_Clk     : in    std_logic; 
          Ps2_Data    : in    std_logic; 
          RX          : in    std_logic; 
          sw0         : in    std_logic; -- Enable sound
          sw1         : in    std_logic; -- Enable Joystick
          Tone        : out   std_logic; 
          TX          : out   std_logic; 
          VGA_HSYNC_n : out   std_logic; 
          VGA_VSYNC_n : out   std_logic;
          rgb         : out   std_logic_vector(11 downto 0) 
        );
end Top_Level;

architecture BEHAVIORAL of Top_Level is

-- clock signal
signal CLK50Mhz     : std_logic;
signal E            : std_logic;

-- SAM signal
signal Vclk         : std_logic;
signal s0           : std_logic;
signal s1           : std_logic;
signal s2           : std_logic;
signal HS_n0        : std_logic;
signal S            : std_logic_vector(2 downto 0);

-- MC6847 signals
signal an_g         : std_logic;
signal Css          : std_logic;
signal gm0          : std_logic;
signal gm1          : std_logic;
signal gm2          : std_logic;
signal HSYNC_n      : std_logic;
signal VSYNC_n      : std_logic;

-- MC6809 signals
signal vma          : std_logic;
signal rw           : std_logic;
signal nmi          : std_logic;
signal firq         : std_logic;
signal irq          : std_logic;
signal halt         : std_logic;
signal hold         : std_logic;
signal data_out     : std_logic_vector(7 downto 0);
signal data_in      : std_logic_vector(7 downto 0);
signal addr         : std_logic_vector(15 downto 0);

-- PIA signals
signal P0           : std_logic;
signal P1           : std_logic;
signal IRQA_PIA0    : std_logic;
signal IRQB_PIA0    : std_logic;
signal IRQA_PIA1    : std_logic;
signal IRQB_PIA1    : std_logic;
signal CA1_PIA1     : std_logic;
signal CB1_PIA1     : std_logic;
signal CA2_PIA0     : std_logic;
signal CB2_PIA0     : std_logic;
signal CB2_PIA1     : std_logic;
signal QPIA0        : std_logic_vector(7 downto 0);
signal QPIA1        : std_logic_vector(7 downto 0);
signal PA0          : std_logic_vector(7 downto 0);
signal PB0          : std_logic_vector(7 downto 0);
signal PA1          : std_logic_vector(7 downto 0);
signal PB1          : std_logic_vector(7 downto 0);
signal PA0_OE       : std_logic_vector(7 downto 0);
signal PB0_OE       : std_logic_vector(7 downto 0);
signal PA1_OE       : std_logic_vector(7 downto 0);
signal PB1_OE       : std_logic_vector(7 downto 0);

-- Mouse
signal Update   : std_logic; 
signal Mouse    : std_logic_vector(1 downto 0);  
signal X_DAC    : std_logic_vector(5 downto 0);  
signal Y_DAC    : std_logic_vector(5 downto 0);
signal X_DAC_c  : std_logic_vector(7 downto 0);  
signal Y_DAC_c  : std_logic_vector(7 downto 0);
signal X        : std_logic_vector(7 downto 0); 
signal y        : std_logic_vector(7 downto 0); 
signal STATUS   : std_logic_vector(7 downto 0);

-- Signals
signal rst          : std_logic;
signal Locked       : std_logic;
signal Rst_Sync     : std_logic_vector(1 downto 0) := "11";
signal Wr_Ram      : std_logic;
signal UART_CS      : std_logic;
signal WAVE         : std_logic;
signal TSND         : std_logic;
signal ESND         : std_logic;
signal FIRE1        : std_logic;
signal FIRE2        : std_logic;
signal Fh_HSYNC     : std_logic;
signal Fd_HSYNC     : std_logic;
signal HS_n         : std_logic;
signal Int_Tone     : std_logic;
signal STEP         : std_logic_vector(1 downto 0);
signal Sr_HSYNC     : std_logic_vector(1 downto 0);
signal DAC          : std_logic_vector(5 downto 0);
signal QDEBUG       : std_logic_vector(7 downto 0);
signal QUART        : std_logic_vector(7 downto 0);
signal QRam         : std_logic_vector(7 downto 0);
signal Qrom         : std_logic_vector(7 downto 0);
signal QVDU_Out     : std_logic_vector(7 downto 0);
signal VDU_Addr     : std_logic_vector(12 downto 0);
signal ADDRA        : std_logic_vector(15 downto 0);

-- alias
alias RED           : std_logic is RGB(3);
alias GREEN         : std_logic is RGB(7);
alias BLUE          : std_logic is RGB(11);

-- CD4529
alias MUXA          : std_logic is CA2_PIA0;
alias MUXB          : std_logic is CB2_PIA0;
alias STY           : std_logic is CB2_PIA1;
alias SND           : std_logic is PB1(1); -- One bit sound
alias JCMP          : std_logic is PA0(7); -- PA7 is usually an input, and is connected to output of a comparator,
alias BUSY          : std_logic is PB1(0);
alias ACK           : std_logic is CA1_PIA1;
alias CART          : std_logic is CB1_PIA1;

-- Mouse
alias L_Button : std_logic is STATUS(0);  
alias R_Button : std_logic is STATUS(1);  
alias Sign_B_X : std_logic is STATUS(4);  -- Sign direction X
alias Sign_B_Y : std_logic is STATUS(5);  -- Sign direction Y
alias Over_X   : std_logic is STATUS(6);  -- High state overflow X direction
alias Over_Y   : std_logic is STATUS(7);  -- High state overflow Y direction
alias X_DIV4   : std_logic_vector(5 downto 0) is X(7 downto 2);
alias Y_DIV4   : std_logic_vector(5 downto 0) is Y(7 downto 2);

begin

   -- Clock generator
   --    Clkin    => 100Mhz
   --    Clk_Out1 => 50Mhz
   SysClock : entity work.ClockGen
      port map (ClkIn    => Clk,
                Clk50Mhz => CLK50Mhz,
                Reset    => Reset,
                LOCKED   => Locked
               );
      
-- Reset
-- Rst is taken from a flip-flop rather than from the "not locked" inverter:
-- a LUT driving the asynchronous resets of the whole design is flagged by
-- Vivado (LUTAR-1). Two stages also synchronise the release of the reset
-- with CLK50Mhz, since LOCKED is asynchronous to it. The initial value keeps
-- the design in reset from configuration until the MMCM is locked.
process(CLK50Mhz)
begin
  if rising_edge(CLK50Mhz) then
    Rst_Sync <= Rst_Sync(0) & (not Locked);
  end if;
end process;
Rst <= Rst_Sync(1);

   -- MC6847
   VDU : entity work.MC6847
      port map (CLK         => Vclk,
                an_g        => an_g,
                an_s        => QVDU_Out(7),
                css         => Css,
                gm0         => gm0,
                gm1         => gm1,
                gm2         => gm2,
                intn_ext    => gm0,
                inv_Char    => QVDU_Out(6),
                RAMData     => QVDU_Out,
                RAMAddr     => VDU_Addr,
                VGA_BLUE    => BLUE,
                VGA_GREEN   => GREEN,
                VGA_RED     => RED,
                VGA_HSYNC_n => HSYNC_n,
                VGA_VSYNC_n => VSYNC_n
               );
 
   -- Keyboard    
   PS2_Controler : entity work.Keyboard
     port map (Reset    => Rst,
               Clk      => Clk50Mhz,
               Row      => PA0(6 downto 0),
               Ps2_clk  => Ps2_Clk,
               Ps2_data => Ps2_Data,
               FIRE1    => FIRE1,
               FIRE2    => FIRE2,
               Column   => PB0,
               PA0_OE   => PA0_OE(6 downto 0)
              );
                             
   -- Mouse
   Mouse_Controller : entity work.Mouse_Controller 
     port map( Rst    => Rst,
               clk    => Clk50Mhz,                   
               SCLK   => SCLK_Mouse,
               DATA   => Dout_Mouse,
               Update => Update,
               X      => X,
               y      => Y,
               STATUS => STATUS      
             );
              
   -- UART
   UART : entity work.MiniUART
     port map (addr      => addr(1 downto 0),
               Clk       => Clk50Mhz,
               Cs        => UART_CS,
               Data_In   => data_out,
               Rst       => Rst,
               Rw        => rw,
               Rx        => RX,
               Data_Out  => QUART,
               TX        => TX
               );
               
   -- MC6809
   CPU : entity work.cpu09
     port map (clk      =>  E,
		       rst      =>  Rst, 
		       vma      =>  vma,
		       addr     =>  addr,
		       rw       =>  rw,
	           data_out =>  data_out,
	           data_in  =>  data_in,
		       irq      =>  irq,
		       firq     =>  firq,
		       nmi      =>  nmi,
		       halt     =>  halt, 
		       hold     =>  hold
              );
   
   -- Address decoder
   Decoder : entity work.AddressDecoder
     port map (Address     => addr,
               QDEBUG      => QDEBUG,
               QUART       => QUART,
               Qram        => QRam,
               Qrom        => Qrom,
               QPIA0       => QPIA0,
               QPIA1       => QPIA1,               
               RW          => RW,
               vma         => vma,
               P0          => P0,
               P1          => P1,
               S           => S,
               Data_Out    => data_in,
               Wr_Ram      => Wr_Ram,
               UART_CS     => UART_CS
              );

S <= s2&s1&s0;
               
   PIA1 : entity work.PIA_MC6821  
	 port map (CLK    => E,
               rst    => Rst,
               cs     => P1,
               RW     => RW,
               RS0    => addr(0), 
               RS1    => addr(1), 
               Qin    => data_out,
 	           IRQA   => IRQA_PIA1,
	           IRQB   => IRQB_PIA1,
	           CA1    => CA1_PIA1,
	           CB1    => CB1_PIA1,
	           CA2    => OPEN,
	           CB2    => CB2_PIA1,
	           QOut   => QPIA1,
	           PA     => PA1,
	           PB     => PB1,
	           PA_OE  => PA1_OE,
	           PB_OE  => PB1_OE,
	           CA2_OE => OPEN,
	           CB2_OE => OPEN
	          );
	          
   PIA0 : entity work.PIA_MC6821  
	 port map (CLK    => E,
               rst    => Rst,
               cs     => P0,
               RW     => RW,
               RS0    => addr(0), 
               RS1    => addr(1), 
               Qin    => data_out,
 	           IRQA   => IRQA_PIA0,
	           IRQB   => IRQB_PIA0,
	           CA1    => HS_n,
	           CB1    => VSYNC_n,
	           CA2    => CA2_PIA0,
	           CB2    => CB2_PIA0,
	           QOut   => QPIA0,
	           PA     => PA0,
	           PB     => PB0,
	           PA_OE  => PA0_OE,
	           PB_OE  => OPEN,
	           CA2_OE => OPEN,
	           CB2_OE => OPEN	            
	          );
    
   -- Custom SAM
   Custom_SAM : entity work.SAM           
     Port map ( Clk      => CLK50Mhz,
                RW       => rw,
                vma      => vma,
                HS_n     => HS_n0,
                DA0      => VDU_Addr(0),
                Address  => addr, 
                E        => E,
                Vclk     => Vclk,
                s0       => s0,
                s1       => s1,
                s2       => s2,                                
                Addr_Out => ADDRA
               );
               
   -- RAMDP : 0x0000h..0x7FFFh
   RAMDP : entity work.RAM
     port map (DOA    => QVDU_Out,
               DOB    => QRam,
               ADDRA  => ADDRA(14 downto 0),
               ADDRB  => addr(14 downto 0),
               CLKA   => CLK50Mhz,
               CLKB   => CLK50Mhz,
               DIA    => x"00",
               DIB    => data_out,
               WEA    => "0",
               WEB(0) => Wr_Ram 
              );   

   -- ROM DEBUG : 0xC000h..0xC0ADh
   Dbg_rom : entity work.ROM_MONITOR  
     port map (O => QDEBUG,
               A => addr(7 downto 0)
              );
   
   -- ROM : 0x8000h..0xBFFFh
   System_rom : entity work.ROM
     port map (ADDR => addr(13 downto 0),
               CLK  => CLK50Mhz,
               DO   => Qrom
              );
              
-- HSYNC Shift register    
process(CLK50Mhz, Sr_HSYNC)
begin
  if Rising_edge(CLK50Mhz) then
    Sr_HSYNC <= Sr_HSYNC(0)&HSYNC_n;
  end if;
end process; 

-- Rising edge HSYNC detection
Fh_HSYNC <= ACTIF when(Sr_HSYNC="01") else
            INACTIF;

-- Falling edge HSYNC detection          
Fd_HSYNC <= ACTIF when(Sr_HSYNC="10") else
            INACTIF;

------------------------------------------------------
-- HSYNC_n line divisor                             --
-- > 32us --> 64us                                  --
--                                                  --                         
--                                                  -- 
-- HSYNC_n __________      __________      ______   --
--                   |____|          |____|         --
--                                                  --                         
--                                                  -- 
-- HS_n _____________                      ______   --
--                   |____________________|         --
--                                                  -- 
------------------------------------------------------
process(Rst, CLK50Mhz, Fh_HSYNC, Fd_HSYNC, STEP)
begin
  if(Rst=ACTIF) then
    HS_n <= ACTIF;
    STEP <= "00"; 
  --
  elsif Rising_edge(CLK50Mhz) then
    if(STEP="00") then
      -- Wait Fh signal
      if(Fh_HSYNC=ACTIF) then
        HS_n <= ACTIF;  
        STEP <= "01";
      end if;
    --
    elsif(STEP="01") then
      -- Wait Fh signal
      if(Fh_HSYNC=ACTIF) then
        STEP <= "10";
      end if;
    --
    else
      -- Wait Fd signal
      if(Fd_HSYNC=ACTIF) then
        HS_n <= INACTIF; 
        STEP <= "00";
      end if;   
    end if;        
  end if;
end process;

-- HS_n0 synchronization VDU to SAM    
process(CLK50Mhz)
begin
  if Rising_edge(CLK50Mhz) then
    HS_n0 <= HSYNC_n and VSYNC_n;
  end if;
end process; 
 
-------------------------------    
-- JOYSTICK/MOUSE management -- 
-------------------------------   
process(Rst, CLK50Mhz, Update)
begin
  if(Rst=ACTIF) then
    X_DAC <= "100000";
    Y_DAC <= "100000";
    FIRE1 <= ACTIF; 
    FIRE2 <= ACTIF;
    MOUSE <= "00"; 
  
  elsif Rising_Edge(CLK50Mhz) then
    if(MOUSE="00") then
      if (Update=ACTIF) then
        -- Copy X and Y current position
        if(Sign_B_X=INACTIF) then
          X_DAC_c <= "00"&X_DIV4;
        --
        else
          X_DAC_c <= x"FF"-X;
        end if;
      
        if(Sign_B_Y=INACTIF) then
          Y_DAC_c <= "00"&Y_DIV4;
        --
        else
          Y_DAC_c <= x"FF"-Y;
        end if;
      
        -- Left button
        if(L_Button=ACTIF) then
          FIRE1 <= INACTIF;
        --
        else
          FIRE1 <= ACTIF;      
        end if;
      
        -- Right button
        if(R_Button=ACTIF) then
          FIRE2 <= INACTIF;
        --
        else
          FIRE2 <= ACTIF;      
        end if;
        MOUSE <= "01"; 
      end if;
      
    --
    elsif(MOUSE="01") then
      -- Negative X position
      if(Sign_B_X=ACTIF) then  
        X_DAC_c <= x"FF"-("00"&X_DAC_c(7 downto 2)); 
      end if;
      
      -- Negative Y position
      if(Sign_B_Y=ACTIF) then  
        Y_DAC_c <= x"FF"-("00"&Y_DAC_c(7 downto 2)); 
      end if;      
      MOUSE <= "10";  
   
    --
    elsif(MOUSE="10") then  
      X_DAC_c <= X_DAC_c + ("00"&X_DAC); 
      Y_DAC_c <= Y_DAC_c + ("00"&Y_DAC); 
      MOUSE <= "11";  
  
    --
    else
      -- Positive?
      if(Sign_B_X=INACTIF) then 
        -- Upper bound exceeded?
        if(X_DAC_c>x"3F") then
          X_DAC <= (others=>'1');
        --
        else
          X_DAC <= X_DAC_c(5 downto 0); 
        end if;
      -- Negative
      else
        -- Lower bound exceeded?
        if(X_DAC_c>x"3F") then
          X_DAC <= (others=>'0');
        --
        else
          X_DAC <= X_DAC_c(5 downto 0); 
        end if;      
      end if;
      
      -- Positive?
      if(Sign_B_Y=INACTIF) then 
        -- Upper bound exceeded?
        if(Y_DAC_c>x"3F") then
          Y_DAC <= (others=>'1');
        --
        else
          Y_DAC <= Y_DAC_c(5 downto 0); 
        end if;
      -- Negative
      else
        -- Lower bound exceeded?
        if(Y_DAC_c>x"3F") then
          Y_DAC <= (others=>'0');
        --
        else
          Y_DAC <= Y_DAC_c(5 downto 0); 
        end if;      
      end if;
      MOUSE <= "00";    
    end if;
  end if;
end process;

-- Sound management
-- The analog MUX selects between several sound sources for the output:
-- sound from the DAC, from the tape IN/OUT interface and from the cartridge external sound.
-- The selection is made through the CD4529 via A, B, STY and the Y0..Y1 inputs.
-- Sound is enabled when STY=1 (CB2_PIA1)
-- Selection table
-- 
--   STY   B    A
--    1    0    0   --> DAC (CD4050) or tape OUT sound      --> PIN Y0  --> DAC
--    1    0    1   --> Tape IN sound                       --> PIN Y1  --> TSND
--    1    1    0   --> ESND external sound                 --> PIN Y2  --> ESND
--    1    1    1   --> Low level (0V)                      --> PIN Y3  --> GND
--    0    x    x   --> Sound is switched on/off through PB1(1) of PIA1

Int_Tone <= WAVE    when(MUXA=INACTIF and MUXB=INACTIF) else
            TSND    when(MUXA=ACTIF   and MUXB=INACTIF) else
            ESND    when(MUXA=INACTIF and MUXB=ACTIF) else
            INACTIF;
        
Tone <= Int_Tone or SND when(sw0=ACTIF) else -- Disable sound
        INACTIF;

WAVE <= PA1(2) or PA1(3) or PA1(4) or PA1(5) or PA1(6) or PA1(7); -- Logical OR for the DAC sound output

-- DAC
DAC <= PA1(7)&PA1(6)&PA1(5)&PA1(4)&PA1(3)&PA1(2);
        
-- VDU signal
Css  <= PB1(3);
gm0  <= PB1(4);       
gm1  <= PB1(5);      
gm2  <= PB1(6);   
an_g <= PB1(7);

-- JCMP joystick/Mouse
--   B     A
--   0     0     : Rx = X0 
--   0     1     : Ry = X1
-- JCMP (PA7) is usually an input, and is connected to output of a comparator, 
-- one input of which is the output from the DAC connected to PIA1 , the other 
-- input being selected from any of the four joystick axes. This allows the joystick
-- positions to be determined by comparing their analogue input with successive outputs from the DAC.
JCMP <= 'Z' when(PA0_OE(7)=ACTIF) else 
        ACTIF when(sw1=INACTIF) else -- Disable joystick
        INACTIF when(DAC>X_DAC and MUXA=INACTIF and MUXB=INACTIF) else  
        INACTIF when(DAC>("111111"-Y_DAC) and MUXA=ACTIF and MUXB=INACTIF) else  
        ACTIF;
 
-- BUSY
BUSY <= ACTIF when(PB1_OE(0)=INACTIF) else
        'Z';
          
-- ACK
ACK <= ACTIF;   

-- CART
CART <= ACTIF;

-- No external sound
ESND <= INACTIF; 

-- No tape Sound
TSND <= INACTIF;   
              
-- CPU IRQ
irq <= IRQA_PIA0 nand IRQB_PIA0;

firq <= IRQA_PIA1 nand IRQB_PIA1;

-- not used
nmi   <= INACTIF;
halt  <= INACTIF;
hold  <= INACTIF;
             
-- RGB
RGB(2 downto 0)  <= "111";
RGB(6 downto 4)  <= "111";
RGB(10 downto 8) <= "111";

-- Sync
VGA_HSYNC_n <= HSYNC_n;
VGA_VSYNC_n <= VSYNC_n;
   
end BEHAVIORAL;
