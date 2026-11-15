----------------------------------------------------------------------------------
-- Author: D.LAURENS 
-- 
-- Create Date:    17:23:50 03/23/2015 
-- Design Name: 
-- Module Name:    ioport - Behavioral 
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
-- MC6801/03 I/O management, PORTA/PORTB
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use work.define.all; 

entity ioport is
	port ( clk    : in std_logic;
         cs       : in std_logic;
         rw       : in std_logic;
         Tx       : in std_logic;
         EnTxOut  : in std_logic;
         EnRxIn   : in std_logic;
         OCF_In   : in std_logic;
         addr     : in std_logic_vector(1 downto 0);
         data_in  : in std_logic_vector(7 downto 0);
         ICR_Out  : out std_logic;
         Rx       : out std_logic;
         data_out : out std_logic_vector(7 downto 0);
         port2_io : inout std_logic_vector(4 downto 0);        
         port1_io : inout std_logic_vector(7 downto 0) 
       );
end;

architecture ioport_arch of ioport is
signal port2_data : std_logic_vector(4 downto 0);
signal port2_ddr  : std_logic_vector(4 downto 0);
signal port1_data : std_logic_vector(7 downto 0);
signal port1_ddr  : std_logic_vector(7 downto 0);

-- Constant
constant PDDR1    : std_logic_vector(1 downto 0) := "00";
constant PDDR2    : std_logic_vector(1 downto 0) := "01";
constant PDATA1   : std_logic_vector(1 downto 0) := "10";
constant PDATA2   : std_logic_vector(1 downto 0) := "11";

constant BIT0     : integer :=0;
constant BIT1     : integer :=1;
constant BIT2     : integer :=2;
constant BIT3     : integer :=3;
constant BIT4     : integer :=4;
constant BIT5     : integer :=5;
constant BIT6     : integer :=6;
constant BIT7     : integer :=7;

begin
----------------------------------------------------------------------------
--                                                                        --
--                             Read I/O ports                             --
--                                                                        --
-- Read the DDRA and DDRB direction ports and the PORTA/B data            --
-- registers                                                              --
----------------------------------------------------------------------------
process(addr, cs, rw, EnRxIn, data_in, port1_data, port2_data, port1_ddr, 
        port2_ddr, port1_io, port2_io, EnTxOut)
begin
  -- Port Read
  if (cs=ACTIF and rw=ACTIF) then
    -- Read port1 ddr
    case Addr is
      when PDDR1 =>  
        data_out <= port1_ddr;
      
      -- Read port2 ddr
      when PDDR2 =>  
        data_out(7 downto 5) <= (others=>'1'); 
        data_out(2 downto 0) <= port2_ddr(2 downto 0);
      
        -- Force BIT4 as output if EnTxOut is ACTIVE
        if (EnTxOut=ACTIF) then
          data_out(BIT4) <= ACTIF;
        -- Read the direction port
        else
          data_out(BIT4) <= port2_ddr(BIT4);
        end if;
  
        -- Force BIT3 as input if EnRxIn is ACTIVE
        if (EnRxIn=ACTIF) then
          data_out(BIT3) <= ACTIF;
        -- Read the direction port
        else
          data_out(BIT3) <= port2_ddr(BIT3);
        end if;
      
      -- Read port1 data
      when PDATA1 =>  
        for count in 0 to 7 loop
          -- When port(x) is configured as an output,
          -- its value is returned.
          -- When port(x) is configured as an input, the
          -- PORT1 data is returned directly.
          if (port1_ddr(count)=ACTIF) then
            data_out(count) <= port1_data(count);
          -- Port(x) configured as input
          else
            data_out(count) <= port1_io(count);
          end if;
        end loop;
      
      -- Read port2 data
      when others =>
        data_out(7 downto 5) <= (others=>'1');
      
        -- The UART receive flag is disabled, the port
        -- is read normally
        if (EnRxIn=INACTIF) then 
          if (port2_ddr(BIT3)=ACTIF) then
            data_out(BIT3) <= port2_data(BIT3);
          --
          else
            data_out(BIT3) <= port2_io(BIT3);
          end if;
        -- Receive flag enabled, '1' is returned by default.
        else
          -- Bit 3 is ACTIVE by default
          data_out(BIT3) <= ACTIF;
        end if;
      
        if (port2_ddr(BIT4)=ACTIF) then
          data_out(BIT4) <= port2_data(BIT4);
        --
        else
          data_out(BIT4) <= port2_io(BIT4);
        end if;

        -- When port(x) is configured as an output,
        -- its value is returned.
        -- When port(x) is configured as an input, the
        -- PORT1 data is returned directly.
        for count in 0 to 2 loop
          if (port2_ddr(count)=ACTIF) then
            data_out(count) <= port2_data(count);
          --
          else
            data_out(count) <= port2_io(count);
          end if;
        end loop;
    end case;
  -- Out of range
  else
    data_out <= (others=>'0');
  end if;
end process;

-----------------------------------------------------------
--                                                       --
--                    Write I/O ports                    --
--                                                       --
-----------------------------------------------------------
process(clk, addr, cs, rw, EnRxIn, EnTxOut, data_in,
        port1_data, port2_data, port1_ddr, port2_ddr)
begin
  -- Rising edge
  if rising_edge(clk) then
    -- Port write
    if (cs=ACTIF and rw=INACTIF) then
      case Addr is
        -- write port1 ddr
        when PDDR1 =>
          port1_ddr <= data_in;
        
        -- write port2 ddr
        when PDDR2 =>
          -- Force BIT4 as output if EnTxOut is ACTIVE
          if (EnTxOut=ACTIF) then
            port2_ddr(BIT4) <= ACTIF;
          --
          else
            port2_ddr(BIT4) <= data_in(BIT4);
          end if;
          
          -- Force BIT3 as input if EnRxIn is ACTIVE
          if (EnRxIn= ACTIF) then
            port2_ddr(BIT3) <= INACTIF;
          --
          else
            port2_ddr(BIT3) <= data_in(BIT3);
          end if;
        
          port2_ddr(2 downto 0) <= data_in(2 downto 0);
        
        -- write port1 data
        when PDATA1 =>
          port1_data <= data_in;
        
        -- write port2 data
        when others =>
          port2_data <= data_in(4 downto 0);
      end case;  
	end if;
  end if;
end process;


------------------------------
-- direction control port1 --
-----------------------------
process(port1_data, port1_ddr)
begin
  -- direction control port1
  for count in 0 to 7 loop
    if (port1_ddr(count)=ACTIF) then
      port1_io(count) <= port1_data(count);
    --  
    else
      port1_io(count) <= 'Z';
    end if;
  end loop;
end process; 


-- direction control port2
port2_io(BIT0) <= port2_data(BIT0) when (port2_ddr(BIT0) = ACTIF) else 
                  'Z';
port2_io(BIT1) <= port2_data(BIT1) when (port2_ddr(BIT1) = ACTIF) else 
                  'Z';
--port2_io(BIT2) <= port2_data(BIT2) when (port2_ddr(BIT2) = ACTIF) else 'Z';
port2_io(BIT2) <= OCF_In when (port2_ddr(BIT2) = ACTIF) else 
                  'Z';

-- Bit 3 of port2 is driven to '0' when the UART receive enable flag
-- is set (EnRxIn)
port2_io(BIT3) <= port2_data(BIT3) when (port2_ddr(BIT3)=ACTIF and EnRxIn=INACTIF) else 
                  'Z';

-- Bit 4 of port2 is driven to '1' when the UART transmit enable flag
-- is set (EnTxOut)
port2_io(BIT4) <= Tx               when (EnTxOut=ACTIF) else 
                  port2_data(BIT4) when (port2_ddr(BIT4)=ACTIF) else 
                  -- High impedance
                  'Z';
                  
-- ICR_Out output management
-- The PORTB bit 0 input is routed to ICR_Out
ICR_Out <= port2_io(BIT0) when (port2_ddr(BIT0) = INACTIF) else 
           INACTIF;
           
-- Rx signal management when the EnRxIn flag is set
Rx <= port2_io(BIT3) when (EnRxIn=ACTIF) else 
      ACTIF;

end ioport_arch;
	
