----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date: 18.06.2025 10:57:06
-- Design Name: 
-- Module Name: Configuration_Cartridge - Behavioral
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
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all;

entity Configuration_Cartridge is
   port ( Clk      : in  std_logic; 
          Rst      : in  std_logic; 
          RX       : in  std_logic; 
          RstCpu   : out std_logic;
          RstVDU   : out std_logic;
          WE       : out std_logic_vector(0 downto 0); 
          DO       : out std_logic_vector(7 downto 0);
          WRADDR   : out std_logic_vector(14 downto 0)
         );
end Configuration_Cartridge;

architecture BEHAVIORAL of Configuration_Cartridge is

signal RstTimeOut    : std_logic;
signal TimeOut       : std_logic;
signal TimeOutOk     : std_logic;
signal Rx_Ok         : std_logic;
signal Sr_Timeout    : std_logic_vector(1 downto 0);
signal MAE           : std_logic_vector(1 downto 0);
signal QRx           : std_logic_vector(7 downto 0);  
signal ADDR          : std_logic_vector(14 downto 0); 

signal TimeCounter   : integer range 0 to 125000-1; -- 5ms before Timeout

begin
  -- Mini UART : 115200 rate bits, no parity
  UART : entity work.MiniUART
    port map ( Clk  => Clk,
               Rst  => Rst,
               QRx  => QRx,
               RxOk => Rx_Ok,
               RX   => RX
              );

-------------------------------------
-- Get back data from serial link  --
-- and save them into memory cart  --                                    
-------------------------------------
process(Rst, TimeOutOk, Clk, Rx_Ok)
begin
  if(Rst=ACTIF) then
    RstCpu <= ACTIF;
    RstVDU <= ACTIF;
    WE     <= "0";
    ADDR   <= (others=>'0');
    MAE    <= (others=>'0');
  
  -- TimeOut occured
  elsif(TimeOutOk=ACTIF) then
    RstCpu <= ACTIF; -- Reset CPU entity
    RstVDU <= ACTIF; -- Reset TMS entity
    WE     <= "0";
    ADDR   <= (others=>'0');
    MAE    <= (others=>'0');
 
  --
  elsif rising_edge(clk) then
    if(MAE="00") then
      RstVDU <= INACTIF;
      WE     <= "0";
      ADDR   <= (others=>'0');
      -- Waiting for header byte 0x55h or 0xAAh
      if(Rx_Ok=ACTIF) then
        -- Checking header
        if(QRx=x"55" or QRx=x"AA" ) then
          RstCpu     <= INACTIF;
          RstTimeOut <= INACTIF;
          DO         <= QRx;
          WE         <= "1";
          MAE        <= "01";
        end if;
      --
      else
        RstTimeOut <= ACTIF;
      end if;
      
    -- Increase address memory card
    elsif(MAE="01") then 
      WE   <= "0";
      ADDR <= ADDR + 1;
      MAE  <= "10";  
          
    -- Get back data until timeout serial link
    elsif(MAE="10") then 
      -- Check data
      if(Rx_Ok=ACTIF) then
        DO  <= QRx;
        -- Write data into memory cart
        WE  <= "1";
        MAE <= "11";    
      end if;
    -- Increase address memory card
    else
      WE   <= "0";
      ADDR <= ADDR + 1;
      MAE  <= "10"; 
    end if;   
  end if;
end process;

----------------------------------
-- TimeOut around 5ms           --                                    
----------------------------------
process(Rst, RstTimeOut, Rx_Ok, Clk)
begin
  -- Restart TimeOut counter
  if(Rst=ACTIF or RstTimeOut=ACTIF or Rx_Ok=ACTIF) then
    TimeOut     <= INACTIF;
    TimeCounter <= 0;
  --
  elsif rising_edge(clk) then
    -- Shift register
    Sr_Timeout <= Sr_Timeout(0)&TimeOut;
    -- TimeOut counter reached
    if(TimeCounter=125000-1) then
      TimeOut <= ACTIF;
    --
    else
      TimeCounter <= TimeCounter + 1;
    end if;
  end if;
end process;

-- One pulse for the timeout serial link
TimeOutOk <= ACTIF when(Sr_Timeout="01") else
             INACTIF;

--
WRADDR <= ADDR;

end BEHAVIORAL;
