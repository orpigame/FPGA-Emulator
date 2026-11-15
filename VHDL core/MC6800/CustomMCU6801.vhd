---------------------------------------------------------------------------
-- Author: D.LAURENS 
-- 
-- Create Date:    14:49:30 05/19/2015 
-- Design Name: 
-- Module Name:    CustomMCU6801 - Behavioral 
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
-- Emulation of an MC6801/03 microcontroller
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all;

entity CustomMCU6801 is
   port ( Clk      : in    std_logic; 
          Rst      : in    std_logic; 
          IRQ      : in    std_logic; 
          NMI      : in    std_logic;  
          Data_In  : in    std_logic_vector (7 downto 0);
          E        : out   std_logic; 
          rw       : out   std_logic; 
          vma      : out   std_logic; 
          Data_Out : out   std_logic_vector (7 downto 0); 
          Address  : out   std_logic_vector (15 downto 0); 
          PORTA    : inout std_logic_vector (7 downto 0); 
          PORTB    : inout std_logic_vector (4 downto 0)
         );
end CustomMCU6801;

architecture BEHAVIORAL of CustomMCU6801 is

   -- Clock signals
   signal ClkMCU         : std_logic;

   signal VMA_MCU        : std_logic;
   signal RW_MCU         : std_logic;
   signal EnRxIn         : std_logic;
   signal EnTxOut        : std_logic;
   signal ICR_In         : std_logic;
   signal IOPORT_CS      : std_logic;
   signal IRQ_ICF        : std_logic;
   signal IRQ_OCF        : std_logic;
   signal IRQ_TOF        : std_logic;
   signal OCF_Out        : std_logic;   
   signal RX             : std_logic;
   signal Timer_CS       : std_logic;
   signal TX             : std_logic;
   signal UART_CS        : std_logic;
   signal UART_IRQ       : std_logic;
   signal We_High        : std_logic;
   signal We_Low         : std_logic;      
   signal Data_In_Int    : std_logic_vector (7 downto 0);
   signal IOPORT_Q_OUT   : std_logic_vector (7 downto 0);
   signal Q_Out_High     : std_logic_vector (7 downto 0);
   signal Q_Out_Low      : std_logic_vector (7 downto 0);
   signal Timer_Q_Out    : std_logic_vector (7 downto 0);
   signal UART_Q_Out     : std_logic_vector (7 downto 0);
   signal Data_Out_MCU   : std_logic_vector (7 downto 0);
   signal Address_MCU    : std_logic_vector (15 downto 0);
      
begin
   Address  <= Address_MCU;
   Data_Out <= Data_Out_MCU;
   E        <= ClkMCU;
   rw       <= RW_MCU;
   vma      <= VMA_MCU;
   
   -- Clock 1Mhz
   Clock : entity work.CPU_Internal_Clock
      Port map ( Clk => Clk,
                 E   => ClkMCU
                );
      
   CPU : entity work.cpu01
      port map (clk      => ClkMCU,
                data_in  => Data_In_Int,
                IRQ      => IRQ,
                irq_icf  => IRQ_ICF,
                irq_ocf  => IRQ_OCF,
                irq_sci  => UART_IRQ,
                irq_tof  => IRQ_TOF,
                NMI      => NMI,
                rst      => Rst,
                address  => Address_MCU,
                data_out => Data_Out_MCU,
                rw       => RW_MCU,
                vma      => VMA_MCU
                );
       
   InternalRAM : entity work.RAM128X8
      port map (Address(5 downto 0)=>Address_MCU(5 downto 0),
                Clk        => Clk,
                Q_In       => Data_Out_MCU,
                We_High    => We_High,
                We_Low     => We_Low,
                Q_Out_High => Q_Out_High,
                Q_Out_Low  => Q_Out_Low
                );
   
   AdressDecoder : entity work.InternalDecoder
      port map (Address      => Address_MCU,
                Data_In      => Data_In,
                IOPORT_Q_In  => IOPORT_Q_OUT,
                Q_In_High    => Q_Out_High,
                Q_In_Low     => Q_Out_Low,
                RW           => RW_MCU,
                Timer_Q_In   => Timer_Q_Out,
                UART_Q_In    => UART_Q_Out,
                vma          => VMA_MCU,
                Data_Out_Int => Data_In_Int,
                IOPORT_CS    => IOPORT_CS,
                TIMER_CS     => Timer_CS,
                UART_CS      => UART_CS,
                We_High      => We_High,
                We_Low       => We_Low
                );
   
   CPU_UART : entity work.MiniUART
      port map (Addr(1 downto 0)=>Address_MCU(1 downto 0),
                Clk      => Clk,
                Cs       => UART_CS,
                Data_In  => Data_Out_MCU,
                Rst      => Rst,
                Rw       => RW_MCU,
                Rx       => RX,
                SysClk   => ClkMCU,
                Data_Out => UART_Q_Out,
                EnRxIn   => EnRxIn,
                EnTxOut  => EnTxOut,
                TX       => TX,
                UART_Irq => UART_IRQ
                );
   
   CPU_TIMER : entity work.timer
      port map (Addr(2 downto 0)=>Address_MCU(2 downto 0),
                clk      => ClkMCU,
                cs       => TIMER_CS,
                data_in  => Data_Out_MCU,
                ICR_In   => ICR_In,
                rst      => Rst,
                rw       => RW_MCU,
                data_out => Timer_Q_Out,
                irq_icf  => IRQ_ICF,
                irq_ocf  => IRQ_OCF,
                irq_tof  => IRQ_TOF,
                OCF_Out  => OCF_Out
                );
   
   CPU_IOPORT : entity work.ioport
      port map (addr(1 downto 0)=>Address_MCU(1 downto 0),
                clk      => ClkMCU,
                cs       => IOPORT_CS,
                data_in  => Data_Out_MCU,
                EnRxIn   => EnRxIn,
                EnTxOut  => EnTxOut,
                OCF_In   => OCF_Out,
                rw       => RW_MCU,
                Tx       => TX,
                data_out => IOPORT_Q_OUT,
                ICR_Out  => ICR_In,
                Rx       => RX,
                port1_io => PORTA,
                port2_io => PORTB
                );

end BEHAVIORAL;