----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date:    14:49:30 05/19/2016 
-- Design Name: 
-- Module Name:    Top_Level - Behavioral 
-- Project Name: 
-- Target Devices: XC7A35T
-- Tool versions: 
-- Description: 
--
-- Dependencies:  
--
-- Revision: 
-- Revision 1.00 - File Created
-- Additional Comments: 
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all; 

library UNISIM;
use UNISIM.Vcomponents.ALL;


entity Top_Level is
  port ( Clk       : in  std_logic; 
         Ps2_Clk   : in  std_logic; 
         Ps2_Data  : in  std_logic; 
         Reset     : in  std_logic; 
         RX        : in  std_logic; 
         Tone      : out std_logic; 
         VGA_HSYNC : out std_logic; 
         VGA_VSYNC : out std_logic;
         rgb       : out std_logic_vector(11 downto 0) 
        );
end Top_Level;

architecture BEHAVIORAL of Top_Level is
  
-- Signaux
signal Rst            : std_logic;
signal RstCPU         : std_logic;
signal RstVDU         : std_logic;
signal GlobalCPURst   : std_logic;
signal GlobalVDURst   : std_logic;
signal CLK50Mhz       : std_logic;
signal CLKCpu         : std_logic;
signal Locked         : std_logic;
signal WAIT_q         : std_logic;
signal VSYNC          : std_logic;
signal HSYNC          : std_logic;
signal G2_n           : std_logic;
signal Cs_Rom_n       : std_logic;
signal Cs_Ram_n       : std_logic;
signal Cs_80_n        : std_logic;
signal Cs_A0_n        : std_logic;
signal Cs_C0_n        : std_logic;
signal Cs_E0_n        : std_logic;
signal IO80W_n        : std_logic;
signal IOA0W_n        : std_logic; 
signal IOA0R_n        : std_logic; 
signal IOC0W_n        : std_logic; 
signal IOE0W_n        : std_logic; 
signal IOE0R_n        : std_logic; 
signal We             : std_logic_vector(1 downto 0);
signal R              : std_logic_vector(3 downto 0);
signal G              : std_logic_vector(3 downto 0);
signal B              : std_logic_vector(3 downto 0);
signal QOut_Ram       : std_logic_vector(7 downto 0);
signal QOut_Rom       : std_logic_vector(7 downto 0);
signal Qout_VDG       : std_logic_vector(7 downto 0);
signal Qout_CTRL      : std_logic_vector(7 downto 0);
signal CartDOut       : std_logic_vector(7 downto 0);
  
signal CntClockCPU    : integer range 0 to 6;

-- Signaux Z80
signal IORQ_n         : std_logic;
signal MREQ_n         : std_logic;
signal RD_n           : std_logic;
signal WR_n           : std_logic;
signal M1_n           : std_logic;
signal RFSH_n         : std_logic;
signal NMI_n          : std_logic; 
signal WAIT_n_q       : std_logic;
signal DI             : std_logic_vector(7 downto 0);
signal DO             : std_logic_vector(7 downto 0);
signal A              : std_logic_vector(15 downto 0);

-- DPRAM signals
signal RDCLK          : std_logic;
signal WRCLK          : std_logic;
signal WEA            : std_logic_vector(0 downto 0);
signal DOUT           : std_logic_vector(7 downto 0);
signal DIN            : std_logic_vector(7 downto 0);
signal WRADDR         : std_logic_vector(14 downto 0);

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
Rst <= (not locked);

  
  -- Z80  
  CPU : entity work.T80se
    port map ( BUSRQ_n => ACTIF,
               CLKEN   => ACTIF,
               CLK_n   => CLKCpu,
               DI      => DI,
               INT_n   => ACTIF,
               NMI_n   => NMI_n,
               RESET_n => GlobalCPURst,
               WAIT_n  => WAIT_n_q,
               A       => A,
               BUSAK_n => open,
               DO      => DO,
               HALT_n  => open,
               IORQ_n  => IORQ_n,
               MREQ_n  => MREQ_n,
               M1_n    => M1_n,
               RD_n    => RD_n,
               RFSH_n  => RFSH_n,
               WR_n    => WR_n
             );
 
 -- Global CPU reset : Used when the FPGA is turned on or to launch game from cartridge           
 GlobalCPURst <= locked and RstCPU;
             
  TMS9928A_VDU : entity work.TMS9928A 
    port map ( Rst       => GlobalVDURst, 
               Clk       => CLK50Mhz,
               Mode      => A(0),
               CSW_n     => IOA0W_n, 
               CSR_n     => IOA0R_n, 
               Qin       => DO,
               Int_n     => NMI_n,
               VS        => VSYNC,
               HS        => HSYNC,
               QOut      => Qout_VDG,
               R         => R,
               G         => G,
               B         => B
             );
 
 -- Global VPU reset : Used when the FPGA is turned on or to launch game from cartridge            
GlobalVDURst <= Rst or RstVDU;
           
  -- BIOS systeme 0x0000h..0x1FFFh --> 8Ko
  BIOS : entity work.ROM
    port map ( ADDR => A(12 downto 0),
               CLK  => CLKCpu, -- Using m1_n to add wait state to get on time data value
               DO   => QOut_Rom
              );
                       
  -- RAM systeme 0x6000h..0x7FFFh --> 1Ko  
  SystemRAM : entity work.RAM
    port map ( ADDR  => A(9 downto 0),
               CLK   => CLKCpu, -- Using m1_n to add wait state to get on time data value
               DI    => DO,
               WE    => WE,
               DO    => QOut_Ram
             ); 
             
 --Read/Write system ram memory           
We <= "01" when(Cs_Ram_n=INACTIF and WR_n=INACTIF) else
      "00"; 
    
  -- UART to RAM cartridge : Load game into cartridge memory ram
  CART : entity work.Configuration_Cartridge
    port map ( Clk    => CLK50Mhz,
               Rst    => Rst,
               DO     => CartDOut,
               WE     => WEA,
               WRADDR => WRADDR,
               RstCpu => RstCPU,
               RstVDU => RstVDU,
               RX     => Rx
              );

  -- CART 32Ko interface
  GAME :  entity work.CART
    port map ( RDCLK  => CLKCpu,
               WE     => WEA,
               DO     => DOUT,
               RDADDR => A(14 downto 0),
               WRCLK  => CLK50Mhz,
               DI     => CartDOut,
               WRADDR => WRADDR
              );

  -- Keyboard controller : Only one pad supported
  PS2 : entity work.Keyboard
    port map ( Reset    => Rst,
               Clk      => CLK50Mhz,
               Ps2_clk  => Ps2_Clk,
               Ps2_data => Ps2_data,
               A0       => A(0),
               IO80W_n  => IO80W_n,
               IOC0W_n  => IOC0W_n,
               IOE0R_n  => IOE0R_n,
               KeyData  => Qout_CTRL
             );
             
  Audio: entity work.SN76489  
    port map  ( CLK   => CLKCpu,                
                WE_n  => IOE0W_n, 
                CE_n  => '0',  
                D     => DO,            
                Ready => OPEN, 
                A_OUT => Tone              
              ); 

-- Address decoder
G2_n <= ACTIF when(RFSH_n=ACTIF and MREQ_n=INACTIF) else
        INACTIF;

-- 0x0000h..0x1FFFh --> 8Ko
Cs_Rom_n <= INACTIF when(G2_n=ACTIF and A(15 downto 13)="000") else
            ACTIF;
                       
-- 0x6000h..0x7FFFh --> 8Ko, only 1Ko used
Cs_Ram_n <= INACTIF when(G2_n=ACTIF and A(15 downto 13)="011") else
            ACTIF;
 
-- 0x8000h..0x9FFFh --> Cart 0         
Cs_80_n <= INACTIF when(G2_n=ACTIF and A(15 downto 13)="100") else
            ACTIF;
            
-- 0xA000h..0xBFFFh --> Cart 1         
Cs_A0_n <= INACTIF when(G2_n=ACTIF and A(15 downto 13)="101") else
            ACTIF;
            
-- 0xC000h..0xDFFFh --> Cart 2         
Cs_C0_n <= INACTIF when(G2_n=ACTIF and A(15 downto 13)="110") else
            ACTIF;
            
-- 0xE000h..0xFFFFh --> Cart 3         
Cs_E0_n <= INACTIF when(G2_n=ACTIF and A(15 downto 13)="111") else
            ACTIF;


-- 0x0080h..0x009Fh --> Controls _ Set to keypad mode            
IO80W_n <= INACTIF when(A(7 downto 5)="100" and WR_n=INACTIF and IORQ_n=INACTIF) else
           ACTIF;

-- 0x00A0h..0x00BFh --> Write data from VDG TMS9928A            
IOA0W_n <= INACTIF when(A(7 downto 5)="101" and WR_n=INACTIF and IORQ_n=INACTIF) else
           ACTIF;    
         
-- 0x00A0h..0x00BFh --> Read data from VDG TMS9928A            
IOA0R_n <= INACTIF when(A(7 downto 5)="101" and RD_n=INACTIF and IORQ_n=INACTIF) else
           ACTIF;  
           
-- 0x00C0h..0x00DFh --> Controls _ Set to joystick mode           
IOC0W_n <= INACTIF when(A(7 downto 5)="110" and WR_n=INACTIF and IORQ_n=INACTIF) else
           ACTIF;   
           
 -- 0x00E0h..0x00FFh --> Sound           
IOE0W_n <= INACTIF when(A(7 downto 5)="111" and WR_n=INACTIF and IORQ_n=INACTIF) else
           ACTIF; 
           
 -- 0x00E0h..0x00FFh --> Controls _ Set to keypad mode         
IOE0R_n <= INACTIF when(A(7 downto 5)="111" and RD_n=INACTIF and IORQ_n=INACTIF) else
           ACTIF;      

-- Data input to CPU
DI <= QOut_Rom  when(Cs_Rom_n=INACTIF) else -- data bios
      QOut_Ram  when(Cs_Ram_n=INACTIF and RD_n=INACTIF) else -- data ram
      Qout_VDG  when(IOA0R_n=INACTIF)  else -- data vdg
      Qout_CTRL when(IOE0R_n=INACTIF)  else -- data controller
      DOUT      when(Cs_80_n=INACTIF)  else -- data cart80
      DOUT      when(Cs_A0_n=INACTIF)  else -- data cartA0
      DOUT      when(Cs_C0_n=INACTIF)  else -- data cartC0
      DOUT      when(Cs_E0_n=INACTIF)  else -- data cartE0
      x"00";

---------------------------------------------
--           Clock 3.58Mhz to CPU          --
---------------------------------------------
process(Rst, Clk50Mhz, CntClockCPU) 
begin
  if(Rst=ACTIF) then
    CLKCpu      <= ACTIF;
    CntClockCPU <= 0;
  --
  elsif rising_edge(Clk50Mhz) then
    -- 50Mhz/7 --> 7.16Mhz/2 --> 3.58Mhz
    if(CntClockCPU=6) then
      CntClockCPU <= 0;
      CLKCpu      <= not(CLKCpu);
    --
    else
      CntClockCPU <= CntClockCPU + 1;
    end if;
  end if;
end process;

--------------------------------------------
--           Process m1_wait              --
--------------------------------------------
process(locked, M1_n, CLKCpu) 
begin
  -- M1_n = '1' no wait state
  if(locked=INACTIF or M1_n=ACTIF) then
    WAIT_q <= INACTIF;
  -- M1_n ='0' adding one wait state
  elsif rising_edge(CLKCpu) then
    WAIT_q <= not WAIT_q;
  end if;
end process;

-- not 
WAIT_n_q <= not WAIT_q;

-- VGA H and V sync 
VGA_VSYNC <= VSYNC;  
VGA_HSYNC <= HSYNC;

-- RGB output
rgb <= R&G&B;

end BEHAVIORAL;