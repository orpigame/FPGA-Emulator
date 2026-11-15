----------------------------------------------------------------------------------
-- Author:       D.LAURENS
-- 
-- Create Date: 03.11.2016 10:57:06
-- Design Name: 
-- Module Name: MiniUART - Behavioral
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
-- UART management
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.ALL;
use ieee.numeric_std.ALL;
library UNISIM;
use UNISIM.Vcomponents.ALL;

entity MiniUART is
   port ( Addr     : in    std_logic_vector(1 downto 0); 
          Clk      : in    std_logic; 
          Cs       : in    std_logic; 
          Data_In  : in    std_logic_vector(7 downto 0); 
          Rd_n     : in    std_logic; 
          Rst      : in    std_logic; 
          Rw_n     : in    std_logic; 
          Rx       : in    std_logic; 
          Data_Out : out   std_logic_vector(7 downto 0); 
          TX       : out   std_logic);
end MiniUART;

architecture BEHAVIORAL of MiniUART is
   signal BaudRate               : std_logic_vector(1 downto 0);
   signal Load                   : std_logic;
   signal ORFE                   : std_logic;
   signal QRx_In                 : std_logic_vector(7 downto 0);
   signal QTx_Out                : std_logic_vector(7 downto 0);
   signal RAZ                    : std_logic;
   signal RDRF                   : std_logic;
   signal TDRE                   : std_logic;
   signal Top                    : std_logic;
   
begin
   XLXI_10 : entity work.RxUnit
      port map (Clk   => Clk,
                RAZ   => '0',
                Rst   => RAZ,
                RX    => Rx,
                TopRx => Top,
                ORFE  => ORFE,
                Qout  => QRx_In,
                RDRF => RDRF
               );
   
   XLXI_12 : entity work.TxUnit
      port map (Clk   => Clk,
                Load  => Load,
                Qin   => QTx_Out,
                Rst   => Rst,
                TopTx => Top,
                TDRE  => TDRE,
                TX    => TX
               );
   
   XLXI_20 : entity work.ClkUnit
      port map (Baudrate => BaudRate,
                Clk      => Clk,
                Top      => Top
               );
   
   XLXI_21 : entity work.UARTControler
      port map (Addr     => Addr,
                Clk      => Clk,
                Cs       => Cs,
                Data_In  => Data_In,
                ORFE     => ORFE,
                QRx_In   => QRx_In,
                RDRF     => RDRF,
                Rd_n     => Rd_n,
                Rst      => Rst,
                Rw_n     => Rw_n,
                TDRE     => TDRE,
                Baudrate => BaudRate,
                Data_Out => Data_Out,
                Load     => Load,
                QTx_Out  => QTx_Out,
                RAZ      => RAZ
               );
   
end BEHAVIORAL;
