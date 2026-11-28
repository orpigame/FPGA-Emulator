----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date:    14:20:42 04/06/2025 
-- Design Name: 
-- Module Name:    PIA_MC6821 - Behavioral 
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
-- Memory Map
--
-- IO + $00 - Port A Data & Direction register
-- IO + $01 - Port A Control register
-- IO + $02 - Port B Data & Direction Register
-- IO + $03 - Port B Control Register
--
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use work.define.all; 

entity PIA_MC6821 is
	port ( clk       : in    std_logic;
           rst       : in    std_logic;
           cs        : in    std_logic;
           rw        : in    std_logic;
           RS0       : in    std_logic; 
           RS1       : in    std_logic; 
	       CA1       : in    std_logic;
	       CB1       : in    std_logic;
           Qin       : in    std_logic_vector(7 downto 0);
 	       IRQA      : out   std_logic;
	       IRQB      : out   std_logic;
	       CA2_OE    : out   std_logic; -- Output CA2 when high bit state
	       CB2_OE    : out   std_logic; -- Output CB2 when high bit state
	       CA2       : inout std_logic;
	       CB2       : inout std_logic;
	       PA_OE     : out   std_logic_vector(7 downto 0); -- Output PAx when high bit state
	       PB_OE     : out   std_logic_vector(7 downto 0); -- Output PBx when high bit state
	       QOut      : out   std_logic_vector(7 downto 0);
	       PA        : inout std_logic_vector(7 downto 0);
	       PB        : inout std_logic_vector(7 downto 0)
	     );
	    
end PIA_MC6821;

architecture Behavioral of PIA_MC6821 is

signal IRQA_CA1        : std_logic;
signal IRQA_CA2        : std_logic;
signal IRQB_CB1        : std_logic;
signal IRQB_CB2        : std_logic;
signal CA2_Out         : std_logic;  -- CA2 Strobe output
signal CB2_Out         : std_logic;  -- CB2 Strobe output

signal IRQA_CA1_Occurs : std_logic;
signal IRQA_CA2_Occurs : std_logic;
signal IRQB_CB1_Occurs : std_logic;
signal IRQB_CB2_Occurs : std_logic;

signal Porta_ReadA     : std_logic;
signal Porta_ReadB     : std_logic;
signal Portb_Write     : std_logic;

signal Sr_CA1          : std_logic_vector(1 downto 0); 
signal Sr_CA2          : std_logic_vector(1 downto 0);
signal Sr_CB1          : std_logic_vector(1 downto 0);
signal Sr_CB2          : std_logic_vector(1 downto 0);

signal porta_ddr       : std_logic_vector(7 downto 0);
signal porta_data      : std_logic_vector(7 downto 0);
signal porta_ctrl      : std_logic_vector(7 downto 0);

signal portb_ddr       : std_logic_vector(7 downto 0);
signal portb_data      : std_logic_vector(7 downto 0);
signal portb_ctrl      : std_logic_vector(7 downto 0);

-- alias
-- Control register port A
alias CA1_0            : std_logic is porta_ctrl(0);
alias CA1_1            : std_logic is porta_ctrl(1);
alias DDRA             : std_logic is porta_ctrl(2);
alias CA2_0            : std_logic is porta_ctrl(3);
alias CA2_1            : std_logic is porta_ctrl(4);
alias CA2_2            : std_logic is porta_ctrl(5);
alias IRQA2            : std_logic is porta_ctrl(6);
alias IRQA1            : std_logic is porta_ctrl(7);

-- Control register port B
alias CB1_0            : std_logic is portb_ctrl(0);
alias CB1_1            : std_logic is portb_ctrl(1);
alias DDRB             : std_logic is portb_ctrl(2);
alias CB2_0            : std_logic is portb_ctrl(3);
alias CB2_1            : std_logic is portb_ctrl(4);
alias CB2_2            : std_logic is portb_ctrl(5);
alias IRQB2            : std_logic is portb_ctrl(6);
alias IRQB1            : std_logic is portb_ctrl(7);

begin

----------------------------------------------------------------
--                                                            --
--              Write Register control and I/O                --         
--                                                            --
--                                                            --
----------------------------------------------------------------
process(Rst, clk, cs, rw)
begin
  if(Rst=ACTIF) then
    Portb_Write <= INACTIF;
    porta_ctrl  <= (others=>'0');
    portb_ctrl  <= (others=>'0');
    porta_data  <= (others=>'0');
    portb_data  <= (others=>'0');
    porta_ddr   <= (others=>'0');
    portb_ddr   <= (others=>'0');
  -- 
  elsif rising_edge(Clk) then
    -- Cs goes high and Rw goes low
    if(Cs=ACTIF and Rw=INACTIF) then
      -- Data Direction Reg. A (DDRA)/Data Register A (DRA)
      if(RS0=INACTIF and RS1=INACTIF) then
        Portb_Write <= INACTIF;
        -- DDRA selection  
        -- 0: DDRA is chosen
        if(DDRA=INACTIF) then
          porta_ddr  <= Qin;
        -- 1: DRA is chosen
        else
          porta_data <= Qin;
        end if;
      
      -- Control Register A (CRA)
      elsif(RS0=ACTIF and RS1=INACTIF) then
        Portb_Write <= INACTIF;
        porta_ctrl(5 downto 0) <= Qin(5 downto 0);
          
      -- Data Direction Reg. B (DDRB)/Data Register B (DRB)
      elsif(RS0=INACTIF and RS1=ACTIF) then
        -- DDRB selection  
        -- 0: DDRB is chosen
        if(DDRB=INACTIF) then
          Portb_Write <= ACTIF;
          portb_ddr   <= Qin;
        -- 1: DRB is chosen
        else
          Portb_Write <= INACTIF;
          portb_data  <= Qin;
        end if;
          
      -- Control Register B (CRB)
      else
        Portb_Write <= INACTIF;
        portb_ctrl(5 downto 0) <= Qin(5 downto 0);
      end if;
    --
    else
      Portb_Write <= INACTIF;
    end if;
  end if;
end process;

----------------------------------------------------------------
--                                                            --
--                 Read Register control and I/O              --         
--                                                            --
--                                                            --
----------------------------------------------------------------
process(Rst, cs, rw, RS0,RS1, porta_ctrl, porta_ddr, porta_data,
        portb_ctrl, portb_ddr, portb_data, IRQA_CA1, IRQA_CA2,
        IRQB_CB1, IRQB_CB2, Porta_ReadA, Porta_ReadB, PA, PB)
begin
  if(Rst=ACTIF) then
    Porta_ReadA <= INACTIF;
    Porta_ReadB <= INACTIF;
    QOut        <= (others=>'0');
    
   -- Cs goes high and Rw goes high
  elsif(Cs=ACTIF and rw=ACTIF) then
    -- Data Direction Reg. A (DDRA)/Data Register A (DRA)
    if(RS0=INACTIF and RS1=INACTIF) then
      Porta_ReadB <=INACTIF;    
      -- DDRA selection  
      -- 0: DDRA is chosen
      if(DDRA=INACTIF) then
        Porta_ReadA <= INACTIF;
         QOut       <= porta_ddr;
      -- 1: DRA is chosen
      else
        Porta_ReadA <= ACTIF;
        QOut        <= PA;
      end if;
     
    -- Control Register A (CRA)
    elsif(RS0=ACTIF and RS1=INACTIF) then
      Porta_ReadA <= INACTIF;
      Porta_ReadB <= INACTIF;
      QOut        <= IRQA_CA1&IRQA_CA2&porta_ctrl(5 downto 0);
          
    -- Data Direction Reg. B (DDRB)/Data Register B (DRB)
    elsif(RS0=INACTIF and RS1=ACTIF) then
      Porta_ReadA <= INACTIF;
      -- DDRB selection  
      -- 0: DDRB is chosen
      if(DDRB=INACTIF) then
        Porta_ReadB <= INACTIF;
        QOut        <= portb_ddr;
      -- 1: DRB is chosen
      else
        -- Reset Rst_IRQx flag 
        Porta_ReadB <=ACTIF;
        QOut        <= PB;
      end if;
     
    -- Control Register B (CRB)
    else
      Porta_ReadA <= INACTIF;
      Porta_ReadB <= INACTIF;
      QOut       <= IRQB_CB1&IRQB_CB2&portB_ctrl(5 downto 0);
    end if;
  --
  else
    Porta_ReadA <= INACTIF;
    Porta_ReadB <= INACTIF;
    QOut       <= x"FF";
  end if;
end process;

-------------------------------------------
--                                       --
--           IRQA detection              --         
--                                       --
-- CA Rising_Edge or Falling_Edge        --
--                                       --
-------------------------------------------
process(Rst, Porta_ReadA, clk)
begin
  if(Rst=ACTIF) then
    IRQA_CA1  <= INACTIF;
    IRQA_CA2  <= INACTIF;
    Sr_CA1    <= (others=>'0');    
    Sr_CA2    <= (others=>'0');      
  -- 
  elsif rising_edge(Clk) then
    -- Synchronous reset
    if(Porta_ReadA=ACTIF) then
      IRQA_CA1 <= INACTIF;
      IRQA_CA2 <= INACTIF;
    --
    else
      -- Shift register  
      Sr_CA1 <= Sr_CA1(0)&CA1;
      Sr_CA2 <= Sr_CA2(0)&CA2;
    
      -- Lock IRQA_CA1 if IRQA1 enabled bit0 control register.
      -- To accept the interrupt the IRQA_CA1 must be reset by dummy read control register A
      if(IRQA_CA1_Occurs=ACTIF and CA1_0=ACTIF and IRQA_CA1=INACTIF) then
        IRQA_CA1  <= ACTIF;
      end if;

      -- Lock IRQA_CA2 if IRQA2 enabled bit3 and bit5 control register  
      -- To accept the interrupt the IRQA_CA2 must be reset by dummy read control register A 
      if(IRQA_CA2_Occurs=INACTIF and CA2_0=ACTIF and CA2_2=INACTIF and IRQA_CA2=INACTIF) then
        IRQA_CA2  <= ACTIF;
      end if;
    end if;
  end if;
end process;

-------------------------------------------
--                                       --
--           IRQB detection              --         
--                                       --
-- CA Rising_Edge or Falling_Edge        --
--                                       --
-------------------------------------------
process(Rst, Porta_ReadB, clk)
begin
  if(Rst=ACTIF) then
    IRQB_CB1  <= INACTIF;
    IRQB_CB2  <= INACTIF;
    Sr_CB1    <= (others=>'0');    
    Sr_CB2    <= (others=>'0');      
  -- 
  elsif rising_edge(Clk) then
    -- Synchronous reset
    if(Porta_ReadB=ACTIF) then
      IRQB_CB1 <= INACTIF;
      IRQB_CB2 <= INACTIF;
    --
    else
      -- Shift register  
      Sr_CB1 <= Sr_CB1(0)&CB1;
      Sr_CB2 <= Sr_CB2(0)&CB2;
    
      -- Lock IRQB_CB1 if IRQB1 enabled bit0 control register
      -- To accept the interrupt the IRQB_CB1 must be reset by dummy read control register B
      if(IRQB_CB1_Occurs=ACTIF and CB1_0=ACTIF and IRQB_CB1=INACTIF) then
        IRQB_CB1  <= ACTIF;
      end if;

      -- Lock IRQB_CB2 if IRQB2 enabled bit3 and bit5 control register 
      -- To accept the interrupt the IRQB_CB2 must be reset by dummy read control register B   
      if(IRQB_CB2_Occurs=ACTIF and CB2_0=ACTIF and CB2_2=INACTIF and IRQB_CB2=INACTIF) then
        IRQB_CB2  <= ACTIF;
      end if;
    end if;
  end if;
end process;

----------------------------------------------
--                                          --
--      CA2 output control                  --
--                                          --
----------------------------------------------
process(Rst, clk, Porta_ReadA, IRQA_CA1_Occurs)
begin
  if(Rst=ACTIF) then
    CA2_Out <= INACTIF;
  --
  elsif Falling_edge(Clk) then
    -- Check Porta_ReadA flag
    -- CA2_Out reset
    if(Porta_ReadA=ACTIF) then
      CA2_Out <= INACTIF;
    -- Pulse mode
     elsif(CA2_0=ACTIF) then
      CA2_Out <= ACTIF;
    -- Strobe mode
    elsif(IRQA_CA1_Occurs=ACTIF) then
      CA2_Out <= ACTIF;
    --
    else
      CA2_Out <= CA2_Out;
    end if;
  end if;
end process;

----------------------------------------------
--                                          --
--      CB2 output control                  --
--                                          --
----------------------------------------------
process(Rst, clk, Portb_Write, IRQB_CB1_Occurs)
begin
  if(Rst=ACTIF) then
    CB2_Out <= INACTIF;
  --
  elsif rising_edge(Clk) then
    -- Check Portb_Write flag
    if(Portb_Write=ACTIF) then
      CB2_Out <= INACTIF;
    -- Pulse mode
     elsif(CB2_0=ACTIF) then
      CB2_Out <= ACTIF;
    -- Strobe mode
    elsif(IRQB_CB1_Occurs=ACTIF) then
      CB2_Out <= ACTIF;
    --
    else
      CB2_Out <= CB2_Out;
    end if;
  end if;
end process;

-- Edge CA1 detection
IRQA_CA1_Occurs <= ACTIF when(Sr_CA1="01" and CA1_1=ACTIF) else   -- Rising edge
                   ACTIF when(Sr_CA1="10" and CA1_1=INACTIF) else -- Falling edge
                   INACTIF;
                   
-- Edge CA2 detection
IRQA_CA2_Occurs <= ACTIF when(Sr_CA2="01" and CA2_1=ACTIF) else   -- Rising edge
                   ACTIF when(Sr_CA2="10" and CA2_1=INACTIF) else -- Falling edge
                   INACTIF;
                   
-- Edge CB1 detection
IRQB_CB1_Occurs <= ACTIF when(Sr_CB1="01" and CB1_1=ACTIF) else   -- Rising edge
                   ACTIF when(Sr_CB1="10" and CB1_1=INACTIF) else -- Falling edge
                   INACTIF;
                   
-- Edge CB2 detection
IRQB_CB2_Occurs <= ACTIF when(Sr_CB2="01" and CB2_1=ACTIF) else   -- Rising edge
                   ACTIF when(Sr_CB2="10" and CB2_1=INACTIF) else -- Falling edge
                   INACTIF;
    
-- IRQ management
IRQA <= not(IRQA_CA1) and not(IRQA_CA2);
IRQB <= not(IRQB_CB1) and not(IRQB_CB2);

-- CA2/CB2 direction
CA2 <= CA2_0   when(CA2_2=ACTIF and CA2_1=ACTIF) else -- Set/Reset OUTPUT CA2 
       CA2_Out when(CA2_2=ACTIF and CA2_1=INACTIF) else -- Strobe OUTPUT CA2 
       'Z';
       
CB2 <= CB2_0   when(CB2_2=ACTIF and CB2_1=ACTIF) else -- Set/Reset OUTPUT CB2
       CB2_Out when(CB2_2=ACTIF and CB2_1=INACTIF) else -- Strobe OUTPUT CB2  
       'Z';
 
-- CA2 direction IO      
CA2_OE <= CA2_2;

-- CB2 direction IO      
CB2_OE <= CB2_2;

-- PA0 direction output IO     
PA_OE  <= porta_ddr;

-- PB0 direction output IO     
PB_OE  <= portb_ddr;

---------------------------------
--                             --
-- PORT A I/O direction        --
--                             --
---------------------------------
process (porta_data, porta_ddr )
variable count : integer;
begin
  for count in 0 to 7 loop
    if(porta_ddr(count)=ACTIF) then
      PA(count) <= porta_data(count);
    --
    else
      PA(count) <= 'Z';
    end if;
  end loop;
end process;

---------------------------------
--                             --
-- PORT B I/O direction        --
--                             --
---------------------------------
process (portb_data, portb_ddr )
variable count : integer;
begin
  for count in 0 to 7 loop
    if(portb_ddr(count)=ACTIF) then
      PB(count) <= portb_data(count);
    --
    else
      PB(count) <= 'Z';
    end if;
  end loop;
end process;

end Behavioral;
	
