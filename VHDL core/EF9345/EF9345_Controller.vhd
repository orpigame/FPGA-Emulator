----------------------------------------------------------------------------------
-- Author: Denis Laurens 
-- 
-- Create Date:    14:49:30 01/07/2026 
-- Design Name: 
-- Module Name:    EF9345_Controller - Behavioral 
-- Project Name: 
-- Target Devices: XC7A35T
-- Tool versions: 
-- Description: 
--
-- Dependencies: EF9345_Defines.vhd 
--
-- Revision: 
-- Revision 1.00 - File Created
-- Input frequency:
-- The module's operating frequency is 130 MHz.
--
-- Display:
-- The supported video format is XGA mode, providing a screen resolution of 1024x768 at 60 Hz.
-- The pixel frequency is 65 MHz, with a line frequency of 48.36 kHz and a VBLANK rate of 60 Hz.
-- These video specifications are what necessitated such a high input frequency of 130 MHz.
-- This video resolution was chosen based on the display modes supported by the EF9345.
-- Two modes are available: the first is a 40x25 character mode (corresponding to 320x250 pixels),
-- and the second is an 80x25 character mode (corresponding to 480x250 pixels).
-- The pixel ratio between the two is 3/2; in 40-character mode, a character is encoded using 8 bits,
-- whereas in 80-character mode, it is encoded using 6 bits.
-- To ensure consistency between the two modes, a character is encoded using 24 bits (3x8) for the 40-character mode,
-- and 12 bits (2x6) for the 80-character mode.
-- This results in a resolution of 960 pixels (3x320) for the 40-character mode, and 960 pixels (80x12) for the 80-character mode.
-- To maintain a uniform size, each character is displayed across 30 lines (3x10 lines),
-- resulting in a vertical resolution of 750 pixels. --
-- VRAM
-- The addressable area is 8 KB, compared to 16 KB in the actual circuit.
-- Two 4 KB dual-port RAM modules are used to simultaneously handle display (via continuous reading of three RAM banks) and updates (via read/write commands).
-- With this type of architecture, sharing the VRAM presents no issues.
--
-- The emulated routines are as follows:
-- IND, command processing
-- VSM, VBLANK masking
-- VRM, where bit 2 of status register S2 is determined by the VBLANK signal
-- CLF, 24-bit page fill using values pointed to by registers R1, R2, and R3
-- CLG, 16-bit page fill using values pointed to by registers R1, R2, and R3
-- KRF, 24-bit and 16-bit, display or read a character in 40-column mode
-- KRL, 12-bit, display or read a character in 80-column mode
-- OCT, write or read a byte in private memory
-- MVB, single-pass copy from one buffer to another
-- MVD, double-pass copy from one buffer to another
-- MVT, triple-pass copy from one buffer to another
-- INY, increment Y
-- NOP, no operation
----------------------------------------------------------------------------------
library IEEE;
use ieee.std_logic_1164.all;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.EF9345_Defines.all;

entity EF9345_Controller is
    Port ( Clk           : in  STD_LOGIC;                       -- 130Mhz main clock
           DS            : in  STD_LOGIC;                       -- Data Strobe, ACTIVE high
           AS            : in  STD_LOGIC;                       -- Address Strobe, ACTIVE on the falling edge
           CS_n          : in  STD_LOGIC;                       -- Chip Select, ACTIVE low
           RW            : in  STD_LOGIC;                       -- Read/Write
           Data_In       : in  STD_LOGIC_VECTOR(7 downto 0);    -- Input data bus
           QInDisplay    : in  STD_LOGIC_VECTOR(63 downto 0);   -- VRAM data for display
           QInMCUVRAM    : in  STD_LOGIC_VECTOR(63 downto 0);   -- VRAM data for refresh
           h_sync_n      : out STD_LOGIC;                       -- Horizontal synchronization signal
           v_sync_n      : out STD_LOGIC;                       -- Vertical synchronization signal
           red           : out STD_LOGIC;                       -- RED signal
           green         : out STD_LOGIC;                       -- GREEN signal
           blue          : out STD_LOGIC;                       -- BLUE signal
           EnableLine    : out STD_LOGIC;                       -- 26th line enable
           Overlay       : out STD_LOGIC;                       -- Video overlay
           HP            : out STD_LOGIC; 
           VRAMWe        : out STD_LOGIC_VECTOR(7 downto 0);   -- Memory write
           Data_Out      : out STD_LOGIC_VECTOR(7 downto 0);   -- Output data bus
           VRAM_Ad_MCU   : out STD_LOGIC_VECTOR(9 downto 0);   -- VRAM write address
           VRAM_Ad_DISP  : out STD_LOGIC_VECTOR(9 downto 0);   -- VRAM read address
           QOutMCUVRAM   : out STD_LOGIC_VECTOR(63 downto 0)); -- VRAM data for refresh

end EF9345_Controller;

architecture Behavioral of EF9345_Controller is

------------- FSM DECLARATION --------------------------
-- Command processing state machine
type MAE_LIST is (STEP0, STEP1, STEP2, STEP3, STEP4, STEP5, INCR6R7, INCR5, INCR7, KRLINCR7, EXIT_CMD);
signal MAE        : MAE_LIST; 

------------ SIGNAL DECLARATIONS ------------------------

-- Clock divided
signal ClkDiv2_0  : std_logic:='1';
signal ClkDiv2_1  : std_logic:='1';
signal ClkDiv2_2  : std_logic:='1';
signal ClkDiv2_3  : std_logic_vector(1 downto 0):="11";

-- Counter for the 40-column and 80-column modes
signal CntPulse40 : integer range 0 to 5 :=0;
signal CntPulse80 : integer range 0 to 3 :=0;

-- Column counter start signal
signal StartCntPulse: std_logic :=INACTIF;

-- Horizontal video enable signal
signal h_Video_On : std_logic;
-- Vertical video enable signal
signal v_Video_On : std_logic;

-- Horizontal counter
signal h_Count        : integer range 0 to h_Count_Max := h_Count_Max;
-- Vertical counter
signal v_CountReached : std_logic;
signal v_Count        : integer range 0 to v_Count_Max := v_Count_Max;
signal v_Count_i      : integer range 0 to v_Count_Max := v_Count_Max;

-- Stop of the display routines
signal StopCurrentLine40 : std_logic :=INACTIF; -- Stop for the 40-column mode
signal StopCurrentLine80 : std_logic :=INACTIF; -- Stop for the 80-column mode

-- Display enable signals
signal UpdatePixel      : std_logic :=INACTIF; -- Line pixel update
signal LimitDisplay     : std_logic :=INACTIF; -- Display valid window
signal StartDisplay     : std_logic :=INACTIF; -- Display start
signal Border           : std_logic :=INACTIF; -- Window border
signal STATE            : integer range 0 to 3 :=0; -- FSM for the first character initialization

-- Character definition signals
signal R3            : std_logic_vector(7 downto 0) :=x"00"; -- Signal pointing to the character color
signal CurrentR2     : std_logic_vector(7 downto 0) :=x"00"; -- Current R2 data
signal CurrentR3     : std_logic_vector(7 downto 0) :=x"00"; -- Current R3 data
signal QR1           : std_logic_vector(7 downto 0) :=x"00"; -- VRAM output data
signal QR2           : std_logic_vector(7 downto 0) :=x"00"; -- VRAM output data
signal QR3           : std_logic_vector(7 downto 0) :=x"00"; -- VRAM output data
signal LatchR1       : std_logic_vector(7 downto 0) :=x"00"; -- Latched R1 data
signal LatchR2       : std_logic_vector(7 downto 0) :=x"00"; -- Latched R2 data
signal LatchR3       : std_logic_vector(7 downto 0) :=x"00"; -- Latched R3 data
signal LatchQuser    : std_logic_vector(7 downto 0) :=x"00"; -- Latched user data

signal PtrBQ                : integer range 0 to 11;

-- Character double-width and double-height signal
signal UserEnableTypeTabFlg : std_logic :=INACTIF; -- Copy flag for the current UserEnableTypeTab value
signal EnableTypeTabFlg     : std_logic :=INACTIF; -- Copy flag for the current EnableTypeTab value
signal ModeTypeTab          : std_logic_vector(39 downto 0) :=ZeroValueFlgTab; -- Array of doubling modes: height or height+width
signal EnableTypeTab        : std_logic_vector(39 downto 0) :=ZeroValueFlgTab; -- Mode enable array
signal UserEnableTypeTab    : std_logic_vector(39 downto 0) :=ZeroValueFlgTab; -- Bichrome/quadrichrome mode enable array
signal CntCaracters         : integer range 0 to 39 :=0; -- Character counter
signal CntCaracters_A       : integer range 0 to 39 :=0; -- Character counter
signal CntCaracters_B       : integer range 0 to 39 :=0; -- Character counter
signal TabCntCntCaracters   : integer range 0 to 39 :=0; -- Character counter for double-height/width management

-- Current line counter, 40-column and 80-column modes.
signal LineCounter        : std_logic_vector(3 downto 0) :=x"0"; -- Current line counter

-- 40-column mode line counter for character double-height management.
signal LineCounterDH         : std_logic_vector(3 downto 0) :=x"0";     -- Character double-height line counter, register R2
signal LineCounterDblMAT     : std_logic_vector(3 downto 0) :=x"0";     -- Line counter for double-height-doubled characters, register MAT
signal USerLineCounter       : std_logic_vector(5 downto 0) :="000000"; -- Current line counter for user-defined characters
signal USerLineCounterDH     : std_logic_vector(5 downto 0) :="000000"; -- Character double-height line counter, register R2, for user-defined characters
signal USerLineCounterDblMAT : std_logic_vector(5 downto 0) :="000000"; -- Line counter for double-height-doubled characters, register MAT, for user-defined characters
signal UserLowLineCounter    : std_logic_vector(5 downto 0) :="000000"; -- Line counter for low-resolution quadrichrome characters

-- 80-column mode line counter for character double-height management.
signal LineCounterDH80   : std_logic_vector(3 downto 0) :=x"0"; -- Double-height line counter via the MAT register
signal UserLine80        : std_logic_vector(3 downto 0) :=x"0"; -- Line counter for user-defined characters

signal CurrentLine : std_logic_vector(4 downto 0) :="00000"; -- Points to the current line
signal PixelCnt    : integer range 0 to 7 :=7; -- Current pixel counter
signal RVBPixel    : integer range 0 to 7 :=7; -- Pixel counter for RGB indexing

-- Line doubling signal
signal DblLine : integer range 0 to 2 :=0;

-- Internal address redirection signal
signal Int_DISP_VRAMAddr : std_logic_vector(9 downto 0) :=ZeroValue;
signal DISP_VRAMAddr     : std_logic_vector(9 downto 0) :=ZeroValue;

-- Registers
signal R0Register    : std_logic_vector(7 downto 0) :=x"00";
signal R1Register    : std_logic_vector(7 downto 0) :=x"00";
signal R2Register    : std_logic_vector(7 downto 0) :=x"00";
signal R3Register    : std_logic_vector(7 downto 0) :=x"00";
signal R4Register    : std_logic_vector(7 downto 0) :=x"00";
signal R5Register    : std_logic_vector(7 downto 0) :=x"00";
signal R6Register    : std_logic_vector(7 downto 0) :=x"00";
signal R7Register    : std_logic_vector(7 downto 0) :=x"00";
signal StatuRegister : std_logic_vector(7 downto 0) :=x"00";

signal TGSRegister   : std_logic_vector(7 downto 0) :=x"00"; -- 0 at power-up: 625 lines, 24 bulk rows
signal MATRegister   : std_logic_vector(7 downto 0);
-- Display copy of MAT: takes a new MAT value only once it has been stable for
-- MAT_STABLE_CYCLES (see the MAT display filter process).
constant MAT_STABLE_CYCLES : integer := 8191;      -- 8192 Clk periods = 63 us (3 XGA lines)
signal MATDisplay    : std_logic_vector(7 downto 0);
signal MATLast       : std_logic_vector(7 downto 0);
signal MATStable     : integer range 0 to MAT_STABLE_CYCLES := 0;
signal PATRegister   : std_logic_vector(7 downto 0);
signal DORRegister   : std_logic_vector(7 downto 0);  
signal RORRegister   : std_logic_vector(7 downto 0);   

-- VRAM read pointer from registers R6 and R7
signal X             : std_logic_vector(5 downto 0);
signal Y             : std_logic_vector(4 downto 0);
signal MainPointer   : std_logic_vector(10 downto 0);

-- VRAM read pointer from registers R4 and R5
signal Xp               : std_logic_vector(5 downto 0);
signal Yp               : std_logic_vector(4 downto 0);
signal AuxiliaryPointer : std_logic_vector(10 downto 0);

-- Current pointer
signal CurrentPointer : std_logic :=INACTIF;
signal BlockPointer   : std_logic_vector(3 downto 0):="0000";

-- Command execution flag
signal ExecCommand    : std_logic :=INACTIF;
signal CmdExecEnabled : std_logic :=INACTIF;
signal CmdExec        : std_logic :=INACTIF;
signal CurrentCommand : std_logic_vector(7 downto 0) :=x"00";

-- Copy command recognition flag
signal MOVE_BUFFER : std_logic;

-- VSYNC read flag
signal VsyncRd     : std_logic;

-- MCU VRAM read/write signal
signal RW_VRAM : std_logic_vector(2 downto 0) :="000";  

-- VRAM refresh/update signal
signal UpdateVRAM    : std_logic :=INACTIF;
signal RowLine       : integer range 0 to 29 := 0; -- XGA line within the displayed row (30 lines = 10 TV lines)
signal CmdSuspend    : std_logic;                  -- Row boundary window (row buffer fetch, last/first TV line)
signal BusyHold      : std_logic := '0';           -- Busy held at 1 for the uP until the end of the window
signal UpdateVRAM_i  : std_logic :=INACTIF; 

-- VRAM data signals
signal SaveMCUData1  : std_logic_vector(7 downto 0);
signal SaveMCUData2  : std_logic_vector(7 downto 0);
signal SaveMCUData3  : std_logic_vector(7 downto 0);

signal UserCaracter : std_logic_vector(7 downto 0);

signal ReadMCUData1 : std_logic_vector(7 downto 0);
signal ReadMCUData2 : std_logic_vector(7 downto 0);
signal ReadMCUData3 : std_logic_vector(7 downto 0);

-- Signals for the CLEAR PAGE commands
signal R1ClearCmd : std_logic_vector(7 downto 0);
signal R2ClearCmd : std_logic_vector(7 downto 0);
signal R3ClearCmd : std_logic_vector(7 downto 0);

-- Enable signal for the Ub, Lb and S flags of the PAT register
signal FlagUbLb   : std_logic :=INACTIF;
signal FlagS      : std_logic :=INACTIF;


-- Line selection signal for character double-height/width
signal DblHeight  : std_logic :=INACTIF; -- Double-height signal, bit 1 of register R2
signal DblWidth   : std_logic :=INACTIF; -- Double width active
signal EnDblWidth : std_logic :=INACTIF; -- DblWidth flag present
signal ToggleLine : std_logic :=INACTIF; 

signal DH : std_logic; -- Double-height flag, DH bit of the MAT register

-- Address for user-defined characters
signal UserDblHeight    : std_logic :=INACTIF; -- Double-height signal for bichrome characters
signal ReadQUser        : std_logic :=INACTIF; -- User data fetch enable
signal EnableBich       : std_logic :=INACTIF; -- Bichrome character enable
signal EnableQuad       : std_logic :=INACTIF; -- Quadrichrome character enable
signal EnableBandQ      : std_logic :=INACTIF; -- Quadrichrome character enable
signal LatchEnableQuad  : std_logic :=INACTIF; -- Quadrichrome character enable
signal LatchEnableQuad0 : std_logic :=INACTIF; -- Quadrichrome character enable

signal UserOffset       : std_logic_vector(5 downto 0) :="000000";  -- Character slice offset

-- YOR register roll-over management signals
signal InternalYOR : std_logic_vector(4 downto 0)  :="00000"; -- Internal YOR register
signal YORAddress  : std_logic_vector(10 downto 0) :="00000000000"; -- First line to display after the service line

-- User address signals
signal UserAddress    : std_logic_vector(10 downto 0):="00000000000"; -- Character address
signal UserAddressA   : std_logic_vector(4 downto 0) :="00000";  
signal UserAddressB   : std_logic_vector(10 downto 0):="00000000000";
signal UserAddressMul : std_logic_vector(10 downto 0):="00000000000";

-- MSB and LSB signals for user-defined characters, 80-column mode
signal MSBUser80      : std_logic :=INACTIF;
signal LSBUser80      : std_logic :=INACTIF; 

-- Quadrichrome mode color
signal Color0        : std_logic_vector(2 downto 0);
signal Color1        : std_logic_vector(2 downto 0);
signal Color2        : std_logic_vector(2 downto 0);
signal Color3        : std_logic_vector(2 downto 0);
signal QuadriColour0 : std_logic_vector(2 downto 0):="000";
signal QuadriColour1 : std_logic_vector(2 downto 0):="000";
signal QuadriColour2 : std_logic_vector(2 downto 0):="000";
signal QuadriColour3 : std_logic_vector(2 downto 0):="000";

-- Active color in 80-column mode
signal ActiveColour80 : std_logic_vector(2 downto 0) :="000";

-- Display mode
signal ParityRow   : std_logic :=EvenRow; -- Column parity signal, 80-column mode
signal DisplayMode : std_logic_vector(2 downto 0) :="000";

-- RGB signals
signal Qgreen : std_logic_vector(7 downto 0):=x"00";
signal Qblue  : std_logic_vector(7 downto 0):=x"00";
signal QRed   : std_logic_vector(7 downto 0):=x"00";

-- Latch of the complement signal
signal LatchComplement : std_logic :=INACTIF;

-- Signals used for the short 16-bit mode, MODE32/40 columns
signal QA : std_logic_vector(7 downto 0); -- Intermediate signal QR1
signal QB : std_logic_vector(7 downto 0); -- Intermediate signal QR2
signal QC : std_logic_vector(7 downto 0); -- Intermediate signal QR3

signal m_latchm : std_logic :=INACTIF; -- CONCEAL bit latch
signal m_latchi : std_logic :=INACTIF; -- INSERT bit latch
signal m_latchu : std_logic :=INACTIF; -- UNDERLINE bit latch

signal m_latchc0 : std_logic_vector(2 downto 0) :=BlackColour; -- Character color latch

-- Enable signals for the 16-bit to 24-bit conversion routine
signal RazLatchs         : std_logic;
signal Convert16To24bits : std_logic;

-- Management signals
signal LCS              : std_logic;
signal ASN              : std_logic;
signal fAS              : std_logic;
signal fDS              : std_logic; 
signal fRW              : std_logic;
signal fData            : std_logic;
signal RW_Register      : std_logic;
signal MCUType          : std_logic;
signal Sr_AS            : std_logic_vector(1 downto 0);
signal Sr_DS            : std_logic_vector(1 downto 0);
signal Sr_RW            : std_logic_vector(1 downto 0);
signal AddressRegister  : std_logic_vector(2 downto 0); -- Circuit address bus
signal CurrentCmd_i     : std_logic_vector(2 downto 0);
signal AD_Latched       : std_logic_vector(7 downto 0);

-- Attribute module
signal Blink            : std_logic;
signal Complement       : std_logic;
signal DisplayCursor    : std_logic;
signal Negative         : std_logic;
signal FlashReverse     : std_logic :=INACTIF; -- 80 columns: reverse attribute, used for the flash phase
signal PATBlink         : std_logic;
signal PATConceal       : std_logic;
signal OverlayIn        : std_logic;
signal QIns             : std_logic_vector (7 downto 0) := (others => '1'); -- I value of each dot of the current character
signal QROMFg           : std_logic_vector (7 downto 0); -- Foreground dots before the negative attribute (40 columns)
signal Fg80User         : std_logic_vector (7 downto 0); -- Lit blocks of an 80-column semi-graphic character
signal Insert80         : std_logic := INACTIF;          -- Insert attribute of the current 80-column character
signal WindowPixel      : std_logic;                     -- A character dot is being displayed
signal InsPixel         : std_logic;                     -- I value of the current dot
signal ForceBlack       : std_logic;                     -- RGB forced to black (boxing, inlay)
signal CursorMode       : std_logic_vector (1 downto 0);
signal Index            : std_logic_vector (3 downto 0);
signal QROM             : std_logic_vector (7 downto 0);
signal R1               : std_logic_vector (7 downto 0);
signal R2               : std_logic_vector (7 downto 0);

-- 
signal bp               : integer range 0 to 7; -- First bank of a character code
signal bp1              : integer range 0 to 7; -- Second bank: block + 1 modulo 4 in the district
signal bp2              : integer range 0 to 7; -- Third bank : block + 2 modulo 4 in the district
type t_vram_data_array is array (0 to 7) of std_logic_vector(7 downto 0);

signal VRAMInMCU_array_1 : t_vram_data_array;
signal VRAMDisplay_array : t_vram_data_array; -- The 8 banks read by the display port
signal VRAMOutMCU_array  : t_vram_data_array;


------------ ALIAS DECLARATIONS -----------------------
alias R6_Bit4_0         : std_logic_vector(4 downto 0) is R6Register(4 downto 0); -- R6 on the first 5 bits
alias R7_Bit5_0         : std_logic_vector(5 downto 0) is R7Register(5 downto 0); -- R7 on the first 6 bits
alias R4_Bit4_0         : std_logic_vector(4 downto 0) is R4Register(4 downto 0); -- R4 on the first 5 bits
alias R5_Bit5_0         : std_logic_vector(5 downto 0) is R5Register(5 downto 0); -- R5 on the first 6 bits
alias Command           : std_logic_vector(3 downto 0) is R0Register(7 downto 4); -- Main command pointer
alias INDIRECT_CMD      : std_logic_vector(2 downto 0) is R0Register(2 downto 0); -- Special command pointer
alias ROR_Int           : std_logic_vector(2 downto 0) is RORRegister(7 downto 5); -- ROR pointer for display
alias YOR               : std_logic_vector(4 downto 0) is RORRegister(4 downto 0); -- YOR pointer for display
alias ParityColumn      : std_logic is R7Register(7); -- Column selection in 80-column mode
alias ReadWrite         : std_logic is R0Register(3); -- R0 register Read/Write
alias IncPointer        : std_logic is CurrentCommand(0); -- Increment request for pointers R6/R7 or R4/R5
alias StopCondition     : std_logic is CurrentCommand(0); -- Stop condition for the MVB, MVD and MVT commands
alias CurrentCmd        : std_logic_vector(3 downto 0) is CurrentCommand(7 downto 4);
alias ReadWriteCmd      : std_logic is CurrentCommand(3); -- R0 register Read/Write
alias UserCharacter80   : std_logic is LatchR1(7); -- User-defined character in 80-column mode

-- R3 and LatchR3 signal aliases
alias CaracterColour    : std_logic_vector(2 downto 0) is R3(6 downto 4); -- Character color
alias BackGroundColour  : std_logic_vector(2 downto 0) is R3(2 downto 0); -- Background color
alias F                 : std_logic is LatchR3(3); -- Blink
alias N                 : std_logic is LatchR3(7); -- Reverse video

-- Color aliases for the quadrichrome mode
alias CBlack            : std_logic is R3(0);
alias CRed              : std_logic is R3(1);            
alias CGreen            : std_logic is R3(2);            
alias CYellow           : std_logic is R3(3);            
alias CBlue             : std_logic is R3(4);            
alias CMagenta          : std_logic is R3(5);    
alias CCyan             : std_logic is R3(6);        
alias CWhite            : std_logic is R3(7);   

-- Color aliases for the 80-column mode
alias EvenReverseColour : std_logic is LatchR3(7);
alias EvenBlink         : std_logic is LatchR3(6);  -- Even column blink
alias EvenUnderline     : std_logic is LatchR3(5);  -- Even column underline
alias EvenActiveCoulour : std_logic is LatchR3(4);            
alias OddReverseColour  : std_logic is LatchR3(3);
alias OddBlink          : std_logic is LatchR3(2);  -- Odd column blink
alias OddUnderline      : std_logic is LatchR3(1);  -- Odd column underline
alias OddActiveCoulour  : std_logic is LatchR3(0); 
   
-- CurrentR2 double width/height signal aliases
signal UpdateTabDH        : std_logic :=INACTIF; -- Height/width array update signal
alias DoubleHeight        : std_logic is CurrentR2(1); -- Height doubling
alias DoubleWidth         : std_logic is CurrentR2(3); -- Width doubling

-- QR2/LatchR2 signal aliases
alias BichDblHeight       : std_logic is QR2(1); -- Height doubling
alias UserCaracterType    : std_logic_vector(1 downto 0) is QR2(7 downto 6); -- Bichrome/quadrichrome type
alias QuadriResolution    : std_logic is LatchR2(1); -- Quadrichrome character resolution type
alias SubsetIndex         : std_logic is LatchR2(2); -- Buffer addressing index, low-resolution quadrichrome mode
alias UserBichromeType    : std_logic is LatchR2(5); -- User-defined character type G0 or G10/G11
alias LatchR2DblHeight    : std_logic is LatchR2(1);  -- Double height
alias LatchR2USerCaracter : std_logic is LatchR2(7); -- User-defined character
alias SetNumber           : std_logic_vector(2 downto 0) is LatchR2(5 downto 3); -- Block to use for the quadrichrome mode
alias UserG10G11Type      : std_logic_vector(1 downto 0) is LatchR2(5 downto 4); -- User-defined character type G10 or G11, bichrome mode

-- PAT register signal aliases
alias EnableBlinking      : std_logic is PATRegister(6); -- Blink enable
alias EnableMask          : std_logic is PATRegister(3); -- Character conceal enable
alias Lb                  : std_logic is PATRegister(2); -- Lower screen display
alias Ub                  : std_logic is PATRegister(1); -- Upper screen display
alias S                   : std_logic is PATRegister(0); -- Service line display

-- TGS register signal aliases
signal Mode80              : std_logic; -- TGSRegister(7) : Mode40/Mode80
signal Mode80_i            : std_logic; -- TGSRegister(7) : Mode40/Mode80

-- MAT register signal aliases (display side: filtered copy MATDisplay)
alias Internal_DH         : std_logic is MATDisplay(7); -- Character double-height enable
alias C                   : std_logic is MATDisplay(6); -- Cursor enable
--alias IM                : std_logic is R1Register(3); -- Margin overlay
alias CM                  : std_logic_vector(1 downto 0) is MATDisplay(5 downto 4); -- Cursor type definition
alias MarginColour        : std_logic_vector(2 downto 0) is MATDisplay(2 downto 0); -- Margin color
alias MarginInsert        : std_logic is MATDisplay(3); -- Insert value of the margin (IM)
alias InsertMode          : std_logic_vector(1 downto 0) is PATRegister(5 downto 4); -- Insert mode

-- DOR register signal aliases
alias FirstColour         : std_logic_vector(2 downto 0) is DORRegister(2 downto 0); -- 1st active color for 80-column mode characters
alias SecondColour        : std_logic_vector(2 downto 0) is DORRegister(6 downto 4); -- 2nd active color for 80-column mode characters
alias AddressUserG0       : std_logic_vector(3 downto 0) is DORRegister(3 downto 0); -- Block number for user-defined G0 characters
alias AddressUserG10      : std_logic_vector(1 downto 0) is DORRegister(5 downto 4); -- Block number for user-defined G10/G11 characters
alias Z3Q                 : std_logic is DORRegister(7); -- First block number for quadrichrome characters

-- System status signal aliases
alias Busy                : std_logic is StatuRegister(7); -- Flag Busy
alias AL                  : std_logic is StatuRegister(6); -- Flag  AL
alias LXm                 : std_logic is StatuRegister(5); -- Flag LXm
alias LXa                 : std_logic is StatuRegister(4); -- Flag LXa
alias MSBr1               : std_logic is StatuRegister(3); -- Flag MSBr1
alias Sync                : std_logic is StatuRegister(2); -- Flag Sync

-- VRAM I/O aliases
-- Display VRAM
alias VRAMDISPLAY_0       : std_logic_vector(7 downto 0) is QInDisplay(7 downto 0);
alias VRAMDISPLAY_1       : std_logic_vector(7 downto 0) is QInDisplay(15 downto 8);
alias VRAMDISPLAY_2       : std_logic_vector(7 downto 0) is QInDisplay(23 downto 16);
alias VRAMDISPLAY_3       : std_logic_vector(7 downto 0) is QInDisplay(31 downto 24);
alias VRAMDISPLAY_4       : std_logic_vector(7 downto 0) is QInDisplay(39 downto 32);
alias VRAMDISPLAY_5       : std_logic_vector(7 downto 0) is QInDisplay(47 downto 40);
alias VRAMDISPLAY_6       : std_logic_vector(7 downto 0) is QInDisplay(55 downto 48);
alias VRAMDISPLAY_7       : std_logic_vector(7 downto 0) is QInDisplay(63 downto 56);

-- VRAM MCU
alias VRAMOutMCU_0        : std_logic_vector(7 downto 0) is QOutMCUVRAM(7 downto 0);
alias VRAMOutMCU_1        : std_logic_vector(7 downto 0) is QOutMCUVRAM(15 downto 8);
alias VRAMOutMCU_2        : std_logic_vector(7 downto 0) is QOutMCUVRAM(23 downto 16);
alias VRAMOutMCU_3        : std_logic_vector(7 downto 0) is QOutMCUVRAM(31 downto 24);
alias VRAMOutMCU_4        : std_logic_vector(7 downto 0) is QOutMCUVRAM(39 downto 32);
alias VRAMOutMCU_5        : std_logic_vector(7 downto 0) is QOutMCUVRAM(47 downto 40);
alias VRAMOutMCU_6        : std_logic_vector(7 downto 0) is QOutMCUVRAM(55 downto 48);
alias VRAMOutMCU_7        : std_logic_vector(7 downto 0) is QOutMCUVRAM(63 downto 56);

alias VRAMInMCU_0         : std_logic_vector(7 downto 0) is QInMCUVRAM(7 downto 0);
alias VRAMInMCU_1         : std_logic_vector(7 downto 0) is QInMCUVRAM(15 downto 8);
alias VRAMInMCU_2         : std_logic_vector(7 downto 0) is QInMCUVRAM(23 downto 16);
alias VRAMInMCU_3         : std_logic_vector(7 downto 0) is QInMCUVRAM(31 downto 24);
alias VRAMInMCU_4         : std_logic_vector(7 downto 0) is QInMCUVRAM(39 downto 32);
alias VRAMInMCU_5         : std_logic_vector(7 downto 0) is QInMCUVRAM(47 downto 40);
alias VRAMInMCU_6         : std_logic_vector(7 downto 0) is QInMCUVRAM(55 downto 48);
alias VRAMInMCU_7         : std_logic_vector(7 downto 0) is QInMCUVRAM(63 downto 56);

-- Keep only bits 6..2, which form the buffer number of a user-defined character
alias UserNumberBuffer    : std_logic_vector(4 downto 0) is LatchR1(6 downto 2);  
-- Keep only bits 1..0, which form the character number within the buffer of a user-defined character
alias UserNumberChar      : std_logic_vector(1 downto 0) is LatchR1(1 downto 0);


-----------------------------------------------------------------------------------
-- Insert output I (datasheet, page 14, table 3, and page 15, PAT(5:4)).          --
-- In the active area, I depends on the insert mode and on the insert attribute i  --
-- of each character:                                                              --
--   PAT5 PAT4 = 1 1 : active area mark   I = 1                                    --
--               1 0 : character mark     I = i                                    --
--               0 1 : boxing             I = i, RGB forced to black when I = 0    --
--               0 0 : inlay              I = i on the foreground dots only, RGB   --
--                                        forced to black when I = 0               --
-- In the margin, the disabled service row or half-screens and the retrace,        --
-- I = IM = MAT3. InsertVector gives the I value of the 8 dots of a character.     --
-----------------------------------------------------------------------------------
function InsertVector(Mode : std_logic_vector(1 downto 0); i : std_logic;
                      Fg : std_logic_vector(7 downto 0)) return std_logic_vector is
  variable v : std_logic_vector(7 downto 0);
begin
  case Mode is
    -- Active area mark
    when "11" =>
      v := (others => '1');
    -- Inlay: only the foreground dots of an inserted character
    when "00" =>
      for k in 0 to 7 loop
        v(k) := i and Fg(k);
      end loop;
    -- Character mark and boxing: the whole window of an inserted character
    when others =>
      v := (others => i);
  end case;
  return v;
end function;

begin

   -- Character attributes
   XLXI_10 : entity work.CharactersDecoder
      port map (Clk           => Clk,
                Blink         => Blink,
                CursorMode    => CursorMode,
                DisplayCursor => DisplayCursor,
                Index         => Index,
                Negative      => Negative,
                FlashReverse  => FlashReverse,
                PATBlink      => PATBlink,
                PATConceal    => PATConceal,
                Overlay       => OverlayIn,
                R1            => R1,
                R2            => R2,
                Complement    => Complement,
                Qout          => QROM
               );

-----------------------------------------------------------
-- Horizontal and vertical line counter management       --
-- for video display generation                          --
-----------------------------------------------------------
process(Clk, h_Count, v_Count_i)
begin
  if Rising_edge(Clk) then
    -- 65 MHz clock
    if(ClkDiv2_0=ACTIF) then
      -- Increment the h_Count counter
	  if (h_Count=h_Count_Max) then
	    h_Count <= 0;
        -- Increment the v_Count counter
	    if (v_Count_i=V_Count_Max) then
          v_CountReached <= ACTIF;
	      v_Count        <= 0;
	      v_Count_i      <= 0;
	    --
	    else  
	      v_CountReached <= INACTIF;
	      v_Count        <= v_Count + 1;
	      v_Count_i      <= v_Count_i + 1;
	    end if;
	  --
	  else
        -- Increment the h_Count counter
	    h_Count <= h_Count + 1;
	  end if;
    end if;
    ClkDiv2_0 <= not ClkDiv2_0;
  end if;
end process;

-----------------------------------------------------------------------------------
-- Command execution suspension (datasheet, page 35, note 4): "the execution of   --
-- any command (except VRM, VSM) is suspended during the last and first TV line  --
-- of an active row", while the EF9345 fetches the row buffers (104 us). A row   --
-- is 10 TV lines, i.e. 30 XGA lines here, from YTopWindow (service row, then    --
-- rows of 30 lines): the window covers lines 27 to 29 and 0 to 2 of each row.   --
-- A command started (or running) in this window keeps the Busy bit read by the --
-- uP at 1 until its end (BusyHold): some programs poll Busy to synchronize with --
-- the rows (Mission Omega, VG5000). The command itself runs at once: freezing   --
-- its steps broke the VG5000 ROM, which does not always test Busy (15/11).      --
-----------------------------------------------------------------------------------
process(Clk)
begin
  if Rising_edge(Clk) then
    if (ClkDiv2_0=ACTIF) and (h_Count=h_Count_Max) then
      -- New line: v_Count_i + 1, or 0 after the last line of the frame
      if (v_Count_i=YTopWindow-1) then
        RowLine <= 0;
      elsif (RowLine=29) then
        RowLine <= 0;
      else
        RowLine <= RowLine + 1;
      end if;
    end if;
  end if;
end process;

CmdSuspend <= ACTIF when (v_Count>=YTopWindow and v_Count<YBottomWindow and
                          (RowLine<3 or RowLine>26)) else
              INACTIF;

-----------------------------------------------------------------------------------
-- MAT display filter (deliberate difference from the EF9345, 15/11).            --
-- The VG5000 ROM writes MAT twice per screen refresh with a stale R1: at $0056  --
-- the IND MAT command is started before R1 is loaded (about 16 us), and at      --
-- $0164 R1 holds the character under the cursor (about 18 us). The XGA screen  --
-- shows the whole margin, and the margin colour then flashes on one line, left  --
-- and right of the page; no frame interrupt timing hides both cases. The       --
-- display therefore uses MATDisplay, which takes a new MAT value only once it  --
-- has been stable for 63 us. MAT read back by IND is still MATRegister.         --
-----------------------------------------------------------------------------------
process(Clk)
begin
  if Rising_edge(Clk) then
    if (MATRegister/=MATLast) then
      MATLast   <= MATRegister;
      MATStable <= 0;
    --
    elsif (MATStable=MAT_STABLE_CYCLES) then
      MATDisplay <= MATLast;
    --
    else
      MATStable <= MATStable + 1;
    end if;
  end if;
end process;

------------------------------------------------------------------------------
--                        Display Control Signals                           --
--                                                                          --
-- Border        : Enables rendering of the display window border.          --
--                                                                          --
-- StartDisplay  : Marks the beginning of the active display area and       --
--                 initializes rendering of the first character.            --
--                                                                          --
-- LimitDisplay  : Remains asserted during the 960 active display pixels,   --
--                 enabling the rendering of a complete display line.       --
--                                                                          --
-- UpdateVRAM    : Enables VRAM read and write accesses required to update  --
--                 the display contents.                                    --
--                                                                          --
-- StartCntPulse : Resets the horizontal pixel counters used by both the    --
--                 40-column and 80-column display modes.                   --
--                                                                          --
-- UpdatePixel   : Enables generation of the current display pixel.         --
--                                                                          --
------------------------------------------------------------------------------
process(Clk, v_Count, h_Count, Mode80, PixelCnt)
begin
  if Rising_edge(Clk) then
    -- Clk65Mhz
    if(ClkDiv2_1=ACTIF) then
      -- Signals are valid within the YTopWindow and YBottomWindow boundaries.
      if (v_Count>=YTopWindow and v_Count<YBottomWindow) then
        -- Enable display of the window border.
        if(h_Count>=XStarDisplay and h_Count<XTopWindow-1) then
          StartDisplay  <= ACTIF;
          UpdatePixel   <= ACTIF;
          Border        <= ACTIF; 
          StartCntPulse <= ACTIF;
          UpdateVRAM    <= INACTIF;
          LimitDisplay  <= INACTIF;
        
        -- Enable display of a complete display line.
        elsif(h_Count>=XTopWindow-1 and h_Count<=XBottomWindow-1) then
          UpdateVRAM    <= UpdateVRAM_i; -- Release the VRAM for data updates.
          StartCntPulse <= ACTIF;
          UpdatePixel   <= ACTIF;
          LimitDisplay  <= ACTIF;
          StartDisplay  <= INACTIF;
          Border        <= INACTIF;
        
        -- Enable display of the window border.
        elsif(h_Count>=XTopBorder and h_Count<XBottomBorder) then
          StartCntPulse <= ACTIF;
          Border        <= ACTIF; 
          UpdateVRAM    <= ACTIF; -- Release the VRAM for data updates.
          UpdatePixel   <= INACTIF;
          LimitDisplay  <= INACTIF;
          StartDisplay  <= INACTIF; 

        -- Disable all signals outside the active display area.
        else
          StartCntPulse <= INACTIF;
          UpdatePixel   <= INACTIF;
          LimitDisplay  <= INACTIF;
          StartDisplay  <= INACTIF;
          Border        <= INACTIF;  
          UpdateVRAM    <= ACTIF; -- Release the VRAM for data updates.
        end if;      
        
      -- Enable display of the window border.
      elsif(v_Count>=YTopBorder and v_Count<YBottomBorder and
            h_Count>=XTopBorder and h_Count<XBottomBorder) then
        StartCntPulse <= INACTIF;
        UpdatePixel   <= INACTIF;
        LimitDisplay  <= INACTIF;
        StartDisplay  <= INACTIF;
        Border        <= ACTIF;
        UpdateVRAM    <= ACTIF; -- Release the VRAM for data updates.
      
      -- Disable all signals outside the active display area.
      else
        StartCntPulse <= INACTIF;
        UpdatePixel   <= INACTIF; 
        LimitDisplay  <= INACTIF;
        StartDisplay  <= INACTIF;
        Border        <= INACTIF; 
        UpdateVRAM    <= ACTIF; -- Release the VRAM for data updates.
      end if;
    end if; 
    ClkDiv2_1 <= not ClkDiv2_1;
  end if;
end process;

----------------------------------------------------------------------
-- Generation of half-screen enable signals and the service line    --
-- signal based on the Ub, Lb, and S flags of the PAT register.     --
----------------------------------------------------------------------
process(Clk, v_Count, h_Count, Ub, Lb, S) 
begin
  if rising_edge(Clk) then
    -- Clk65Mhz
    if(ClkDiv2_2=ACTIF) then
      -- Active display area.
      if (h_Count>=XTopWindow-1 and h_Count<XBottomBorder) then
        -- Service line management.
        -- When the S flag is inactive, the service line is displayed.
        if (v_Count>=YTopWindow and v_Count<=SMaintenanceLine) and (S=INACTIF) then
          FlagS <= ACTIF;
        -- Service line disabled.
        else
          FlagS <= INACTIF; 
        end if;        
      
        -- When Ub (PAT register bit 1) is inactive, the upper part of the screen
        -- is displayed using the margin color.
        if (v_Count>=SMaintenanceLine and v_Count<=LbBorderDisplay and Ub=INACTIF) then
          FlagUbLb <= ACTIF;
        -- When Lb (PAT register bit 2) is inactive, the lower part of the screen
        -- is displayed using the margin color.
        elsif (v_Count>=UbBorderDisplay and v_Count<=YBottomWindow and Lb=INACTIF) then
          FlagUbLb <= ACTIF;
        -- When TGS0 (TGS register bit 0) is set, the 525-line standard is selected:
        -- the datasheet displays the bulk for 200 TV lines instead of 240, i.e.
        -- 20 rows instead of 24. The XGA timing is unchanged; bulk rows 21 to 24
        -- are displayed using the margin color, like a disabled half-screen.
        -- The VRAM rows behind them are still fetched, but never shown.
        elsif (v_Count>=TGS0BorderDisplay and v_Count<=YBottomWindow and TGSRegister(0)=ACTIF) then
          FlagUbLb <= ACTIF;
        -- Display both the upper and lower halves of the screen.
        else
          FlagUbLb <= INACTIF;  
        end if;
      
      -- Display both the upper and lower halves of the screen.
      else
        FlagUbLb <= INACTIF;
        FlagS    <= INACTIF;
      end if;  
    end if;
    ClkDiv2_2 <= not ClkDiv2_2;
  end if;
end process;

-----------------------------------------------------------------------
-- Address offset for user-defined bichrome/quadrichrome characters   --
-----------------------------------------------------------------------
process(Clk) 
begin
  if Rising_edge(Clk) then
    if (LineCounterDH<x"5" and QuadriResolution=LowResolution and EnableQuad=ACTIF) then  
      PtrBQ <= 0;
    --
    elsif (LineCounterDH>x"4" and QuadriResolution=LowResolution and EnableQuad=ACTIF) then
      PtrBQ <= 1;
    --      
    elsif (DH=ACTIF and UserDblHeight=INACTIF and UserEnableTypeTabFlg=INACTIF and EnableBich=ACTIF) then
      PtrBQ <= 2;
    --      
    elsif (LineCounterDblMAT>x"4" and DH=ACTIF and UserDblHeight=ACTIF and UserEnableTypeTabFlg=INACTIF and EnableBandQ=ACTIF) then
      PtrBQ <= 3;
    --      
    elsif (LineCounterDblMAT<x"5" and DH=ACTIF and UserEnableTypeTabFlg=ACTIF and EnableBandQ=ACTIF) then
      PtrBQ <= 4;
    --      
    elsif (DH=ACTIF and UserDblHeight=ACTIF and UserEnableTypeTabFlg=INACTIF and EnableBandQ=ACTIF) then
      PtrBQ <= 5;
    --      
    elsif (DH=ACTIF and UserEnableTypeTabFlg=ACTIF and EnableBandQ=ACTIF) then
      PtrBQ <= 6;
    --      
    elsif (LineCounterDH<x"5" and UserDblHeight=ACTIF and UserEnableTypeTabFlg=INACTIF and EnableBich=ACTIF) then
      PtrBQ <= 7;
     --     
    elsif (LineCounterDH>x"4" and UserDblHeight=ACTIF and UserEnableTypeTabFlg=INACTIF and EnableBich=ACTIF) then
      PtrBQ <= 8;
    --      
    elsif (LineCounterDH<x"5" and UserEnableTypeTabFlg=ACTIF and EnableBich=ACTIF) then
      PtrBQ <= 9;
    --      
    elsif (LineCounterDH>x"4" and UserEnableTypeTabFlg=ACTIF and EnableBich=ACTIF) then
      PtrBQ <= 10; 
     --     
    else 
      PtrBQ <= 11;
    end if;
  end if;
end process;

-----------------------------------------------------------------------------------------------------
--                                                                                                 --
--                                   VIDEO CONTROLLER                                              -- 
--                                                                                                 --
-----------------------------------------------------------------------------------------------------
process(Clk, CntPulse40, CntPulse80, STATE, v_CountReached, LimitDisplay, PixelCnt, StartCntPulse, 
        RVBPixel, LineCounter, LineCounterDH, LineCounterDH80, LineCounterDblMAT, DblLine, 
        StopCurrentLine40, StopCurrentLine80, DH, LatchEnableQuad, LatchEnableQuad0, StartDisplay, 
		CurrentPointer, EnableQuad, EnableBich) 

variable UserEnableTypeTab_A : std_logic;
variable EnableTypeTab_A     : std_logic;
variable ModeTypeTab_A       : std_logic;
variable TypeModeTab         : std_logic_vector(2 downto 0);

begin
  -- Wait for the rising edge of the Clk clock.
  if Rising_edge(Clk) then
    -- Delay the UserEnableTypeTab vector bit by one clock cycle
	-- to increase the propagation time available for the logic below.
    -- The flag of character c is stored at index c-1 (it is read while character c
    -- is prefetched, i.e. during cell c-1). Column 0 has no cell -1: its flag is
    -- stored at index 39 (never used by another column, column 39 uses index 38)
    -- and read during StartDisplay, when the first character of the line is fetched.
    if (StartDisplay=ACTIF) then
      UserEnableTypeTabFlg <= UserEnableTypeTab(39);
    else
      UserEnableTypeTabFlg <= UserEnableTypeTab(CntCaracters);
    end if;

    -- Delay the EnableTypeTab vector bit by one clock cycle
	-- to increase the propagation time available for the logic below.
    EnableTypeTabFlg <= EnableTypeTab(TabCntCntCaracters);
    
    -- Split the signal to improve timing.
    CntCaracters_A <= CntCaracters;
    CntCaracters_B <= CntCaracters;

   -- Update the EnableTypeTab array.
   if(TypeModeTab(0)=ACTIF) then
     EnableTypeTab(CntCaracters_A) <= EnableTypeTab_A;
     TypeModeTab(0) := INACTIF;
   end if;  

   -- Update the ModeTypeTab array.
   if(TypeModeTab(1)=ACTIF) then
     ModeTypeTab(CntCaracters_A) <= ModeTypeTab_A;
     TypeModeTab(1) := INACTIF;
   end if;  
   
   -- Update the UserEnableTypeTab array.
   if(TypeModeTab(2)=ACTIF) then
     UserEnableTypeTab(CntCaracters_B) <= UserEnableTypeTab_A;
     TypeModeTab(2) := INACTIF;
   end if; 
 
    -- Increment the CntPulse80 counter for
	-- synchronization in 80-column mode.
    if (StartCntPulse=ACTIF) then
      --
      if (CntPulse80=3) then
        CntPulse80 <= 0;
      --
      else
        CntPulse80 <= CntPulse80 + 1;
      end if;
      --
      else
        CntPulse80 <= 0;
    end if;
	
    -- Increment the CntPulse40 counter for
    -- synchronization in 40-column mode.
    if (StartCntPulse=ACTIF) then
      if (CntPulse40=5) then
        CntPulse40 <= 0;
      --
      else
        CntPulse40 <= CntPulse40 + 1;
      end if;
    --
    else
      CntPulse40 <= 4;
    end if;
	 
-----------------------------------------------------------------------------------
--                                                                               --
--                         VRAM Display Addressing                               --
--                                                                               --
-- Purpose : Compute the VRAM address of the first display line after the        --
--           service line using the YOR register.                                --
--                                                                               --
-- Notes   : The YOR register defines the starting VRAM address offset,          --
--           providing a hardware vertical scrolling mechanism.                  --
--                                                                               --
--           The display line management logic automatically wraps the VRAM      --
--           address pointer when the end of the display memory is reached.      --
--                                                                               --
--                                                                               --
-- Example : YOR = 15                                                            --
--                                                                               --
--   Displayed Line   VRAM Address   Physical VRAM Line                          --
--   --------------   ------------   ------------------                          --
--         0               0          Service line                               --
--         1             320          Line 8                                     --
--         2             360          Line 9                                     --
--         3             400          Line 10                                    --
--         4             440          Line 11                                    --
--         5             480          Line 12                                    --
--         6             520          Line 13                                    --
--         7             560          Line 14                                    --
--         8             600          Line 15                                    --
--         9             640          Line 16                                    --
--        10             680          Line 17                                    --
--        11             720          Line 18                                    --
--        12             760          Line 19                                    --
--        13             800          Line 20                                    --
--        14             840          Line 21                                    --
--        15             880          Line 22                                    --
--        16             920          Line 23                                    --
--        17             960          Line 24                                    --
--        18              40          Line 1                                     --
--        19              80          Line 2                                     --
--        20             120          Line 3                                     --
--        21             160          Line 4                                     --
--        22             200          Line 5                                     --
--        23             240          Line 6                                     --
--        24             280          Line 7                                     --
--                                                                               --
-----------------------------------------------------------------------------------

    InternalYOR <= (YOR-"00111");     -- YOR minus 7
    YORAddress  <= InternalYOR*forty; -- Multiplying of InternalOR per 40 to get the first address  

    -- Disabling of height doubling for the service line
    -- when bit 7 of the MAT register is ACTIVE (DH flag).
    if (CurrentLine=0) then
      DH <= INACTIF;
    else
      DH <= Internal_DH;
    end if;

    --------------------------------------------------------------------------   
    -- Reset of counters when the vertical scanning beam returns.           --
    -- The return movement is from the bottom of the screen toward the top. --
    --------------------------------------------------------------------------    
    if (v_CountReached=ACTIF) then
      ToggleLine        <= INACTIF;
      EnDblWidth        <= INACTIF; 
      UpdateVRAM_i      <= ACTIF; -- Set flag UpdateVRAM
      Int_DISP_VRAMAddr <= ZeroValue;
      ModeTypeTab       <= ZeroValueFlgTab;
      EnableTypeTab     <= ZeroValueFlgTab;
      UserEnableTypeTab <= ZeroValueFlgTab;
      DblLine           <= 0;  
	  STATE             <= 0;
      CntCaracters      <= 0;
      PixelCnt          <= 7;             -- Intermediate pixel counter
      RVBPixel          <= 7;             -- Current pixel counter
      CurrentLine       <= (others=>'0');
      LineCounter       <= (others=>'0'); -- Current line counter
      LineCounterDH     <= (others=>'0'); -- Line counter for double-height characters (40-column mode)
      LineCounterDH80   <= (others=>'0'); -- Line counter for double-height characters (80-column mode, MAT register)
      LineCounterDblMAT <= (others=>'0'); -- Line counter for double-height-doubled characters (MAT register)

	--------------------------------------------------------------------------------------------------
	--                                                                                              --
    --                            Display routine in 40-column mode                                 --
    --                                                                                              --                                
	  ------------------------------------------------------------------------------------------------
    elsif (Mode80=INACTIF) and (StartCntPulse=ACTIF) then
      -- Management of the character double-width flag
      -- ModeTypeTab: array storing the character mode:
      -- ACTIVE: double-height mode
      -- INACTIVE: double-height + double-width mode
      if (LatchEnableQuad=INACTIF and (DoubleWidth=ACTIF or (ModeTypeTab(CntCaracters)=INACTIF and EnableTypeTab(CntCaracters)=ACTIF))) then
        DblWidth <= ACTIF; 
      --
      else
        DblWidth <= INACTIF;
      end if;
      
      ------------------------------------------------------------------------------------
      -- Management of the current line index and retrieval of characters from the ROM. --
      -- Selection of the base counter.                                                 --
      ------------------------------------------------------------------------------------
      if (DH=ACTIF) then
        Index <= LineCounterDH;
        if (EnableTypeTabFlg=ACTIF) then
          if (LineCounterDblMAT<x"5") then
            Index <= LineCounterDblMAT + x"5";
          --
          else
            Index <= LineCounterDblMAT;
          end if;
        --
        elsif (DblHeight=ACTIF) then
          if (LineCounterDblMAT>x"4") then
            Index <= LineCounterDblMAT - x"5";
          --
          else
            Index <= LineCounterDblMAT;
          end if;
        end if;
      --
      else
        Index <= LineCounter;
        if (EnableTypeTabFlg=ACTIF) then
          if (LineCounterDH<x"5") then
            Index <= LineCounterDH + x"5";
          --
          else
            Index <= LineCounterDH;
          end if;
        --
        elsif (DblHeight=ACTIF) then
          if (LineCounterDH>x"4") then
            Index <= LineCounterDH - x"5";
          --
          else
            Index <= LineCounterDH;
          end if;
        end if;
      end if;
      
      -- Multiplication of line signals by 4. These signals are used for addressing
      -- high-resolution user-defined characters (bichrome or quadrichrome). 
      USerLineCounter       <= LineCounter(3 downto 0)&"00"; -- Multiplication by 4
      USerLineCounterDH     <= LineCounterDH(3 downto 0)&"00"; -- Multiplication by 4
      USerLineCounterDblMAT <= LineCounterDblMAT(3 downto 0)&"00"; -- Multiplication by 4
      
      -- ReadQUser is ACTIVE; user data is being retrieved.
      if (ReadQUser=ACTIF) then
        -- Divide the LineCounter signal by 2, which allows for the addressing of a low-resolution
        -- quadrichrome character. Additionally, increment the character address
        -- by 20 if the character uses the final addressing segment.
        if (QuadriResolution=LowResolution and EnableQuad=ACTIF and SubsetIndex=FourLasttSlices) then
          UserLowLineCounter <= USerLineCounterDH+"010100"; 
        --
        else
          UserLowLineCounter <= USerLineCounterDH; 
        end if;
              
        -- Pipeline computation of the user-defined character address.                           
        --                                                                                       
        -- Bits 1..0 of register LatchR1 select the character number within the buffer.          
        -- Bits 6..2 of register LatchR1 select the buffer itself. After linearization, each    
        -- buffer corresponds to a 40-byte address line.                                         
        --                                                                                      
        -- Each buffer stores four bichrome characters arranged as follows:                     
        --                                                                                       
        --  $00  $01  $02  $03  $04  $05  $06  $07       $24  $25  $26  $27                    
        -- T0C0 T0C1 T0C2 T0C3 T1C0 T1C1 T1C2 T1C3 .... T9C0 T9C1 T9C2 T9C3                     
        --                                                                                       
        -- T denotes the character slice (scan line), numbered from 0 to 9.                    
        --                                                                                      
        -- Example: a value of $26 in LatchR1 selects the third character stored in buffer 9. 
      
        -- Retrieving the character number
        UserAddressB <= "000000000"&UserNumberChar;
        -- There are buffers 0, then 8, 9, 10... 127; we therefore check 
        -- for the presence of the first buffer. 
        if (UserNumberBuffer>"00111") then
          UserAddressA   <= UserNumberBuffer-"00111";  -- Subtraction
          UserAddressMul <= UserAddressA*forty; -- Multiplication
        else
          UserAddressMul <= (others=>'0'); 
        end if;
        -- Calculation of the definition address for the user-defined character 
        UserAddress <= UserAddressB + UserAddressMul;

		-- Management of the addressing offset for bichrome and quadrichrome user-defined characters
		case PtrBQ is 
          when 0      => UserOffset <= UserLowLineCounter; -- Low-resolution quadrichrome character
          when 1      => UserOffset <= UserLowLineCounter-"010100"; -- Low-resolution quadrichrome character
          when 2      => UserOffset <= USerLineCounterDH;
          when 3      => UserOffset <= USerLineCounterDblMAT-"010100";
          when 4      => UserOffset <= USerLineCounterDblMAT+"010100";
          when 5      => UserOffset <= USerLineCounterDblMAT;
          when 6      => UserOffset <= USerLineCounterDblMAT;
          when 7      => UserOffset <= USerLineCounterDH;
          when 8      => UserOffset <= USerLineCounterDH-"010100";
          when 9      => UserOffset <= USerLineCounterDH+"010100";
          when 10     => UserOffset <= USerLineCounterDH; 
          when others => UserOffset <= USerLineCounter;
        end case;
    
        -- VRAM addressing
        DISP_VRAMAddr <= UserAddress(9 downto 0) + UserOffset;  -- User character
      -- Standard character
      else  
        DISP_VRAMAddr <= Int_DISP_VRAMAddr;
      end if;

      -- Management of the quadrichrome character attribute using two-bit blocks.
      -- The constants C3, C2, C1, and C0 represent the various combinations
      -- of the 2-bit binary encoding. 
      -- C3="11", C2="10", C1="01", and C0="00"
      -- Bit block analyzed: Bit7..Bit6
      case QROM(7 downto 6) is
        when C3 =>
          QuadriColour3 <= Color3;
        when C2 =>         
          QuadriColour3 <= Color2;
        when C1 =>  
          QuadriColour3 <= Color1;
        when others =>
          QuadriColour3 <= Color0;
      end case;
  
      -- Bit block analyzed: Bit5..Bit4
      case QROM(5 downto 4) is
        when C3 =>
          QuadriColour2 <= Color3;
        when C2 =>         
          QuadriColour2 <= Color2;
        when C1 =>  
          QuadriColour2 <= Color1;
        when others =>
          QuadriColour2 <= Color0;
      end case;
  
      -- Bit block analyzed: Bit3..Bit2
      case QROM(3 downto 2) is
        when C3 =>
          QuadriColour1 <= Color3;
        when C2 =>         
          QuadriColour1 <= Color2;
        when C1 =>  
          QuadriColour1 <= Color1;
        when others =>
          QuadriColour1 <= Color0;
      end case;
  
      -- Bit block analyzed: Bit1..Bit0
      case QROM(1 downto 0) is
        when C3 =>
          QuadriColour0 <= Color3;
        when C2 =>         
          QuadriColour0 <= Color2;
        when C1 =>  
          QuadriColour0 <= Color1;
        when others =>
          QuadriColour0 <= Color0;
      end case;
  
      -- Fetch and latch the first data word to be processed just before the                  
      -- LimitDisplay signal is asserted.                                                      
      --                                                                                      
      -- Each processing step is synchronized with the CntPulse80 signal, allowing the        
      -- corresponding ROM and VRAM data to be read and displayed correctly.      
      if (StartDisplay=ACTIF) and (CntPulse80=1) then
        -- Processing and fetch of user-defined characters
		if (STATE=0) then
		  if (UserCaracterType=Bichrome) then
		    ReadQUser       <= ACTIF; -- Enable the user data fetch
            EnableBich      <= ACTIF;
            EnableBandQ     <= ACTIF;
            LatchEnableQuad <= INACTIF;
            -- Bit 1 set: double height
            UserDblHeight   <= BichDblHeight;
            -- Quadrichrome character
          elsif (UserCaracterType=Quadrichrome) then
            ReadQUser       <= ACTIF; -- Enable the user data fetch
            EnableQuad      <= ACTIF; 
            EnableBandQ     <= ACTIF;
            LatchEnableQuad <= ACTIF; -- Enable the quadrichrome user-defined character
            UserDblHeight   <= INACTIF;
          -- Disable the quadrichrome user-defined character
		  else
		    ReadQUser       <= INACTIF; -- Disable the user data fetch
			LatchEnableQuad <= INACTIF;
          end if;
          LatchR1 <= QR1; 
          LatchR2 <= QR2; 
          LatchR3 <= QR3;
          STATE   <= 1;
          
		-- Wait one cycle since the RAM is synchronous
		elsif (STATE=1) then
		  STATE <= 2;
		      
        -- Update the data used to display the first character of the
		-- current line.
        elsif (STATE=2) then 
		  ReadQUser   <= INACTIF;  -- Disable the user data fetch
          EnableBich  <= INACTIF;
          EnableQuad  <= INACTIF;
          EnableBandQ <= INACTIF;
          CurrentR2   <= LatchR2;   -- Attribute
          --CurrentR3  <= LatchR3;   -- Color
          if (LatchR2USerCaracter=ACTIF) then -- User-defined character
            R1 <= UserCaracter;
          --
          else
            R1 <= LatchR1;  
          end if;            
          R2 <= LatchR2; -- Attribute
          R3 <= LatchR3; -- Color
          -- Bit 1 of register R2, which controls the optional double-height attribute of the     
          -- current character, is latched only when the character is of the standard type.
          if (UserDblHeight=INACTIF) then
            DblHeight <= LatchR2DblHeight; -- Double height
          else
            DblHeight <=INACTIF;
          end if;
          -- Reverse video
          Negative <= N;
          -- Blink (the flash phase follows Negative in 40 columns)
          Blink        <= F;
          FlashReverse <= INACTIF;
          -- Reset the TabCntCntCaracters counter
          TabCntCntCaracters <= 0; 
          -- Jump to step 3
          STATE <= 3;
        
        -- State 3 
        elsif (STATE=3) then  
          -- Update the color vectors for the quadrichrome user-defined characters
          if (LatchEnableQuad=ACTIF) then
            -- Build the Qgreen vector.
            QIns <= InsertVector(InsertMode, OverlayIn, x"FF"); -- quadrichrome: every dot is foreground
	        Qgreen(7 downto 6) <= QuadriColour3(1)&QuadriColour3(1);
            Qgreen(5 downto 4) <= QuadriColour2(1)&QuadriColour2(1);
            Qgreen(3 downto 2) <= QuadriColour1(1)&QuadriColour1(1);
            Qgreen(1 downto 0) <= QuadriColour0(1)&QuadriColour0(1);
            
            -- Build the Qblue vector.
            Qblue(7 downto 6) <= QuadriColour3(2)&QuadriColour3(2);
            Qblue(5 downto 4) <= QuadriColour2(2)&QuadriColour2(2);
            Qblue(3 downto 2) <= QuadriColour1(2)&QuadriColour1(2);
            Qblue(1 downto 0) <= QuadriColour0(2)&QuadriColour0(2);
            
            -- Build the QRed vector.
            QRed(7 downto 6) <= QuadriColour3(0)&QuadriColour3(0);
            QRed(5 downto 4) <= QuadriColour2(0)&QuadriColour2(0);
            QRed(3 downto 2) <= QuadriColour1(0)&QuadriColour1(0);
            QRed(1 downto 0) <= QuadriColour0(0)&QuadriColour0(0);

          -- Update the Qgreen, Qblue and QRed color vectors
          else          
        QIns <= InsertVector(InsertMode, OverlayIn, QROMFg); -- insert value of each dot
		    for count in 0 to 7 loop
              if (QROM(count)=ACTIF) then
                Qgreen(count) <= CaracterColour(1);
                Qblue(count)  <= CaracterColour(2);
                QRed(count)   <= CaracterColour(0);
              else
                Qgreen(count) <= BackGroundColour(1);
                Qblue(count)  <= BackGroundColour(2);
                QRed(count)   <= BackGroundColour(0);
              end if;
            end loop; 
          end if;
          -- Clear the StopCurrentLine40 signal
		  StopCurrentLine40 <= INACTIF;	
		  -- Latch the complement signal.
  		  -- This delayed copy keeps the signal in phase with the
		  -- cursor display signal
		  -- DisplayCursor.
          LatchComplement <= Complement;	
        end if;
          
 	  -- When LimitDisplay is ACTIVE, the controller is within
	  -- the active display area.
	  elsif (LimitDisplay=ACTIF) and (StopCurrentLine40=INACTIF) then
      -- Processing when the counter reaches 1
        if (CntPulse40=1) then
          -- Reset the STATE vector
          STATE <= 0;
          -- This routine retrieves the data required for display and manages character            
          -- double-height and/or double-width rendering.                                          
          --                                                                                      
          -- Signals QR1, QR2 and QR3 contain the (n+1) character data, allowing the next          
          -- character and its attributes to be processed in advance.                             
          --                                                                                      
          -- EnableTypeTab and ModeTypeTab are used to control standard character scaling.        
          -- UserEnableTypeTab is used to control user-defined character scaling.                 
          --                                                                                       
          -- CurrentQUser points to the current scan line data of the user-defined character       
          -- addressed by register R1.
          case PixelCnt is
            when 7 =>
              -- Reset flag UpdateVRAM
              UpdateVRAM_i <= INACTIF; 
              -- Increment the VRAM address
              if (CntCaracters<39) then
                Int_DISP_VRAMAddr <= Int_DISP_VRAMAddr + 1; 
              end if; 
              -- Decrement the RGB pixel counter.
              if (DblWidth=INACTIF) then 
                RVBPixel <= RVBPixel - 1;
              end if;
              -- Decrement the current pixel counter.
              PixelCnt <= PixelCnt - 1;
          
 		    -- Wait one cycle since the RAMs are synchronous
            when 6 =>
              -- Decrement the RGB pixel counter.
              RVBPixel <= RVBPixel - 1;
              -- Decrement the current pixel counter.
              PixelCnt <= PixelCnt - 1;
        
            -- At this stage, VRAM outputs QR1, QR2 and QR3 are available.
            when 5 =>
              LatchR1 <= QR1;
              LatchR2 <= QR2; 
              LatchR3 <= QR3; 
              -- Decrement the RGB pixel counter.
              if (DblWidth=INACTIF) then 
                RVBPixel <= RVBPixel - 1;
              end if;

              -- Asserting the ReadQUser flag enables retrieval of the data addressed by register      
              -- R1. This is valid only when bit 7 of R2 is set, indicating that the current           
              -- character is a user-defined bichrome or quadrichrome character.
              if (UserCaracterType=Bichrome) then
                ReadQuser        <= ACTIF;
                EnableBich       <= ACTIF;
                EnableBandQ      <= ACTIF;
		        LatchEnableQuad0 <= INACTIF;
                -- Bit 1 set: double height
                UserDblHeight    <= BichDblHeight;
              -- Quadrichrome character
              elsif (UserCaracterType=Quadrichrome) then
                ReadQuser        <= ACTIF;	 
                EnableQuad       <= ACTIF;
                EnableBandQ      <= ACTIF;
			    LatchEnableQuad0 <= ACTIF; -- Enable the quadrichrome user-defined character
	            LatchEnableQuad  <= ACTIF;
                UserDblHeight    <= INACTIF; -- Double height does not exist in quadrichrome mode
              -- Disable the quadrichrome user-defined character
		  	  else
			    LatchEnableQuad0 <= INACTIF;
              end if;
              -- Decrement the current pixel counter.
              PixelCnt <= PixelCnt - 1;
          
            -- Pixel 4
            when 4 =>
              -- Decrement the RGB pixel counter.
              RVBPixel <= RVBPixel - 1;
              -- Decrement the current pixel counter.
              PixelCnt <= PixelCnt - 1;

            -- Pixel 3    
            when 3 =>
              -- Set flag UpdateVRAM
              UpdateVRAM_i <= ACTIF;
              -- Decrement the RGB pixel counter.
              if (DblWidth=INACTIF) then 
                RVBPixel <= RVBPixel - 1;
              end if;          
              -- Latch the user data pointed to by R1, and disable
              -- the ReadQUser flag.
              LatchQUser  <= UserCaracter;
              EnableBich  <= INACTIF;
              EnableQuad  <= INACTIF;
              EnableBandQ <= INACTIF;
              ReadQUser   <= INACTIF; 
              -- Decrement the current pixel counter.
              PixelCnt    <= PixelCnt - 1;
            
            -- Pixel 2           
            when 2 =>
              -- Anticipate the processing flag of the character width/height management array
              if (DblLine=2) then          
                -- Update on the last line
                if (LineCounter=9 and DH=INACTIF) or
                   (LineCounterDH=x"9" and DH=ACTIF and ToggleLine=ACTIF) then
                  UpdateTabDH <= ACTIF;
                --
                else
                  UpdateTabDH <= INACTIF;
                end if;
              --
              else
                UpdateTabDH <= INACTIF;
              end if;

            
              -- Decrement the double-width counter
              RVBPixel <= RVBPixel - 1;
              -- Decrement the current pixel counter.
              PixelCnt <= PixelCnt - 1;

            -- Pixel 1	
            when 1 =>
              -- Decrement the RGB pixel counter.
              if (DblWidth=INACTIF) then 
                RVBPixel <= RVBPixel - 1;
              end if;
  			  -- Decrement the current pixel counter.
			  PixelCnt <= PixelCnt - 1;

            -- PixelCnt=0, the data serialization is complete
            when others =>
              -- Update the R1, R2 and R3 data for the current mode
              if (DblWidth=INACTIF) or (RVBPixel=0) then
                CurrentR2     <= LatchR2; 
                UserDblHeight <= INACTIF;
                -- Reset the double-width flag
                EnDblWidth    <= INACTIF;
                -- Restart the double-width line counter
                RVBPixel      <= 7; 
              else
                -- Set the double-width flag
                EnDblWidth    <= ACTIF;
                -- Decrement the counter
                RVBPixel      <= RVBPixel - 1;
              end if;
				
              -- Disable the quadrichrome character
              if (LatchEnableQuad0=INACTIF) then
                LatchEnableQuad <= INACTIF;
              end if;
              LatchEnableQuad0<=INACTIF;
				
              -- Increment the character counter
              if (CntCaracters<39) then
                CntCaracters <= CntCaracters + 1;
              --
              else
                -- Request to stop the current line, it is finished
                StopCurrentLine40 <= ACTIF;
		  	  end if;
            
              if (DblWidth=INACTIF) or (RVBPixel=0) then  
                -- Update the color vectors for the quadrichrome user-defined characters
                if (LatchEnableQuad0=ACTIF) then
                  -- Build the Qgreen vector.
            QIns <= InsertVector(InsertMode, OverlayIn, x"FF"); -- quadrichrome: every dot is foreground
	              Qgreen(7 downto 6) <= QuadriColour3(1)&QuadriColour3(1);
                  Qgreen(5 downto 4) <= QuadriColour2(1)&QuadriColour2(1);
                  Qgreen(3 downto 2) <= QuadriColour1(1)&QuadriColour1(1);
                  Qgreen(1 downto 0) <= QuadriColour0(1)&QuadriColour0(1);
            
                  -- Build the Qblue vector.
                  Qblue(7 downto 6) <= QuadriColour3(2)&QuadriColour3(2);
                  Qblue(5 downto 4) <= QuadriColour2(2)&QuadriColour2(2);
                  Qblue(3 downto 2) <= QuadriColour1(2)&QuadriColour1(2);
                  Qblue(1 downto 0) <= QuadriColour0(2)&QuadriColour0(2);
            
                  -- Build the QRed vector.
                  QRed(7 downto 6) <= QuadriColour3(0)&QuadriColour3(0);
                  QRed(5 downto 4) <= QuadriColour2(0)&QuadriColour2(0);
                  QRed(3 downto 2) <= QuadriColour1(0)&QuadriColour1(0);
                  QRed(1 downto 0) <= QuadriColour0(0)&QuadriColour0(0);

                -- Update the Qgreen, Qblue and QRed color vectors
                else          
                  QIns <= InsertVector(InsertMode, OverlayIn, QROMFg); -- insert value of each dot
                  for count in 0 to 7 loop
                    --
                    if (QROM(count)=ACTIF) then
                      Qgreen(count) <= CaracterColour(1);
                      Qblue(count)  <= CaracterColour(2);
                      QRed(count)   <= CaracterColour(0);
                    --
                    else
                      Qgreen(count) <= BackGroundColour(1);
                      Qblue(count)  <= BackGroundColour(2);
                      QRed(count)   <= BackGroundColour(0);
                    end if;
                  end loop; 
                end if;
              end if;

              -- Restart the line counter
              PixelCnt <= 7;
              -- Latching of the complement signal.
              -- This delayed copy keeps the signal in phase with the
              -- cursor display signal
              -- DisplayCursor.
              LatchComplement <= Complement;
  		    end case;
		
	  	-- Character data is prefetched on Pulse40 phase 2 to ensure
        -- sufficient time for the data to be updated
        -- from the CharactersDecoder module.
        elsif (PixelCnt=1) and (CntPulse40=2) then
		  -- Management of the arrays used for double-width and/or double-height
          -- characters.
          if (UpdateTabDH=ACTIF) then
            -- Height/width array processing
            -- If the flag is set, it is set to INACTIVE
            if (CurrentR2(7 downto 6)="11") then
              TypeModeTab(0)  := ACTIF;
              EnableTypeTab_A := INACTIF;
            --   
            elsif (EnableTypeTab(CntCaracters_A)=ACTIF) then
              TypeModeTab(0)  := ACTIF;
              EnableTypeTab_A := INACTIF;
            -- Otherwise, the various modes are processed:
            -- only the double-height mode, alone or with double width, is kept
            elsif (DoubleHeight=ACTIF) then
              TypeModeTab(1 downto 0) := "11";
              EnableTypeTab_A         := ACTIF;
              ModeTypeTab_A           := not(DoubleWidth);
            end if;    
            
            -- User-defined character processing
            -- Column 0 uses index 39. Previously it used index 0, which is the
            -- index of column 1: with two double-height user characters in
            -- columns 0 and 1 (e.g. a double-width one), both toggles cancelled
            -- out and the upper half was displayed again on the second row.
            if (CntCaracters_B=0) then
              CntCaracters_B <= 39;
              if (UserEnableTypeTab(39)=ACTIF) then
                TypeModeTab(2)      := ACTIF;
                UserEnableTypeTab_A := INACTIF;
              -- Otherwise, the various modes are processed:
              -- only the double-height mode, alone or with double width, is kept
              elsif (DoubleHeight=ACTIF) then
                TypeModeTab(2)      := ACTIF;
                -- DH and DH+DW
                UserEnableTypeTab_A := ACTIF;
              end if; 
            --
            else
              CntCaracters_B <= CntCaracters_B-1;
              if (UserEnableTypeTab(CntCaracters_B-1)=ACTIF) then
                TypeModeTab(2)      := ACTIF;
                UserEnableTypeTab_A := INACTIF;
              -- Otherwise, the various modes are processed:
              -- only the double-height mode, alone or with double width, is kept
              elsif (DoubleHeight=ACTIF) then
                TypeModeTab(2)      := ACTIF;
                -- DH and DH+DW
                UserEnableTypeTab_A := ACTIF;
              end if;
            end if;              
          end if;
          
        -- Anticipation of the time-critical data processing
        elsif (PixelCnt=1) and (CntPulse40=3) then
          -- Anticipate the data to be processed, if
          -- the current character is not in double width (DblWidth) or
          -- has reached the end of doubling (EnDblWidth)
          if (DblWidth=INACTIF) or (EnDblWidth=ACTIF) then
            --
            if (LatchR2USerCaracter=ACTIF) then -- User-defined character
              R1 <= LatchQUser;
            --
            else
              R1 <= LatchR1;  
            end if;            
            R2 <= LatchR2; -- Attribute
            R3 <= LatchR3; -- Color
              
            -- Bit 1 of register R2, which controls the optional double-height attribute of the
            -- current character, is latched only when the character is of the standard type.
            if (UserDblHeight=INACTIF) then
              DblHeight <= LatchR2DblHeight; -- Double height
            --
            else
              DblHeight <=INACTIF;
            end if;
            -- Reverse video
            Negative <= N;
            -- Blink (the flash phase follows Negative in 40 columns)
            Blink        <= F;
            FlashReverse <= INACTIF;
          end if;
          -- Character counter + 1 for the double-height/width array address
          if (CntCaracters<39) then
            TabCntCntCaracters <= CntCaracters+1;
          -- The reset correctly initializes the double-height management array
          -- when the first character of a line is displayed
          else
            TabCntCntCaracters <= 0;
          end if;
		end if;
   
      --------------------------------------------------------------------------
      --        Update of internal variables and processing outside the       --
      --                     active display area.                             --
      --------------------------------------------------------------------------
      elsif (StopCurrentLine40=ACTIF) then
        -- Clear the StopCurrentLine40 signal
		StopCurrentLine40 <= INACTIF;
 		-- Reset the character counter
		CntCaracters <= 0;
		-- Reset the pixel counter
		RVBPixel <= 7; 

        if (DblLine=2) then
          -- Logical inversion for the character double-height clock generation
          ToggleLine <= not(ToggleLine);
          -- Scan line counters used for double-height character generation. Two counters are     
          -- implemented:                                                                         
          --                                                                                      
          -- The first counter generates standard double-height characters by incrementing the    
          -- scan line once every two display lines.                                              
          --                                                                                       
          -- The second counter generates double-height characters that are already defined as     
          -- double-height through register R2. In this mode, the scan line is incremented once    
          -- every four display lines. This operating mode is enabled when bit 7 of the MAT        
          -- register is set.          
          if (ToggleLine=ACTIF) then
            -- Reset the standard-mode character doubling counter
            if (LineCounterDH=x"9") then
              LineCounterDH <= x"0";
            else
              -- Increment the counter
              LineCounterDH <= LineCounterDH + 1;
            end if;
            
            -- Reset the MAT-register character doubling counter
            if (LineCounterDH(0)=ACTIF) then
              if (LineCounterDblMAT=x"9") then
                LineCounterDblMAT <= x"0";
              else
                -- Increment the counter
                LineCounterDblMAT <= LineCounterDblMAT + 1;
              end if;
            end if;
          end if;        
		end if;
        
        -- Reset the scan line counter when it reaches 9.
        if (LineCounter=x"9") and (DblLine=2) then
          LineCounter <= (others=>'0');
          DblLine     <= 0;
          -- Increment the display line counter.
          CurrentLine <= CurrentLine + 1;

          -- After displaying the service line, load the starting address of the
          -- second display line according to the YOR register value.
          -- Clear the character scaling vectors and associated counters.
          if (CurrentLine=x"0") then
            -- Clear the double-size flags when bit 7 of the MAT register is set.
            if (Internal_DH=ACTIF) then
              ModeTypeTab       <= ZeroValueFlgTab;
              EnableTypeTab     <= ZeroValueFlgTab;
              UserEnableTypeTab <= ZeroValueFlgTab;
            end if;
            -- Restart the double-height counters at the beginning of the bulk.
            -- Datasheet (BULK : MAT7) : the service row is displayed for 10 TV lines,
            -- then each bulk row buffer for 20 TV lines when MAT7 = 1. The first bulk
            -- row (YOR) must therefore start with its upper half. Without this reset,
            -- LineCounterDH was already at 5 and only the lower half of row YOR
            -- was displayed (the 80-column path, LineCounterDH80, was already right).
            -- LineCounterDH and LineCounterDblMAT must restart together: the latter
            -- must be at 0 or 5 at the start of each VRAM row (every 20 scan lines),
            -- otherwise R2-doubled characters under MAT7 are displayed as
            -- 3,4,0,1,2 / 8,9,5,6,7.
            -- Without MAT7, R2 double height only needs LineCounterDH at 0 or 5 at
            -- the start of each row, which remains true.
            ToggleLine        <= INACTIF;
            LineCounterDH     <= (others=>'0');
            LineCounterDblMAT <= (others=>'0');
            Int_DISP_VRAMAddr   <= YORAddress(9 downto 0); -- Position to the second display line.
        
          -- When bit 7 of the MAT register is set, increment the VRAM address only once every two scan lines.
          elsif (DH=ACTIF) and (LineCounterDH=x"04") then
            Int_DISP_VRAMAddr <= Int_DISP_VRAMAddr - FirstVRAMAdress;
            
          -- Prevent VRAM address overflow. The new address is set to the second
          -- VRAM display line, i.e. x"040".
          -- IMPORTANT IMPORTANT IMPORTANT IMPORTANT IMPORTANT IMPORTANT IMPORTANT --
          -- This test must remain after the one above to correctly generate
          -- the last double-height character before the roll-over occurs.
          elsif (Int_DISP_VRAMAddr=NineHundredNinetyNine) then
            Int_DISP_VRAMAddr <= "0000"&forty;
            
          -- Increment the VRAM address.
          else
            Int_DISP_VRAMAddr <= Int_DISP_VRAMAddr + 1;
          end if;               
 
 		-- Increment the scan line counter and subtract 39 from the current
 		-- VRAM address. This subtraction repositions the address to the
		-- beginning of the next display line.
		else
          Int_DISP_VRAMAddr <= Int_DISP_VRAMAddr - FirstVRAMAdress;
          if (DblLine=2) then
            LineCounter <= LineCounter + 1;
            DblLine     <= 0;
          --
          else
            DblLine     <= DblLine+1;
          end if;
		end if;
      end if;	
    end if;  
	--------------------------------------------------------------------------------------------------
    --                                                                                              --
    --                            Display routine in 80-column mode                                 --
    --                                                                                              --                                
    --------------------------------------------------------------------------------------------------
    if (Mode80=ACTIF) then
      -- Reset flag UpdateVRAM
      UpdateVRAM_i  <= INACTIF;
      -- VRAM addressing
      DISP_VRAMAddr <= Int_DISP_VRAMAddr;

      -- Generation of the current scan line index used to access the character ROM.         
      --                                                                                       
      -- When the DH flag (bit 7) of the MAT register is set, double-height characters are     
      -- enabled.                                                                              
      --                                                                                      
      -- UserLine80 is the scan line counter used for user-defined semi-graphic characters.    
      -- Its routing selects either the normal-height or the double-height character           
      -- representation.                                                                      
      --                                                                                       
      -- Double-height characters are disabled for the service line, i.e. the first display   
      -- line.
      if (DH=ACTIF) then
        Index      <= LineCounterDH80;
        UserLine80 <= LineCounterDH80;         
      -- Normal indexing
      else
        Index      <= LineCounter;
        UserLine80 <= LineCounter; 
      end if; 

      -- User-defined semi-graphic character handling.                                         
      --                                                                                       
      -- MSBUser80 selects the three most significant bits (B7..B5).                           
      -- LSBUser80 selects the three least significant bits (B4..B2).                        
      --                                                                                      
      -- A user-defined character is encoded as follows:                                      
      --                                                                                    
      -- R1 = 1 C6 C5 C4 C3 C2 C1 C0   --> Bit 7 set: user-defined character identifier.      
      -- R3 = A3 A2 A1 D -  -  -  -    --> Even columns.                                      
      -- R3 = -  -  -  - A3 A2 A1 D    --> Odd columns.                                      
      --                                                                                      
      -- Registers R1 and R3 define the pixels composing the character pattern.                
      -- The resulting character matrix is organized as follows:                               
      --                                                                                      
      -- C0 C0 C0 C1 C1 C1  --> Row 0                                                        
      -- C0 C0 C0 C1 C1 C1  --> Row 1                                                         
      -- C2 C2 C2 C3 C3 C3  --> Row 2                                                           
      -- C2 C2 C2 C3 C3 C3  --> Row 3                                                         
      -- C4 C4 C4 C5 C5 C5  --> Row 4                                                          
      -- C4 C4 C4 C5 C5 C5  --> Row 5                                                           
      -- C6 C6 C6 A1 A1 A1  --> Row 6                                                          
      -- C6 C6 C6 A1 A1 A1  --> Row 7                                                          
      -- A2 A2 A2 A3 A3 A3  --> Row 8                                                          
      -- A2 A2 A2 A3 A3 A3  --> Row 9                                                         
      --                                                                                      
      -- UserLine80 indexes MSBUser80 and LSBUser80 to generate the corresponding              
      -- character scan line.                                                                
      case UserLine80 is
        -- Rows 0,1
        when x"0"|x"1" =>
          MSBUser80 <= LatchR1(0);
          LSBUser80 <= LatchR1(1);
        -- Rows 2,3
        when x"2"|x"3" =>
          MSBUser80 <= LatchR1(2);
          LSBUser80 <= LatchR1(3);  
        -- Rows 4,5
        when x"4"|x"5" =>     
          MSBUser80 <= LatchR1(4);
          LSBUser80 <= LatchR1(5);
        -- Rows 6,7
        when x"6"|x"7" =>    
          MSBUser80 <= LatchR1(6);
          -- Column parity test
          if (ParityRow=EvenRow) then
            LSBUser80 <= LatchR3(5);
          -- Odd column
          else
            LSBUser80 <= LatchR3(1);
          end if;
        -- Rows 8,9
        when others =>
          -- Column parity test
          if (ParityRow=EvenRow) then
            MSBUser80 <= LatchR3(6);
            LSBUser80 <= LatchR3(7);
          -- Odd column
          else
            MSBUser80 <= LatchR3(2);
            LSBUser80 <= LatchR3(3);
          end if;
      end case;
      
      -- Color management for the semi-graphic characters
      -- R3 = A3 A2 A1 D -  -  -  -    --> Even columns
      -- R3 = -  -  -  - A3 A2 A1 D    --> Odd columns
      -- When bit 4 or bit 0 is ACTIVE, the second color is selected,
      -- otherwise the first one.
      if (ParityRow=EvenRow) and (LatchR3(4)=INACTIF) then
        ActiveColour80 <= FirstColour;
      -- Select the second color
      elsif (ParityRow=EvenRow) and (LatchR3(4)=ACTIF) then
        ActiveColour80 <= SecondColour;
      -- Select the first color
      elsif (ParityRow=OddRow) and (LatchR3(0)=INACTIF) then
        ActiveColour80 <= FirstColour;
      -- Select the second color
      elsif (ParityRow=OddRow) and (LatchR3(0)=ACTIF) then
        ActiveColour80 <= SecondColour;
      end if;

      -- Disable the user data fetch
      ReadQUser   <= INACTIF; 
      EnableBich  <= INACTIF;
      EnableQuad  <= INACTIF;
      EnableBandQ <= INACTIF;
      -- No reverse video in 80-column mode
      Negative   <= INACTIF;
      -- Fetch and store the first data to be processed
      -- just before the LimitDisplay signal is asserted.
      -- The first character to be processed starts on an even row.
      if (StartDisplay=ACTIF) and (CntPulse80=1) then 
        -- Step 0
        if (STATE=0) then
          -- The first useful row is the even one
          ParityRow <= EvenRow;
          -- Update the R1 and R3 data for routine n+1
		  LatchR1   <= QR1; 
        --  CurrentR3 <= QR3;
          LatchR3   <= QR3;
		  STATE     <= 1;
		-- Update registers R1, R2 and R3
        elsif (STATE=1) then
		  R1 <= QR1;
		  -- Insert attribute: the colour select attribute D picks I0 (DOR3) or I1
		  -- (DOR7), as it picks the colour (datasheet, figure 33).
		  Insert80 <= DORRegister(3);
		  if (EvenActiveCoulour=ACTIF) then
		    Insert80 <= DORRegister(7);
		  end if;
		  -- Only one attribute in 80-column mode: the G0 set underline
          -- Character underline and blink management
          -- The reverse attribute sets the flash phase (FlashReverse); reverse
          -- itself is done by swapping the colours of R3 below.
          if (UserCharacter80=INACTIF) then
            R2           <= "000"&EvenUnderline&"0001";
            Blink        <= EvenBlink;
            FlashReverse <= EvenReverseColour;
          -- No formatting is applied to user-defined characters.
		  else
            R2           <= x"01";   -- Underline disabled.
            Blink        <= INACTIF; -- Blink disabled.
            FlashReverse <= INACTIF;
		  end if;
          
          R3(7) <= INACTIF;
			 
          -- Update register R3
          if (EvenReverseColour=INACTIF and EvenActiveCoulour=INACTIF) then
            R3(6 downto 4) <= FirstColour;
            R3(2 downto 0) <= MarginColour;
          --
          elsif (EvenReverseColour=ACTIF and EvenActiveCoulour=INACTIF) then
            R3(6 downto 4) <= MarginColour;
            R3(2 downto 0) <= FirstColour;
          --
          elsif (EvenReverseColour=INACTIF and EvenActiveCoulour=ACTIF) then  
            R3(6 downto 4) <= SecondColour;
            R3(2 downto 0) <= MarginColour;
          --
          else
            R3(6 downto 4) <= MarginColour;
            R3(2 downto 0) <= SecondColour;          
          end if;
		  STATE <= 2;
		
		-- STATE2
		elsif (STATE=2) then
		  STATE <= 3;
				
		-- Update the Qgreen, Qblue and QRed color vectors.
        elsif (STATE=3) then
          -- Update the vectors
          if (UserCharacter80=INACTIF) then
            -- Standard character.
            QIns <= InsertVector(InsertMode, Insert80, QROM);    -- insert value of each dot
            for count in 0 to 7 loop
              if (QROM(count)=ACTIF) then
                Qgreen(count) <= CaracterColour(1);
                Qblue(count)  <= CaracterColour(2);
                QRed(count)   <= CaracterColour(0);
              --
              else
                Qgreen(count) <= BackGroundColour(1);
                Qblue(count)  <= BackGroundColour(2);
                QRed(count)   <= BackGroundColour(0);
              end if;
            end loop;
          -- User-defined character.
          else
            -- Process the MSB of the user-defined character.
            QIns <= InsertVector(InsertMode, Insert80, Fg80User); -- lit blocks are foreground
            for count in 5 to 7 loop
              -- When MSBUser80 is asserted, either the primary or secondary
              -- color is selected.
              if (MSBUser80=ACTIF) then
                Qgreen(count) <= ActiveColour80(1);
                Qblue(count)  <= ActiveColour80(2);
                QRed(count)   <= ActiveColour80(0);
              -- Otherwise, the margin color is used.
              else
                Qgreen(count) <= MarginColour(1);
                Qblue(count)  <= MarginColour(2);
                QRed(count)   <= MarginColour(0);
              end if;
            end loop;
            
            -- Process the LSB of the user-defined character.
            for count in 2 to 4 loop
              -- When LSBUser80 is asserted, either the primary or secondary
              -- color is selected.
              if (LSBUser80=ACTIF) then
                Qgreen(count) <= ActiveColour80(1);
                Qblue(count)  <= ActiveColour80(2);
                QRed(count)   <= ActiveColour80(0);
              -- Otherwise, the margin color is used.
              else
                Qgreen(count) <= MarginColour(1);
                Qblue(count)  <= MarginColour(2);
                QRed(count)   <= MarginColour(0);
              end if;
            end loop;
          end if;
		  -- Clear the StopCurrentLine80 signal.
	      StopCurrentLine80 <= INACTIF;
		  -- Latch the complement signal.
		  -- This delayed copy keeps the signal in phase with the
		  -- cursor display signal
		  -- DisplayCursor.
		  LatchComplement <= Complement;
        end if;  
        
 	  -- When LimitDisplay is asserted, the controller is within
	  -- the active display area. Processing starts when the
	  -- CntPulse80 counter reaches phase 3.
	  elsif (LimitDisplay=ACTIF) and (CntPulse80=1) then
        STATE <= 0;
        -- This routine retrieves the display data according to the
        -- parity of the current row. Register R1 points to the
        -- even-row characters, while register R2 points to the odd-row characters.
        case PixelCnt is    
          when 7 =>
            -- Increment the VRAM address and the character counter
            -- when the current row parity is odd.
            if (CntCaracters<39) and (ParityRow=OddRow) then
              Int_DISP_VRAMAddr <= Int_DISP_VRAMAddr + 1; 
            end if;
            -- Decrement the RGB pixel counter.
            RVBPixel <= RVBPixel - 1;
            -- Decrement the current pixel counter.
            PixelCnt <= PixelCnt - 1;

          -- At this stage, VRAM outputs QR1, QR2 and QR3 are available.
          -- When the parity is even, the character to be displayed is selected from R2.
          -- When the parity is odd, the character to be displayed is selected from R1.
          -- This register selection is intentionally reversed with respect to the parity,
          -- since it corresponds to the next character (n+1) to be displayed.
          when 5 =>
            if (ParityRow=EvenRow) then        
              LatchR1 <= QR2; -- Odd-row character data.
            --
            else
              LatchR1 <= QR1; -- Even-row character data.
            end if;
            LatchR3 <= QR3;   -- Color and attribute data.

            -- Decrement the RGB pixel counter.
            RVBPixel <= RVBPixel - 1;
            -- Decrement the current pixel counter.
            PixelCnt <= PixelCnt - 1;
         
          -- Update registers R1 and R2 in advance to compensate
          -- for the character ROM access latency.
          when 4 =>
            R1 <= LatchR1;
            -- Insert attribute of the column being prepared: DOR3 or DOR7 according to
            -- its colour select attribute D (datasheet, figure 33).
            if (ParityRow=OddRow) then
              if (EvenActiveCoulour=ACTIF) then
                Insert80 <= DORRegister(7);
              else
                Insert80 <= DORRegister(3);
              end if;
            else
              if (OddActiveCoulour=ACTIF) then
                Insert80 <= DORRegister(7);
              else
                Insert80 <= DORRegister(3);
              end if;
            end if;
            -- G0 underline and/or blink attribute for odd columns.
            -- FlashReverse carries the reverse attribute of the same column, which
            -- sets the flash phase (reverse itself is done in R3 below).
            if (ParityRow=OddRow and UserCharacter80=INACTIF) then
              R2           <= "000"&EvenUnderline&"0001";
              Blink        <= EvenBlink;
              FlashReverse <= EvenReverseColour;
            -- G0 underline and/or blink attribute for even columns.
            elsif (UserCharacter80=INACTIF) then
              R2           <= "000"&OddUnderline&"0001";
              Blink        <= OddBlink;
              FlashReverse <= OddReverseColour;
            -- No formatting is applied to user-defined characters.
            else
              R2           <= x"01";   -- Underline disabled.
              Blink        <= INACTIF; -- Blink disabled.
              FlashReverse <= INACTIF;
            end if;
   		 
            if (ParityRow=OddRow) then
              if (EvenReverseColour=INACTIF and EvenActiveCoulour=INACTIF) then
                R3 <= '0'&FirstColour&'0'&MarginColour;
              --
              elsif (EvenReverseColour=ACTIF   and EvenActiveCoulour=INACTIF) then
                R3 <= '0'&MarginColour&'0'&FirstColour;  
              --
              elsif (EvenReverseColour=INACTIF and EvenActiveCoulour=ACTIF) then  
                R3 <= '0'&SecondColour&'0'&MarginColour;
              --
              else				  
                R3 <= '0'&MarginColour&'0'&SecondColour;
              end if;
            --
            else
              if (OddReverseColour=INACTIF and OddActiveCoulour=INACTIF) then
                R3 <= '0'&FirstColour&'0'&MarginColour;
              --
              elsif (OddReverseColour=ACTIF   and OddActiveCoulour=INACTIF) then
                R3 <= '0'&MarginColour&'0'&FirstColour;  
              --
              elsif (OddReverseColour=INACTIF and OddActiveCoulour=ACTIF) then  
                R3 <= '0'&SecondColour&'0'&MarginColour;
              --
              else				  
                R3 <= '0'&MarginColour&'0'&SecondColour;
              end if;
            end if;
            -- Decrement the RGB pixel counter.
            RVBPixel <= RVBPixel - 1;
            -- Decrement the current pixel counter.
            PixelCnt <= PixelCnt - 1;
            
            -- Toggle the row parity.
            ParityRow <= not ParityRow;
  
          -- Restart the scan line sequence when PixelCnt reaches zero.
          when 2 =>
            -- Increment the character counter.
            if (CntCaracters<39) and (ParityRow=EvenRow) then
              CntCaracters <= CntCaracters + 1;
            end if;
            -- Assert the end-of-line flag.
            if (CntCaracters=39) and (ParityRow=EvenRow) then				  
              StopCurrentLine80 <= ACTIF;
            end if;
            -- Update the Qgreen, Qblue and QRed color vectors.
            if (UserCharacter80=INACTIF) then
              -- Standard character.
              QIns <= InsertVector(InsertMode, Insert80, QROM);    -- insert value of each dot
              for count in 0 to 7 loop
                if (QROM(count)=ACTIF) then
                  Qgreen(count) <= CaracterColour(1);
                  Qblue(count)  <= CaracterColour(2);
                  QRed(count)   <= CaracterColour(0);
                --
                else
                  Qgreen(count) <= BackGroundColour(1);
                  Qblue(count)  <= BackGroundColour(2);
                  QRed(count)   <= BackGroundColour(0);
                end if;
              end loop;
            -- User-defined character.
            else
              -- Process the MSB of the user-defined character.
              QIns <= InsertVector(InsertMode, Insert80, Fg80User); -- lit blocks are foreground
              for count in 5 to 7 loop
                -- When MSBUser80 is asserted, either the primary or secondary
                -- color is selected.
                if (MSBUser80=ACTIF) then
                  Qgreen(count) <= ActiveColour80(1);
                  Qblue(count)  <= ActiveColour80(2);
                  QRed(count)   <= ActiveColour80(0);
                -- Otherwise, the margin color is used.
                else
                  Qgreen(count) <= MarginColour(1);
                  Qblue(count)  <= MarginColour(2);
                  QRed(count)   <= MarginColour(0);
                end if;
              end loop;
              
               -- Process the LSB of the user-defined character.
              for count in 2 to 4 loop
                -- When LSBUser80 is asserted, either the primary or secondary
                -- color is selected.
                if (LSBUser80=ACTIF) then
                  Qgreen(count) <= ActiveColour80(1);
                  Qblue(count)  <= ActiveColour80(2);
                  QRed(count)   <= ActiveColour80(0);
                -- Otherwise, the margin color is used.
                else
                  Qgreen(count) <= MarginColour(1);
                  Qblue(count)  <= MarginColour(2);
                  QRed(count)   <= MarginColour(0);
                end if;
              end loop;
            end if;

            -- Reload the pixel counters.
            RVBPixel <= 7;       
            PixelCnt <= 7;
	  	    -- Latch the complement signal.
  	  	    -- This delayed copy keeps the signal in phase with the
	        -- cursor display signal
	        -- DisplayCursor.
            LatchComplement <= Complement;
          -- Decrement the pixel counters.
          when others =>
            RVBPixel <= RVBPixel - 1;
            PixelCnt <= PixelCnt - 1;
        end case;   

      -------------------------------------------------------------------------- 
	  -- Update internal variables and perform processing outside the          --
	  -- active display area.                                                  --
	  --------------------------------------------------------------------------
      elsif (StopCurrentLine80=ACTIF) then
        -- Clear the StopCurrentLine80 end-of-line flag.
 		StopCurrentLine80 <= INACTIF;
        -- Reset the pixel counter.
        RVBPixel <= 7;
		-- Reset the character counter.
		CntCaracters <= 0;   
        
        -- Character scaling is not applied to the service line.
        -- Only display lines greater than zero support double-height characters.
        if (DblLine=2) and (DH=ACTIF) then
          -- Toggle the PixelCnt80 clock generation.
          ToggleLine <= not(ToggleLine);
          if (ToggleLine=ACTIF) then
            -- Increment the scan line counters for double-height characters in 80-column mode.
            -- Reset the standard double-height counter.
            if (LineCounterDH80=x"9") then
              LineCounterDH80 <= (others=>'0');
            -- Increment the standard double-height counter.
            else
              LineCounterDH80 <= LineCounterDH80 + 1;
            end if;
          end if;
		end if;
       
        -- Reset the scan line counter when it reaches 9.
        if (LineCounter=x"9") and (DblLine=2) then
          LineCounter <= (others=>'0');
          DblLine     <= 0;
          -- Increment the display line counter.
          CurrentLine <= CurrentLine + 1;
  
          -- After displaying the service line, load the starting address of the
          -- second display line according to the YOR register value.
          if (CurrentLine=x"0") then
            Int_DISP_VRAMAddr <= YORAddress(9 downto 0); -- Position to the second display line.
        
          -- When bit 7 of the MAT register is set, increment the VRAM address only once every two scan lines.
          elsif (DH=ACTIF) and (LineCounterDH80=x"04") then
            Int_DISP_VRAMAddr <= Int_DISP_VRAMAddr - FirstVRAMAdress;
            
          -- Prevent VRAM address overflow. The new address is set to the second
          -- VRAM display line, i.e. x"040".
          -- IMPORTANT IMPORTANT IMPORTANT IMPORTANT IMPORTANT IMPORTANT IMPORTANT --
          -- This test must remain after the one above to correctly generate
          -- the last double-height character before the roll-over occurs.
          elsif (Int_DISP_VRAMAddr=NineHundredNinetyNine) then
            Int_DISP_VRAMAddr <= "0000"&forty;
              
          -- Increment the VRAM address.
          else
            Int_DISP_VRAMAddr <= Int_DISP_VRAMAddr + 1;
          end if;  
        -- Increment the scan line counter and subtract 39 from the current
        -- VRAM address. This subtraction repositions the address to the
        -- beginning of the next display line.
        else
          Int_DISP_VRAMAddr <= Int_DISP_VRAMAddr - FirstVRAMAdress;
          if (DblLine=2) then
            LineCounter <= LineCounter + 1;
            DblLine <= 0;
          else
            DblLine <= DblLine+1;
          end if;
        end if;
      end if;
    end if;	
    
  end if;
end process;

-- Logical OR for the Command backup 
MOVE_BUFFER <= Command(1) or Command(0);

-- Address Strobe falling edge pulse
fAS <= ACTIF when(Sr_AS="10") else
       INACTIF;
 
-- Data Strobe falling edge pulse      
fDS <= ACTIF when(Sr_DS="10") else
       INACTIF;
       
-- RW Strobe falling edge pulse      
fRW <= ACTIF when(Sr_RW="10") else
       INACTIF;
       
---------------------------------------------------------------------------------------------------------------------------
--                                                                                                                       --
--                                                 Command Processor                                                     --
--                                                                                                                       --
--                                                                                                                       --
-- Module : Microprocessor Interface & Command Processor                                                                 --
--                                                                                                                       --
-- Description:                                                                                                          --
--                                                                                                                       --
-- This module implements the EF9345 microprocessor interface and command execution logic.                               --
--                                                                                                                       --                                                                                                                       --
--  Diagram process                                                                                                      --
--                                                                                                                       --
--                              +--------------------------------------------------+                                     --
--                              |               EF9345                             |                                     --
--                              |                                                  |                                     --
--                              | +----------------------+                         |                                     --
--                              | | Host Interface       |                         |                                     --
--                              | |  AS                  |                         |                                     --
--                              | |  DS                  |                         |                                     --
--                              | |  AD Bus              |                         |                                     --
--                              | |  Register Access     |                         |                                     --
--                              | +----------+-----------+                         |                                     --
--                              |            |                                     |                                     --
--                              |            v                                     |                                     --
--                              | +----------------------+                         |                                     --
--                              | | Command Engine       |                         |                                     --
--                              | |  Decode              |                         |                                     --
--                              | |  Execute             |                         |                                     --
--                              | |  Flags               |                         |                                     --
--                              | |  Pointer Update      |                         |                                     --
--                              | +----------+-----------+                         |                                     --
--                              |            |                                     |                                     --
--                              |            v                                     |                                     --
--                              | +----------------------+                         |                                     --
--                              | | VRAM BUFFER          |                         |                                     --
--                              | | BLOC0 : $0000..$03E7 |                         |                                     --
--                              | | BLOC1 : $03E8..$07CF |                         |                                     --
--                              | | BLOC2 : $07D0..$0BB7 |                         |                                     --
--                              | | BLOC3 : $0BB8..$0F9F |                         |                                     --
--                              | | BLOC4 : $0FA0..$1387 |                         |                                     --
--                              | | BLOC5 : $1388..$176F |                         |                                     --
--                              | | BLOC6 : $1770..$1B57 |                         |                                     --
--                              | | BLOC7 : $1B58..$1FFF |                         |                                     --
--                              | +----------+-----------+                         |                                     --
--                              +--------------------------------------------------+                                     --
--                                                                                                                       --
--  Command table                                                                                                        --   
--                                                                                                                       --  
-- +----------------------------+------+----------+-----------+---------------+-------------+--------+-------+------+    --
-- | Command                    |Memo  | Code     | Parameter | Status        | Arguments   | Ptr    | Write | Read |    --
-- |                            |      |76543210  |           |AL LXm LXa R17 |R1 R2 R3     |R4 R5   | Time  | Time |    --
-- +----------------------------+------+----------+-----------+---------------+-------------+--------+-------+------+    --
-- | Indirect                   | IND  |1000      |R/W r      |0  0   0   0   |D  -  -      |-  - MP | 2     | 3.5  |    --
-- | 40 Char - 24 bits          | KRF  |0000      |R/W 00I    |X  X   0   0   |C  B  A      |-  - MP | 4     | 7.5  |    --
-- | 40 Char - 16 bits          | KRG  |0000      |R/W 01I    |X  X   0   0   |A* B* W      |-  - MP | 5.5   | 7.5  |    --
-- | 80 Char - 8 bits           | KRC  |0100      |R/W 00I    |X  X   0   0   |C  -  -      |-  - MP | 9     | 9.5  |    --
-- | 80 Char -12 bits           | KRL  |0101      |R/W 00I    |X  X   0   0   |C  -  A      |-  - MP |12.5   |11.5  |    --
-- | 40 Char Variable           | KRV  |0010      |R/W 00I    |X  X   X   X   |C  B  A      |- XF MP |3+3+j  |3.5+6j|    --
-- | Expansion                  | EXP  |0110      |0000       |X  0   X   0   |C  B  A      |PW XFMP |<247   |  -   |    --
-- | Compression                | CMP  |0111      |0000       |X  0   X   0   |C  B  A      |PW XFMP |<402   |  -   |    --
-- | Expanded Characters        | KRE  |0001      |R/W 00I    |X  X   0   0   |C  B  A      |PW - MP | 4     | 7.5  |    --
-- | Byte                       | OCT  |0011      |R/W p0I    |X  X   X   0   |D  -  -      |AP MP   | 4     | 4.5  |    --
-- | Move Buffer                | MVB  |1101      |ssaa       |0  0   0   0   |W  -  -      |AP MP   |2+4n   |  -   |    --
-- | Move Double Buffer         | MVD  |1110      |ssaa       |0  0   0   0   |W  -  -      |AP MP   |2+8n   |  -   |    --
-- | Move Triple Buffer         | MVT  |1111      |ssaa       |0  0   0   0   |W  -  -      |AP MP   |2+12n  |  -   |    --
-- | Clear Page 24 bits         | CLF  |0000      |0101       |X  X   0   0   |C  B  A      |-  - MP |<4700  |  -   |    --
-- | Clear Page 16 bits         | CLG  |0000      |0111       |X  X   0   0   |A* B* W      |-  - MP |<5800  |  -   |    --
-- | Vertical Sync Mask Set     | VSM  |1001      |1001       |0  0   0   0   |-  -  -      |-  - -  | 1     |  -   |    --
-- | Vertical Sync Mask Reset   | VRM  |1001      |0101       |-  -   -   -   |-  -  -      |-  - -  | 1     |  -   |    --
-- | Increment Y                | INY  |1011      |0000       |0  0   0   0   |-  -  -      |-  Y -  | 2     |  -   |    --
-- | No Operation               | NOP  |1001      |0001       |-  -   -   -   |-  -  -      |-  - -  | 1     |  -   |    --
-- +----------------------------+------+----------+-----------+---------------+-------------+--------+-------+------+    --
--                                                                                                                       --  
-- NOTICE:                                                                                                               --
-- The EF9345 status flags are cleared at the beginning of every command execution. Table 4 indicates which flags may    -- 
-- subsequently be updated by the current command, rather than which flags retain their previous value.                  --
--                                                                                                                       --
-- Features:                                                                                                             --  
--   Implements the Microprocessor Access Commands interface.                                                            --  
--   Manages the internal registers R0 to R7.                                                                            -- 
--   Decodes and executes the supported EF9345 commands.                                                                 --
--   Controls the private VRAM organization divided into eight memory banks.                                             --
--   Handles internal pointers, status flags and command sequencing.                                                     --
--                                                                                                                       --  
-- Supported Commands:                                                                                                   --  
--                                                                                                                       --  
--   IND : Indirect register access and command processing.                                                              -- 
--   VSM : Enable Vertical Blanking (VBLANK) masking.                                                                    -- 
--   VRM : Disable VBLANK masking. Status bit S2 reflects the VBLANK state.                                              -- 
--   CLF : Clear a 24-bit VRAM page using the values pointed to by R1.                                                   -- 
--   CLG : Clear a 16-bit VRAM page using the values pointed to by R1.                                                   -- 
--   KRF : Read or write a character in 24-bit or 16-bit format  (40-column mode).                                       -- 
--   KRL : Read or write a character in 12-bit format (80-column mode).                                                  -- 
--   OCT : Read or write one byte in the private memory.                                                                 -- 
--   MVB : Copy a single memory buffer.                                                                                  -- 
--   MVD : Copy a double memory buffer.                                                                                  -- 
--   MVT : Copy a triple memory buffer.                                                                                  -- 
--   INY : Increment the Y pointer.                                                                                      -- 
--   NOP : No operation.                                                                                                 -- 
--                                                                                                                       -- 
-- Unsupported commands:                                                                                                 --
--   KRC : 80-column, 8-bit format                                                                                       --
--   KRV : Variable format                                                                                               --
--   CMP : Memory compression                                                                                            --
--   EXP : Memory expansion                                                                                              --
--                                                                                                                       -- 
-- These commands are currently not implemented as they are not known                                                    --
-- to be used by existing Alice, VG5000 or common EF9345 software.                                                       --                                                  
-- The implementation follows the original EF9345 hardware behavior,                                                     --
-- including the AS/DS bus protocol, register management, status flag                                                    -- 
-- updates and command execution sequence.                                                                               -- 
---------------------------------------------------------------------------------------------------------------------------
process(Clk, DS, AS, CS_n, RW, AddressRegister, ExecCommand,
        DblLine, LineCounter, CurrentLine, MAE, PixelCnt)

begin
  if Rising_edge(Clk) then
    -- Enable of the microprocessor interface and command engine.
    -- ClkDiv2_3 is a 2-bit counter incremented at each Clk edge; its bit 1 is
    -- set for two consecutive periods out of four. The process therefore runs
    -- on 2 Clk periods out of 4 at 130 MHz (65 million activations per second,
    -- grouped in pairs).
    if(ClkDiv2_3(1)=ACTIF) then
      -- AS Shift register
      Sr_AS <= Sr_AS(0)&AS;   
      
      -- DS Shift register
      Sr_DS <= Sr_DS(0)&DS;  
      
      -- RW Shift register
      Sr_RW <= Sr_RW(0)&RW; 
      
      -- Motorola or intel microprocessor
      if(MCUType=Intel) then
        fData <= fDS or fRW;    
      --
      else
        fData <= DS;     
      end if; 
  
      -- The VRAMs are in read mode by default
      RW_VRAM <= "000"; 
      -- Update of the Sync vertical synchronization flag.
      -- If the VsyncRd flag is set, Sync is always zero.
      -- The VSM and VRM commands enable or disable VsyncRd.
      if (VsyncRd=ACTIF) then
        Sync <= INACTIF; 
      -- It is set when the first pixel is displayed, and cleared after the last one.
      elsif (LineCounter=x"0") and (CurrentLine=0) and (DblLine=0) then
        -- Set the vertical synchronization flag
        Sync <= ACTIF;
      -- Wait for the end of the display and clear the Sync flag
      elsif (LineCounter=x"9") and (CurrentLine=24) and (DblLine=2) then
        Sync <= INACTIF;
      --
      else
        null;
      end if;

      -- Busy seen by the microprocessor during the row boundaries (CmdSuspend).
      -- A command started (CmdExec) or still running (Busy) in the window keeps
      -- the Busy bit read in STATUS at 1 until the end of the window, as the
      -- suspended EF9345 does. The command itself is executed at once, as
      -- before: the VG5000 ROM writes R6/R7 before testing Busy ($018C) and
      -- refreshes the service row without testing it ($00D3), and its frame
      -- interrupt falls inside the displayed rows on this board.
      if (CmdSuspend=INACTIF) then
        BusyHold <= INACTIF;
      elsif (CmdExec=ACTIF) or (Busy=ACTIF) then
        BusyHold <= ACTIF;
      end if;

      -- The falling edge of AS latches to AD(0:7) bus state
      -- and CS signal into the temporary A address register (Figure 36).
      --  A(0:2) = i   : This register index designates one out of 8 direct access registers Ri.
      --  A3 = XQR     : This is the execution request bit.
      --  A(4:7) = ASN : This is the Auto-Selection Nibble
      --  A8 = LCS     : This is the latched value of CS input pin.
      --  EF9345 is selected when the following condition is met : ASN = 2(Hexa) and LCS = 0.
      -- Therefore, EF9345 is mapped in the hexadecimal microprocessor addressing space form XX20 to XX2F.
      -- (EF9345 doc page 33)
      if (fAS=ACTIF) then
        -- Save DS signal to check MCU type interface
        MCUType <= DS;
        -- CS state is latched
        LCS <= CS_n;
        -- ASN test
        if(data_in(7 downto 4)=ASN_2X) then
          ASN             <= ACTIF;
          AddressRegister <= data_in(2 downto 0);
          CmdExecEnabled  <= data_in(3);
        --
        else
          ASN             <= INACTIF;
        end if;
        RW_Register <= INACTIF;
      end if;
      -- The execution of any command starts at the
      -- trailing edge of DS when (and only when) :
      -- EF9345 has been selected,
      -- XQR has been set,
      -- at the previous AS falling edge.  (EF9345 doc page 35)
      --
      -- When this input is strobed high by AS, the output buffers are selected
      -- while DS is low for a read cycle (R/W = 1).
      -- In write cycle, data present on AD(0:7) lines are strobed by R/W low
      -- When this input is strobed low by AS, R/W gives the direction of data
      -- transfer on AD(0:7) bus. DS high strobes the data to be written during
      -- a write cycle (R/W = 0) or enables the output buffers during a read
      -- cycle (R/W = 1) (EF9345 doc page 2)
      if(fData=ACTIF) and (LCS=INACTIF) and (ASN=ACTIF)  then
        AD_Latched  <= data_in;  
        RW_Register <= ACTIF;
      --   
      else
        RW_Register <= INACTIF;
      end if;
  
      -- Write register
      if (RW=INACTIF and RW_Register=ACTIF) then
        case AddressRegister is
          -- Save R0 register
          when AddressR0 =>
            R0Register <= AD_Latched;
          -- Save R1 register
          when AddressR1 =>
            R1Register <= AD_Latched;
          -- Save R2 register
          when AddressR2 =>
            R2Register <= AD_Latched;
          -- Save R3 register
          when AddressR3 =>
            R3Register <= AD_Latched;
          -- Save R4 register
          when AddressR4 =>
            R4Register <= AD_Latched;
          -- Save R5 register
          when AddressR5 =>
            R5Register <= AD_Latched;
          -- Save R6 register
          when AddressR6 =>
            R6Register <= AD_Latched;
          -- Save R7 register
          when others =>
            R7Register <= AD_Latched;
        end case;
        -- Command flag ?
        -- Intel bus: one write per cycle (WR edge), the command starts here.
        -- Motorola bus: DS is read as a level, so this branch runs at every
        -- activation while DS is high; the command is started once, on the
        -- trailing edge of DS (see below).
        if (MCUType=Intel) then
          CmdExec <= CmdExecEnabled;
        end if;
      end if;
      
      -- Read register
      if (RW=ACTIF and RW_Register=ACTIF) then
        case AddressRegister is
          when AddressR0 =>
            -- R0 register reading
            if (CmdExecEnabled=ACTIF) then
              -- Command started here on the Intel bus only (see the
              -- trailing edge of DS below for the Motorola bus).
              if (MCUType=Intel) then
                CmdExec      <= ACTIF;
              end if;
              -- Reading STATUS with XQR = 1 is effective (datasheet, page 35,
              -- note 3): the real status is returned, i.e. the Busy bit of the
              -- previous command, and the command in R0 is (re)started. Busy
              -- was previously forced to 1 here: a program that polls R0 with
              -- XQR until Busy = 0 (Mission Omega, VG5000) never left its loop.
              Data_Out       <= (Busy or BusyHold)&StatuRegister(6 downto 0);
            else
              Data_Out       <= (Busy or BusyHold)&StatuRegister(6 downto 0);
            end if;
          -- R1 register reading
          when AddressR1 =>
            Data_Out <= R1Register;
          -- R2 register reading
          when AddressR2 =>
            Data_Out <= R2Register;
          -- R3 register reading
          when AddressR3 =>
            Data_Out <= R3Register;
          -- R4 register reading
          when AddressR4 =>
            Data_Out <= R4Register;
          -- R5 register reading
          when AddressR5 =>
            Data_Out <= R5Register;
          -- R6 register reading
          when AddressR6 =>
            Data_Out <= R6Register;
          -- R7 register reading
          when others =>
            Data_Out <= R7Register;
        end case;
      end if;

      -- Motorola bus: the command starts on the trailing edge of DS
      -- (datasheet, notes on command execution, point 1), once per bus cycle,
      -- after the last register write made while DS was high. fDS is the
      -- falling edge of DS seen by the Sr_DS shift register. Starting it at
      -- every activation while DS is high would run INY several times.
      if (MCUType=Motorola) and (fDS=ACTIF) and (LCS=INACTIF) and (ASN=ACTIF) and
         (CmdExecEnabled=ACTIF) then
        CmdExec <= ACTIF;
      end if;

      ---------------------------------------------
      --  FSM=EXIT_CMD, finished command         --
      ---------------------------------------------
      if (MAE=EXIT_CMD) then
        RW_VRAM     <= "000"; -- Switching to read mode
        Busy        <= INACTIF;
        ExecCommand <= INACTIF; 
        MAE         <= STEP0;
          
      -----------------------------------------------------
      -- FSM=INCR7, increment pointer R7                 --
      -- and set the overflow flag Al                    --
      -----------------------------------------------------
      elsif (MAE=INCR6R7) then
        -- Check for overflow
        -- If R7_Bit5_0 >= 39, then R7_Bit5_0 = 0
        if (R7_Bit5_0>="100111") then
          R7_Bit5_0 <= "000000";
          -- Set LXm (overflow of buffer R7) 
          LXm <= ACTIF;
          -- Set Al (overflow of buffer R7 due to auto-increment)
          Al  <= ACTIF;
          -- Check for overflow
          -- If R6_Bit4_0 = 31 (all bits high), then R6_Bit4_0 = 8
          if (R6_Bit4_0="11111") then
            R6_Bit4_0 <= "01000";
          else
            -- Increment the R6 pointer
            R6_Bit4_0 <= R6_Bit4_0 + 1;
          end if;
        --
        else
          -- Increment R7
          R7_Bit5_0 <= R7_Bit5_0 + 1;
        end if;
        RW_VRAM     <= "000"; -- Switch to read mode
        Busy        <= INACTIF;
        ExecCommand <= INACTIF;  
        MAE         <= STEP0;  -- Exit
          
      -----------------------------------------------------
      -- FSM=INCR7, increment pointer R7                 --
      -- and set the overflow flag Al                    --
      -----------------------------------------------------
      elsif (MAE=INCR7) then
        -- Check for overflow
        -- If R7_Bit5_0 >= 39, then R7_Bit5_0 = 0
        if (R7_Bit5_0>="100111") then
          R7_Bit5_0 <= "000000";
          -- Set LXm (overflow of buffer R7)
          LXm <= ACTIF;
          -- Set Al (overflow of buffer R7 due to auto-increment)
          Al  <= ACTIF;
        --
        else
          -- Increment R7
          R7_Bit5_0 <= R7_Bit5_0 + 1;
        end if;
        RW_VRAM     <= "000"; -- Switch to read mode
        Busy        <= INACTIF;
        ExecCommand <= INACTIF; 
        MAE         <= STEP0;  -- Exit
   
      ----------------------------------------------------- 
      -- FSM=INCR5, increment pointer R5                 --
      -- and set the overflow flag Al                    --
      -----------------------------------------------------
      elsif (MAE=INCR5) then
        -- Check for overflow
        -- If R5_Bit5_0 >= 39, then R5_Bit5_0 = 0
        if (R5_Bit5_0>="100111") then
          R5_Bit5_0 <= "000000";
          -- Set LXm (overflow of buffer R5)
          LXa <= ACTIF;
          -- Set Al (overflow of buffer R5 due to auto-increment)
          Al  <= ACTIF;
        else
          -- Increment R5
          R5_Bit5_0 <= R5_Bit5_0 + 1;
        end if;
        RW_VRAM     <= "000"; -- Switch to read mode
        Busy        <= INACTIF;
        ExecCommand <= INACTIF;  
        MAE         <= STEP0;  -- Exit
          
      ------------------------------------------------------------------------------------------
      -- FSM = KRLINCR7: R7 pointer increment in 80-column mode.                              --
      --                                                                                      --
      -- The ParityColumn signal selects whether the current access targets an even or odd    --
      -- column.                                                                              --
      --                                                                                      --
      -- The VRAM is organized into 1024-byte blocks.                                         --
      -- Register R1 points to the first VRAM block, which stores data for even columns.      --
      -- Register R2 points to the second VRAM block, which stores data for odd columns.      --
      -- The third VRAM block is dedicated to character attributes and color information.     --
      --                                                                                      --
      -- ParityColumn corresponds to the parity of bit 7 of the R7 pointer.                   --
      -- A logic high indicates an odd-column access, while a logic low indicates an          --
      -- even-column access.                                                                  --
      --                                                                                      --
      -- When ParityColumn indicates an even column, only the parity is toggled so that the   --
      -- next access targets the corresponding odd column.                                    --
      --                                                                                      --
      -- When ParityColumn indicates an odd column, the parity is toggled and the R7 pointer  --
      -- is incremented so that the next access targets the following even column.            --
      ------------------------------------------------------------------------------------------
      elsif (MAE=KRLINCR7) then
        -- Toggle the parity
        ParityColumn <= not ParityColumn;
        -- Even parity processing
        if (ParityColumn=OddColumn) then
          -- Check for overflow
          -- If R7_Bit5_0 >= 39, then R7_Bit5_0 = 0
          if (R7_Bit5_0>="100111") then
            R7_Bit5_0 <= "000000";
            -- Set LXm (overflow of buffer R7)
            LXm <= ACTIF;
            -- Set Al (overflow of buffer R7 due to auto-increment)
            Al  <= ACTIF;
          --
          else
            -- Increment R7
            R7_Bit5_0 <= R7_Bit5_0 + 1;
          end if;
        end if;			 
        RW_VRAM     <= "000"; -- Switch to read mode
        Busy        <= INACTIF; 
        ExecCommand <= INACTIF;  
        MAE         <= STEP0;   -- Exit
           
      ---------------------------------------------------------------------------------------
      -- A command is pending execution when the ExecCommand signal is asserted.           --
      -- Commands are executed only during the non-display periods in order to avoid       --
      -- READ/WRITE access collisions in the VRAM.                                         --
      ---------------------------------------------------------------------------------------
      -- The command steps are NOT suspended at the row boundaries: only the
      -- Busy bit read by the microprocessor is held (BusyHold). Freezing the
      -- steps (15/11) broke the VG5000 ROM display (see BusyHold).
      elsif (ExecCommand=ACTIF) and (UpdateVRAM=ACTIF) then
        -- Command decoder
        case CurrentCmd_i is
          ------------------------------------------------------------------------------------
          --                        CLF/CLG Command                                         --
          -- CLF ($05): 24-bit page fill. Repeats KRF (write + auto-increment):            --
          --            R1, R2 and R3 are written at each position.                         --
          -- CLG ($07): 16-bit page fill. Repeats KRG (write + auto-increment):            --
          --            only R1 and R2 are written; R3 is a working register (W).          --
          --                                                                                --
          -- Datasheet (Table 4, note 4, page 36): the command repeats KRF or KRG with Y   --
          -- incrementation when X overflows; when the last position of a row is reached, --
          -- Y is incremented and the process starts again on the next row.               --
          --                                                                                --
          -- No end condition: the command never stops by itself. After the last row      --
          -- (R6 = 31) the fill goes on from row 8, and Busy stays set until a new        --
          -- command written with XQR aborts it (datasheet, notes on command execution,  --
          -- point 3). This is how SGS-Thomson uses it in the EF9345 application note     --
          -- (page 34, MPFILL routine): MP = (0, 0), CLF, wait about 15 ms, then a NOP    --
          -- "to abort CLF". The "< 4700 us" of the datasheet is the time of one pass.    --
          -- The Alice ROM uses the same scheme with its non-stop MVT copy.               --
          --                                                                                --
          -- Sequence for each position (each step waits for UpdateVRAM):                 --
          --   STEP0, STEP1 : wait for MP (X, Y, BlockPointer) to be up to date            --
          --   STEP2        : write (3 banks for CLF, 2 banks for CLG)                     --
          --   STEP3        : write in progress                                            --
          --   STEP4        : LXm/AL, increment of R7 (and R6)                             --
          ------------------------------------------------------------------------------------
          when CMD_CLF_i =>
            case MAE is
              when STEP0 =>
                RW_VRAM <= "000";
                MAE     <= STEP1;
              --
              when STEP1 =>
                MAE     <= STEP2;
              --
              when STEP2 =>
                SaveMCUData1 <= R1ClearCmd; -- C (CLF) or A* (CLG)
                SaveMCUData2 <= R2ClearCmd; -- B (CLF) or B* (CLG)
                SaveMCUData3 <= R3ClearCmd; -- A (CLF only)
                -- CLF writes three banks, CLG only two
                if (CurrentCommand(1)=CLF) then
                  RW_VRAM <= "111";
                else
                  RW_VRAM <= "011";
                end if;
                MAE <= STEP3;
              --
              when STEP3 =>
                MAE <= STEP4;
              --
              when others =>
                -- Last position of the row (X = 39): LXm and AL are set, since an
                -- increment always follows the access (datasheet, status bits S5/S6).
                if (R7_Bit5_0>="100111") then
                  R7_Bit5_0 <= "000000";
                  LXm       <= ACTIF;
                  AL        <= ACTIF;
                  -- Last row of the page: R6 wraps from 31 to 8, as for any Y
                  -- increment, and the fill goes on (Busy stays set).
                  if (R6_Bit4_0="11111") then
                    R6_Bit4_0 <= "01000";
                    MAE       <= STEP0;
                  -- Next row
                  else
                    R6_Bit4_0 <= R6_Bit4_0 + 1;
                    MAE       <= STEP0;
                  end if;
                -- Next position in the row
                else
                  R7_Bit5_0 <= R7_Bit5_0 + 1;
                  MAE       <= STEP0;
                end if;
            end case;
               
          ---------------------------------------------------------------------------------
          --                        KRF/KRG Command                                      --
          -- KRG writes a character in 24-bit mode using registers R1, R2 and R3.        --
          -- The character is fully defined by its code, attributes and colors.          --
          -- KRF operates identically, except that it uses the 16-bit format             --
          -- and therefore only uses registers R1 and R2.                                --
          -- These commands are used in 40-column mode.                                  --
          -- Registers R1, R2 and R3 define the character attributes.                    --
          -- The command supports both write and read operations.                        --
          ---------------------------------------------------------------------------------
          when CMD_KRF_i =>
            -- Read mode
            if (ReadWriteCmd=ACTIF) then
              -- Read R1
              -- Read R2
              -- Read R3
              case MAE is
                when STEP0 =>
                  -- Wait one cycle since the VRAM is synchronous
                  RW_VRAM <= "000"; -- Read mode
                  MAE     <= STEP1;
                --  
                when STEP1 =>
                  MAE     <= STEP2;
                  -- LXm: the main pointer holds X = 39 before a possible increment
                  -- (datasheet, status bit S5), even without auto-increment.
                  -- AL is set by INCR7 when the increment takes place.
                  if (R7_Bit5_0="100111") then
                    LXm <= ACTIF;
                  end if;
                --
                when others =>
                  R1Register <= ReadMCUData1; -- Fetch R1
                  R2Register <= ReadMCUData2; -- Fetch R2
                  -- KRF/KRG command?
                  if (CurrentCommand(1)=KRF) then
                    R3Register <= ReadMCUData3; -- Fetch R3
                  end if;
                  -- Auto-increment required?
                  if (IncPointer=ACTIF) then                
                    MAE <= INCR7; 
                  --
                  else
                    MAE <= EXIT_CMD;
                  end if;
              end case;

            -- Write the data
            else
              case MAE is
                when STEP0 =>
                  -- Write R1
                  -- Write R2
                  -- Write R3
                  SaveMCUData1 <= R1Register; -- Fetch the R1 data
                  SaveMCUData2 <= R2Register; 
                  -- KRF/KRG command?
                  if (CurrentCommand(1)=KRF) then
                    SaveMCUData3 <= R3Register; 
                    -- Write
                    RW_VRAM <= "111";
                  --
                  else
                    RW_VRAM <= "011";
                  end if;
                  MAE <= STEP1;
                --
                when STEP1 =>
                  MAE <= STEP2;
                  -- LXm: the main pointer holds X = 39 before a possible increment
                  -- (datasheet, status bit S5), even without auto-increment.
                  -- AL is set by INCR7 when the increment takes place.
                  if (R7_Bit5_0="100111") then
                    LXm <= ACTIF;
                  end if;
                --
                when others =>
                  -- Auto-increment required?
                  if (IncPointer=ACTIF) then                
                    MAE <= INCR7; 
                  else
                    MAE <= EXIT_CMD;
                  end if;  
              end case; 
            end if;
          
          --------------------------------------------------------------------------------        
          --                           KRL Command                                      --
          -- Writes a character in 12-bit format for 80-column mode.                    --
          -- Registers R1 and R3 are used to define the character code and its colors.  --
          -- The command supports both write and read operations.                       --
          --------------------------------------------------------------------------------
          when CMD_KRL_i =>
            -- Read R1
            -- Read R2
            -- Read R3
            case MAE is
              when STEP0 =>
                -- Wait one cycle since the VRAM is synchronous
                RW_VRAM <= "000"; -- Read mode
                MAE     <= STEP1;
              --
              when STEP1 =>
                MAE     <= STEP2;
                -- LXm: the main pointer holds X = 39 before a possible increment
                -- (datasheet, status bit S5), even without auto-increment.
                -- In 80 columns, AL is set by KRLINCR7 only when X actually
                -- wraps, i.e. after the odd column.
                if (R7_Bit5_0="100111") then
                  LXm <= ACTIF;
                end if;
              --
              when STEP2 =>
                -- Read mode
                if (ReadWriteCmd=ACTIF) then
                  R3Register <= ReadMCUData3; -- Fetch R3
                  -- If bit 7 of R7 is set, R2 is fetched and written into R1:
                  -- the requested data is in an odd column
                  if (ParityColumn=OddColumn) then              
                    R1Register <= ReadMCUData2; -- Fetch R1 from ReadMCUData2
                  --
                  else
                    R1Register <= ReadMCUData1; -- Fetch R1 from ReadMCUData1
                  end if;
                  MAE <= STEP4;
                -- Write the data
                else
                  -- Write R1 to SaveMCUData1 for the even column
                  SaveMCUData1 <= R1Register; 
                  -- Write R1 to SaveMCUData2 for the odd column
                  SaveMCUData2 <= R1Register; 
                  
                  -- When bit 7 of R7 is set, data is written to odd columns, corresponding to register    
                  -- R2. Otherwise, data is written to even columns, corresponding to register R1.        
                  --                                                                                      
                  -- For odd columns, the LSB of R3 is updated. For even columns, the MSB is updated.    
                  -- Register R3 stores the character color as well as the underline and/or blink        
                  -- attributes.                                                                        
                  if (ParityColumn=OddColumn) then
                    SaveMCUData3 <= ReadMCUData3(7 downto 4)&R3Register(3 downto 0); -- LSB write
                    RW_VRAM      <= "110";  -- Odd columns
                  --
                  else
                    SaveMCUData3 <= R3Register(7 downto 4)&ReadMCUData3(3 downto 0); -- MSB write
                    RW_VRAM      <= "101";  -- Even columns
                  end if;
                  MAE <= STEP3;
                end if;
              --
              when STEP3 => 
                MAE <= STEP4;
              --
              when others => 
                -- Auto-increment required?
                if (IncPointer=ACTIF) then                
                  MAE <= KRLINCR7; 
                --
                else
                  MAE <= EXIT_CMD;  
                end if;                
            end case;
             
          ---------------------------------------------------------------------------------
          --                            OCT Command                                      --
          -- VRAM write/read. The VRAM pointers are R6/R7 or R4/R5.                      --
          -- The data written or read is register R1.                                    --
          ---------------------------------------------------------------------------------
          when CMD_OCT_i =>
            case MAE is 
              when STEP0 =>
                RW_VRAM <= "000"; -- VRAM in read mode
                MAE     <= STEP1;
                -- LXm / LXa: the pointer used (MP if p = 0, AP if p = 1) holds
                -- X = 39 before a possible increment (datasheet, status bits
                -- S5 and S4), even without auto-increment. AL is set by
                -- INCR6R7 or INCR5 when the increment takes place.
                if (CurrentPointer=PointerR6R7) and (R7_Bit5_0="100111") then
                  LXm <= ACTIF;
                elsif (CurrentPointer=PointerR4R5) and (R5_Bit5_0="100111") then
                  LXa <= ACTIF;
                end if;
              --
              when STEP1 =>
                -- Read mode
                if (ReadWriteCmd=ACTIF) then
                  R1Register <= ReadMCUData1; -- Fetch the data
                  MAE        <= STEP3;
                -- Write mode
                else
                  -- Write the data
                  SaveMCUData1 <= R1Register; 
                  -- Write
                  RW_VRAM      <= "001"; -- Write the data
                  MAE          <= STEP2;
                end if;
              --
              when STEP2 =>
                MAE <= STEP3;
              --
              when others =>
                -- Auto-increment required?
                if (IncPointer=ACTIF) then
                  -- Increment R6/R7
                  if (CurrentPointer=INACTIF) then
                    MAE <= INCR6R7;
                  -- Increment R4/R5
                  else
                    MAE <= INCR5;
                  end if;
                -- No increment
                else
                  MAE <= EXIT_CMD;
                end if;
            end case;
              
          --------------------------------------------------------------------------------    
          -- MVB command: Copy a single buffer.                                        --
          -- MVD command: Copy a double buffer.                                        --
          -- MVT command: Copy a triple buffer.                                        -- 
          -- The execution time required for the copy operation is identical,          --
          -- whether one, two or three buffers are copied.                             --
          -- Stop condition, bits 1-0 (a a) of the command:                            --
          --   01 : stop at the end of the source or destination buffer (row).       --
          --   10 : no stop. Datasheet (page 36): "the process never stops until    --
          --        aborted"; a main pointer overflow increments Y, so a whole       --
          --        block or page may be initialized. The copy therefore runs until  --
          --        a new command written with XQR aborts it (the Alice ROM sends a  --
          --        NOP after a fixed delay). R6 wraps from 31 to 8.                 --
          --------------------------------------------------------------------------------
          when CMD_COPY_i =>
            -- Read mode
            case MAE is
              when STEP0 =>
                RW_VRAM <= "000"; -- Read mode
                MAE     <= STEP1;
              -- Fetch the data and toggle the current pointer
              when STEP1 =>
                -- Toggle the pointer
                CurrentPointer <= not(CurrentPointer);  
                SaveMCUData1   <= ReadMCUData1; -- Fetch data no. 1
                SaveMCUData2   <= ReadMCUData2; -- Fetch data no. 2
                SaveMCUData3   <= ReadMCUData3; -- Fetch data no. 3
                MAE            <= STEP2;          
              -- Write the data
              when STEP2 =>   
                -- Check the copy type: 1, 2 or 3 buffers.
                if (CurrentCmd(1 downto 0)=CMD_MVB) then -- A single buffer is used
                  RW_VRAM <= "001";
                -- Two buffers are used
                elsif (CurrentCmd(1 downto 0)=CMD_MVD) then
                  RW_VRAM <= "011";
                -- All buffers are used (MVT)
                else
                  RW_VRAM <= "111";
                end if;
                MAE <= STEP3;
              -- Increment the pointers
              when others =>
                -- Toggle the pointer
                CurrentPointer <= not(CurrentPointer);
                MAE            <= STEP0; -- Next transfer (the stop condition clears ExecCommand)
    
                -- Check for R4/R5 pointer overflow
                -- If R5_Bit5_0 >= 39, then R5_Bit5_0 = R5_Bit5_0 - 40
                if (R5_Bit5_0>="100111") then
                  -- Reset register R5
                  R5_Bit5_0 <= "000000";
                  -- Check the exit condition
                  -- If bit 0 is set, exit on line overflow
                  if (StopCondition=ACTIF) then
                    Busy        <= INACTIF; 
                    ExecCommand <= INACTIF;
                  end if;
                else
                  -- Increment R5
                  R5_Bit5_0 <= R5_Bit5_0 + 1;
                end if;            
          
                -- Check for R6/R7 pointer overflow
                -- If R7_Bit5_0 >= 39, then R7_Bit5_0 = R7_Bit5_0 - 40
                if (R7_Bit5_0>="100111") then
                  -- Reset register R7
                  R7_Bit5_0 <= "000000";
                  -- Check the exit condition
                  -- If bit 0 is set, exit on line overflow
                  if (StopCondition=ACTIF) then
                    Busy        <= INACTIF; 
                    ExecCommand <= INACTIF;
                  -- Increment register R6
                  else
                    -- Check for register R6 overflow
                    -- If R6_Bit4_0 = 31, then R6_Bit4_0 = 8
                    if (R6_Bit4_0="11111") then
                      R6_Bit4_0 <= "01000";
                    --
                    else
                      -- Increment the R6 pointer
                      R6_Bit4_0 <= R6_Bit4_0 + 1;                    
                    end if;
                  end if;            
                --
                else
                  -- Increment R7
                  R7_Bit5_0 <= R7_Bit5_0 + 1;
                end if;
            end case;
          ---------------------------------------------------------- 
          --               Command unimplemented                  --
          --                                                      --
          --  KRC : 80 Characters - 8 bits                        --
          --  KRV : 40 Characters Variable                        --
          --  EXP : Expansion                                     --   
          --  CMP : Compression                                   --      
          --  KRE : Expanded Characters                           --                        
          ----------------------------------------------------------
          when others =>
            ExecCommand <= INACTIF;
        end case;
      end if;
  
      ----------------------------------------------------------
      --            Internal register management              --
      ----------------------------------------------------------
      -- Check for a command execution request
      if (CmdExec=ACTIF) then
        -- Reset Flag status register
        AL      <= INACTIF;           
        LXa     <= INACTIF;
        LXm     <= INACTIF;
        MSBr1   <= INACTIF; 
                
        -- Clear the command flag
        CmdExec <= INACTIF; 
  
        ----------------------------------------------------------------	 
        --       Command processing                                   --
        -- IND command                                                --
        --       7 6 5 4  3  2 1 0                                    --
        -- IND : 1 0 0 0 R/W   r                                      --
        -- Indirect commands                                          --
        ----------------------------------------------------------------		 
        if (Command=CMD_IND) then
          case INDIRECT_CMD is
            -- TGS command processing
            when CMD_TGS => 
              -- If ReadWrite is ACTIVE, the register data
              -- is transferred into R1
              if (ReadWrite=ACTIF) then
                R1Register <= TGSRegister;
              -- Write the R1 data to TGS
              else
                TGSRegister <= R1Register; 
                Mode80      <= R1Register(7); -- TGSRegister(7) : Mode40/Mode80
                Mode80_i    <= R1Register(7); -- TGSRegister(7) : Mode40/Mode80 
              end if;
                
            -- MAT command processing
            when CMD_MAT => 
              -- If ReadWrite is ACTIVE, the register data
              -- is transferred into R1
              if (ReadWrite=ACTIF) then
                R1Register <= MATRegister;
              -- Write the R1 data to MAT
              else
                MATRegister <= R1Register;
              end if;
               
            -- PAT command processing
            when CMD_PAT => 
              -- If ReadWrite is ACTIVE, the register data
              -- is transferred into R1
              if (ReadWrite=ACTIF) then
                R1Register <= PATRegister;
              -- Write the R1 data to PAT
              else
                PATRegister <= R1Register; 
              end if;	
                            
            -- DOR command processing
            when CMD_DOR => 
              -- If ReadWrite is ACTIVE, the register data
              -- is transferred into R1
              if (ReadWrite=ACTIF) then
                R1Register <= DORRegister;
              -- Write the R1 data to DOR
              else
                DORRegister <= R1Register; 
              end if;	
                
            -- ROR command processing
            when CMD_ROR =>
              -- If ReadWrite is ACTIVE, the register data
              -- is transferred into R1
              if (ReadWrite=ACTIF) then
                R1Register <= RORRegister;
              -- Write the R1 data to ROR
              else
                -- Clamp the YOR value
                if (R1Register(4 downto 0)<"01000") then
                  RORRegister(4 downto 0) <= "01000";
                  RORRegister(7 downto 5) <= R1Register(7 downto 5);
                --
                else
                  RORRegister <= R1Register;
                end if;
              end if;

            -- r = 000 : internal character ROM. Datasheet (figure 37): a slice can
            --           only be read (IND $88, slice address in R6/R7); writing is
            --           impossible. The ROM read is not implemented: no effect.
            -- r = 101 and 110 : not defined by the datasheet: no effect.
            -- (Previously these codes fell into the ROR branch and could change
            --  the displayed page and its vertical origin.)
            when others =>
              null;
          end case;
          
        ----------------------------------------------------------------	 
        -- INY command                                                --
        --       7 6 5 4 3 2 1 0                                      --
        -- INY : 1 0 1 1 0 0 0 0                                      --
        -- Increment register R6                                      --
        ----------------------------------------------------------------	 
        elsif (R0Register=CMD_INY) then
          -- Check for overflow
          if (R6_Bit4_0="11111") then
            R6_Bit4_0 <= "01000";
          --
          else
            -- Increment register R6
            R6_Bit4_0 <= R6_Bit4_0 + "0001";
          end if;
          Busy <= ACTIF;    -- The BUSY flag is set
          MAE  <= EXIT_CMD; -- Request to stop a command
  
        ----------------------------------------------------------------	 
        -- NOP, VSM and VRM commands                                  --
        --       7 6 5 4 3 2 1 0                                      --
        -- NOP : 1 0 0 1 0 0 0 1                                      --
        -- VSM : 1 0 0 1 1 0 0 0                                      --
        -- VRM : 1 0 0 1 0 1 0 0                                      -- 
        --                                                            --     
        -- The NOP command is always executed; VSM applies a mask     --
        -- to bit 2 of the STATUS register (S2), so the Sync signal   --
        -- is always zero. VRM removes the masking, and the Sync      --
        -- value becomes that of VBLANK.                              --
        ----------------------------------------------------------------	 
        elsif (Command=CMD_NOP) then
          -- VSM command: the VsyncRd masking signal is enabled
          if (R0Register(3 downto 2)=CMD_VSM) then
            VsyncRd <= ACTIF;
          -- VRM command: the VsyncRd masking signal is disabled
          elsif (R0Register(3 downto 2)=CMD_VRM) then
            VsyncRd <= INACTIF;
          end if;
          
          Busy <= ACTIF;    -- The BUSY flag is set
          MAE  <= EXIT_CMD; -- Request to stop a command
      
        -- Check that the command exists and save it
        -- for execution during the horizontal/vertical blanking
        else
          -- By default, the command exists
          ExecCommand <= ACTIF;      -- A command is pending
          Busy        <= ACTIF;      -- The BUSY flag is set
          RW_VRAM     <= "000";      -- VRAM in read mode
   
          ---------------------------------------------------------------	 
          -- CLF/CLG commands                                          --
          --       7 6 5 4 3 2 1 0                                     --
          -- CLF : 0 0 0 0 0 1 0 1                                     --
          -- CLG : 0 0 0 0 0 1 1 1                                     --
          -- Clear 24-bit or 16-bit page; fill three consecutive blocks--
          -- with the value pointed to by registers R1, R2,            --
          -- and R3.                                                   --
          ---------------------------------------------------------------	 
          if (R0Register(7 downto 2)=CMD_CLF) and (R0Register(0)=ACTIF) then
            -- Use the R6/R7 pointer
            CurrentPointer <= PointerR6R7;
            -- Save registers R1, R2 and R3.
            R1ClearCmd     <= R1Register;
            R2ClearCmd     <= R2Register;
            R3ClearCmd     <= R3Register;
            CurrentCommand <= R0Register; -- Save the command
            CurrentCmd_i   <= CMD_CLF_i;
            MAE            <= STEP0;   -- Reset the state machine
  
          ----------------------------------------------------------------	 
          -- KRF/KRG commands                                           --
          --       7 6 5 4  3  2 1 0                                    --
          -- KRF : 0 0 0 0 R/W 0 0 I                                    --
          -- KRG : 0 0 0 0 R/W 0 1 I                                    --
          -- Commands are identified based on bits 7..4                 --
          -- which are set to zero, along with bit 2, which is also set --
          -- to zero.                                                   --
          ----------------------------------------------------------------	 
          elsif (Command=CMD_KRF) and (R0Register(2)=INACTIF) then
            -- Use the R6/R7 pointer by default
            CurrentPointer <= PointerR6R7;
            CurrentCommand <= R0Register; -- Save the command
            CurrentCmd_i   <= CMD_KRF_i;
            MAE            <= STEP0;      -- Reset the state machine
           
          ----------------------------------------------------------------	 
          -- KRL command                                                --     
          --       7 6 5 4  3  2 1 0                                    --
          -- KRL : 0 1 0 1 R/W 0 0 I                                    --
          ----------------------------------------------------------------	 
          elsif (Command=CMD_KRL) and (R0Register(2 downto 1)="00") then
            -- Use the R6/R7 pointer by default
            CurrentPointer <= PointerR6R7;
            CurrentCommand <= R0Register; -- Save the command
            CurrentCmd_i   <= CMD_KRL_i;
            MAE            <= STEP0;      -- Reset the state machine
        
          ----------------------------------------------------------------	 
          -- OCT command                                                --
          --       7 6 5 4  3  2 1 0                                    --
          -- OCT : 0 0 1 1 R/W p 0 I                                    --
          ----------------------------------------------------------------          
          elsif (Command=CMD_OCT) and (R0Register(1)=INACTIF) then 
            CurrentPointer <= R0Register(2);  
            CurrentCommand <= R0Register; -- Save the command
            CurrentCmd_i   <= CMD_OCT_i;
            MAE            <= STEP0;      -- Reset the state machine
          
          ----------------------------------------------------------------		  
          -- MVB/MVD/MVT command                                        --
          --       7 6 5 4 3 2 1 0                                      --
          -- MVB : 1 1 0 1 x x x x                                      --
          -- MVD : 1 1 1 0 x x x x                                      --
          -- MVT : 1 1 1 1 x x x x                                      --
          -- Bits 7..6 set indicate a buffer copy command               --
          -- buffer                                                     --
          ----------------------------------------------------------------	
          elsif Command(3 downto 2)=CMD_COPY and (MOVE_BUFFER=ACTIF) then
            CurrentPointer <= not(R0Register(2));  
            CurrentCommand <= R0Register; -- Save the command
            CurrentCmd_i   <= CMD_COPY_i;
            MAE            <= STEP0;      -- Reset the state machine
            
          ---------------------------------------------------------- 
          --               Command unimplemented                  --
          --                                                      --
          --  KRC : 80 Characters - 8 bits                        --
          --  KRV : 40 Characters Variable                        --
          --  EXP : Expansion                                     --   
          --  CMP : Compression                                   --      
          --  KRE : Expanded Characters                           --                        
          ----------------------------------------------------------
          else
            ExecCommand <= INACTIF;
            Busy        <= INACTIF; 
          end if;
        end if;
      end if; 
    end if;
    ClkDiv2_3 <= ClkDiv2_3 + 1;
    
    -- Main pointer computing
    -- Y=0 for R6<8,
    -- Y=R6-7, to perform row linearization
    -- for R6<25
    if(R6_Bit4_0<"01000") then
      Y <= "00000"; -- Null value if R6(4 downto 0) < 8;
    --
    else
      Y <= R6_Bit4_0-"00111";  -- R6(4 downto 0) - 7; 
    end if;

    -- X=R7 for R7<40,
    -- X=R7-40 for R7>39, modulo 40
    if(R7_Bit5_0>"100111") then  
      X <= R7_Bit5_0-forty;
    --
    else
      X <= R7_Bit5_0;
    end if;

    -- Auxiliary pointer computing
    -- Y=0 for R4<8,
    -- Y=R4-7, to perform row linearization
    -- for R4<25
    if(R4_Bit4_0<"01000") then
      Yp <= "00000"; -- Null value if R4(4 downto 0) < 8;
    --
    else
      Yp <= R4_Bit4_0-"00111";  -- R4(4 downto 0) - 7; 
    end if;

    -- X=R5 for R5<40,
    -- X=R5-40 for R5>39, modulo 40
    if(R5_Bit5_0>"100111") then  
      Xp <= R5_Bit5_0-forty;
    --
    else
      Xp <= R5_Bit5_0;
    end if;
  end if;
end process;

HP <= ClkDiv2_3(1);

-------------------------------------------------------------------------------
--                    Raw VRAM Data Processing                               --
--                                                                           --
-- This module fetches and latches raw data read from the VRAM, then         --
-- performs code translation according to the selected display mode.         --
--                                                                           --
-- Supported modes:                                                          --
--   - 24-bit mode: uses the three raw data bytes QC, QB and QA to           --
--     populate registers R1, R2 and R3.                                     --
--   - 16-bit mode: uses the two raw data bytes QC and QB, then              --
--     translates them to populate registers R1, R2 and R3.                  --
-------------------------------------------------------------------------------
process(Clk, DisplayMode, QB, QC, PixelCnt, 
        ROR_Int, CntPulse40)
begin
  -- Wait for the rising edge.
  if rising_edge(Clk) then
    -- Read QC, QB and QA from the VRAM according to the ROR register.
    -- Displayed triplet: Z = ROR(7) ROR(5) ROR(6) 0 (Z3 Z2 Z1, Z0 = 0). With 8 KB,
    -- Z3 = ROR(7) is ignored. The 3 buffers are at blocks B, B+1, B+2 modulo 4 in
    -- the district (datasheet, figure 8), e.g. Z = 2 displays blocks 2, 3 and 0.
    case ROR_Int(1 downto 0) is
      -- Z = 0 (or 8) : blocks 0, 1, 2
      when "00" =>
        QC <= VRAMDISPLAY_0;
        QB <= VRAMDISPLAY_1;
        QA <= VRAMDISPLAY_2;
      -- Z = 4 (or 12) : blocks 4, 5, 6
      when "01" =>
        QC <= VRAMDISPLAY_4;
        QB <= VRAMDISPLAY_5;
        QA <= VRAMDISPLAY_6;
      -- Z = 2 (or 10) : blocks 2, 3, 0
      when "10" =>
        QC <= VRAMDISPLAY_2;
        QB <= VRAMDISPLAY_3;
        QA <= VRAMDISPLAY_0;
      -- Z = 6 (or 14) : blocks 6, 7, 4
      when others =>
        QC <= VRAMDISPLAY_6;
        QB <= VRAMDISPLAY_7;
        QA <= VRAMDISPLAY_4;
    end case;
    
    -- Reset signal for the 16-bit mode latches.
    if (h_Count=XStarDisplay-3) then
      RazLatchs         <= ACTIF;
      Convert16To24bits <= INACTIF;
    -- Trigger the 16-bit to 24-bit conversion routine for the first
    -- character of the display line.
    elsif (h_Count=XStarDisplay-1) then
      Convert16To24bits <= ACTIF;
      RazLatchs         <= INACTIF;
    -- Trigger the 16-bit to 24-bit conversion routine for all remaining
    -- characters of the display line.
    elsif (PixelCnt=5 and CntPulse40>2 and LimitDisplay=ACTIF) then
      Convert16To24bits <= ACTIF;
    --
    else
      RazLatchs         <= INACTIF;
      Convert16To24bits <= INACTIF;
    end if;
    
    ------------------------------------------------------------------------------------------
    -- Short 16-bit mode.                                                                   --
    -- QC corresponds to data A*.                                                           --
    -- QB corresponds to data B*.                                                           --
    --                                                                                      --
    -- 16-bit to 24-bit data mapping:                                                       --
    --   QR1 <-- B*                                                                         --
    --   QR2 <-- A*                                                                         --
    --   QR3 <-- A*                                                                         --
    --                                                                                      --
    -- QC and QB are translated into signals QR1, QR2 and QR3.                              --
    -- In this 16-bit mode, character data is encoded on only two bytes instead of three.   --
    -- A conversion is therefore performed to reconstruct the corresponding 24-bit          --
    -- character format required by the video pipeline.                                     --
    -- Character attributes are cleared at the beginning of each new display line.          --
    ------------------------------------------------------------------------------------------
    if (DisplayMode=ShortMode40) then
      -- Reset the attribute latches at the beginning of each new line.
      if (RazLatchs=ACTIF) then
        m_latchm        <= INACTIF;
        m_latchi        <= INACTIF;
        m_latchu        <= INACTIF; 
        m_latchc0       <= BlackColour;
        -- Immediately update the color and attribute registers.
        QR3(2 downto 0) <= BlackColour;  
        QR2(0)          <= INACTIF; -- Insert attribute.
        QR2(2)          <= INACTIF; -- Conceal attribute.
        QR2(4)          <= INACTIF; -- Underline attribute.

      -- Update of registers R1, R2 and R3.                                                 
      -- These registers are updated for only a few FPGA clock cycles in order to avoid      
      -- display artifacts caused by the latching of certain character attributes and color 
      -- information.                                                                        
      elsif (Convert16To24bits=ACTIF)  then
        -- Update the background color field of register R3.
        -- QB* --> QR3
        QR3(2 downto 0) <= m_latchc0;
        -- Update the foreground color field of register R3.
        -- QB* --> QR3
        QR3(6 downto 4) <= QC(2 downto 0);
         
        -- Update the Insert bit of register R2.
        QR2(0) <= m_latchi;
        -- Update the Conceal bit of register R2.
        QR2(2) <= m_latchm;
         
        -- Update register R1.
        -- B* --> QR1
        QR1 <= QB;
                 
        -- Process the delimiter located at the beginning of each line (negative space).
        if (QB(7 downto 5)="100") then 
          -- Register R1 is cleared.
          QR1 <= x"00";

          -- Update register R2.
          QR2(7 downto 5) <= "001";
          -- Underline bit of register R2.
          QR2(4) <= QB(2); 
          -- Clear bits 3 and 1.		  
          QR2(3) <= INACTIF;
          QR2(1) <= INACTIF;
           
          -- Enable reverse video.
          QR3(7) <= ACTIF;
          -- Disable blinking.
          QR3(3) <= INACTIF;
          
          -- Latch the Underline, Insert and Conceal bits.
          m_latchm <= QB(0);
          m_latchi <= QB(1);
          m_latchu <= QB(2); 
           
          -- Latch the background color.
          m_latchc0 <= QC(6 downto 4);
     
        -- Process the G10 character set.
        elsif (QB(7)=INACTIF and QC(7)=ACTIF) then
          -- Update register R2.
          QR2(7 downto 3) <= "00100";
          -- Clear bit 1.
          QR2(1) <= INACTIF;
           
          -- Update the blink bit of register R3.
          QR3(3) <= QC(3);
          -- Disable reverse video.
          QR3(7) <= INACTIF;
          
          -- Latch the background color.
          m_latchc0 <= QC(6 downto 4);
         
        -- Process the G0 character set.
        elsif (QB(7)=INACTIF and QC(7)=INACTIF) then
          -- Update register R2.
          QR2(7 downto 5) <= "000";
          -- Underline bit of register R2.
          QR2(4) <= m_latchu;
          -- Double-width flag.
          QR2(3) <= QC(5); 
          -- Double-height flag.		  
          QR2(1) <= QC(4);

          -- Update the blink bit of register R3.
          QR3(3) <= QC(3);
          -- Update the reverse video bit of register R3.
          QR3(7) <= QC(6);		  
         
        -- Process the G'0 character set.
        elsif (QB(7)=ACTIF and QC(7)=INACTIF) then
          -- Update register R2.
          QR2(7 downto 5) <= "100";
          -- Underline bit of register R2.
          QR2(4) <= m_latchu;
          QR2(3) <= QC(5);      
          QR2(1) <= QC(4); 

          -- Update the blink bit of register R3.
          QR3(3) <= QC(3);
          -- Update the reverse video bit of register R3.
          QR3(7) <= QC(6);
         
        -- Process the G'10 character set.
        elsif (QB(7)=ACTIF and QC(7)=ACTIF) then
          -- Update register R2.
          QR2(7 downto 3) <= "10100";
          QR2(1) <= INACTIF;   

          -- Update the blink bit of register R3.
          QR3(3) <= QC(3);
          -- Reverse video is disabled.
          QR3(7) <= INACTIF;	

          -- Latch the background color.
          m_latchc0 <= QC(6 downto 4);   
        end if;

        -- Latch the background color when bit 7 of QC is asserted.
        if (QC(7)=ACTIF) then
          -- Latch the background color.
          m_latchc0 <= QC(6 downto 4);
          -- Immediately update the background color.
          QR3(2 downto 0) <= QC(6 downto 4); 
        end if; 
      end if;
      
    -- 24-bit mode.
    else
      -- Read registers R1, R2 and R3.
      QR1 <= QC;
      QR2 <= QB;
      QR3 <= QA;
    end if;
  end if;
end process; 

-- Display mode
DisplayMode <= PATRegister(7)&TGSRegister(7 downto 6); 

--------------------------------------------------------------------------------------------------------------------------------------
--                     VRAM Memory Bank and Character Set Selection                                                                 --
--                                                                                                                                  --
-- This module implements the EF9345 VRAM bank selection mechanism                                                                  --
-- controlled by the DOR register.                                                                                                  --
--                                                                                                                                  --
-- In 40-column mode, the DOR register defines the base VRAM banks                                                                  --
-- assigned to:                                                                                                                     --
--   - Quadrichrome character definitions.                                                                                          --
--   - Bichrome semi-graphic character sets G'10 and G'11.                                                                          --
--   - User-defined alphanumeric character set G'0.                                                                                 --
--                                                                                                                                  --
--        ______________________________________________________________                                                            --
--       |      |       |       |       |       |       |       |       |                                                           --
--  DOR  | Z3Q  | Z3G'1 | Z2G'1 | Z1G'1 | Z3G'0 | Z2G'0 | Z1G'0 | Z0G'0 |                                                           --
--       |______|_______|_______|_______|_______|_______|_______|_______|                                                           --
--                                                                                                                                  --
-- Bit description:                                                                                                                 --
--                                                                                                                                  --
--   Z3Q (bit 7)                                                                                                                    --
--     Selects the Quadrichrome character definition area.                                                                          --
--       '0' : Lower 8 KB VRAM space (banks 0 to 7).                                                                                --
--       '1' : Upper 8 KB VRAM space (banks 8 to 15).                                                                               --
--                                                                                                                                  --
--     The original EF9345 supports up to 16 KB of VRAM.                                                                            --
--     This implementation supports only 8 KB; therefore Z3Q is                                                                     --
--     internally forced to '0'.                                                                                                    --
--                                                                                                                                  --
--   Z3G'1..Z1G'1 (bits 6..4)                                                                                                       --
--     Select the first VRAM bank containing the bichrome                                                                           --
--     semi-graphic character sets G'10 and G'11.                                                                                   --
--                                                                                                                                  --
--     G'10 always starts on an even-numbered bank, while                                                                           --
--     G'11 occupies the following odd-numbered bank.                                                                               --
--                                                                                                                                  --
--   Z3G'0..Z0G'0 (bits 3..0)                                                                                                       --
--     Select the VRAM bank containing the user-defined                                                                             --
--     alphanumeric character set G'0.                                                                                              --
--                                                                                                                                  --
-- Example: DOR = $23                                                                                                               --
--                                                                                                                                  --
--          __________________                                                                                                      --
-- Bank 0  | Screen Memory    |                                                                                                     --
-- Bank 1  |                  |                                                                                                     --
-- Bank 2  |__________________|                                                                                                     --
-- Bank 3  | G'0              |                                                                                                     --
--         |__________________|                                                                                                     --
-- Bank 4  | G'10             |                                                                                                     --
-- Bank 5  | G'11             |                                                                                                     --
--         |__________________|                                                                                                     --
-- Bank 6  | Q6               |                                                                                                     --
-- Bank 7  | Q7               |                                                                                                     --
--         |__________________|                                                                                                     --
--                                                                                                                                  --
-- Internal pointers generated by this module:                                                                                      --
--                                                                                                                                  --
--   SetNumber  : Derived from bits Z3G'1..Z1G'1.                                                                                   --
--                Selects the G'10/G'11 character set pair.                                                                         --
--                                                                                                                                  --
--   G0 Pointer : Points to the user-defined alphanumeric                                                                           --
--                character set (G'0).                                                                                              --
--                                                                                                                                  --
--   G10/G11    : Point to the bichrome semi-graphic                                                                                --
--                character sets.                                                                                                   --
--                                                                                                                                  --
-- Remaining pointers (R4/R5 and R6/R7) are reserved for                                                                            --
-- EF9345 command processing.                                                                                                       --
--                                                                                                                                  --
-- EnableQuad enables Quadrichrome memory addressing.                                                                               --
--                                                                                                                                  --
-- This implementation reproduces the original EF9345 behavior                                                                      --
-- while intentionally limiting the VRAM size to 8 KB.                                                                              --
--------------------------------------------------------------------------------------------------------------------------------------
process(Clk) 
begin
  if rising_edge(clk) then
    if (EnableQuad=ACTIF) then
      BlockPointer <= '0'&SetNumber(2)&SetNumber(0)&SetNumber(1);
    --
    elsif(EnableBich=ACTIF) then
	  -- UserBichromeType INACTIVE, using the pointer of the user G0 set
	  if (UserBichromeType=UserG0Bichrome) then
	    BlockPointer <= AddressUserG0;
	  -- Using the pointer of the user G10 set
	  elsif (UserG10G11Type=UserG10Bichrome) then
	    BlockPointer <= '0'&AddressUserG10&'0'; -- Bit 6=0, only 8KB of VRAM available
	  -- G11 pointer
	  else
	    BlockPointer <= '0'&AddressUserG10&'1'; -- Bit 6=0, only 8KB of VRAM available
	  end if;
    -- Registers R6/R7
    -- Linearization of the auxiliary pointer formed by registers R6 and R7
    -- The Z signal corresponds to the bank selection.
	elsif (CurrentPointer=PointerR6R7) then
	  BlockPointer(3 downto 1) <= R6Register(7)&R6Register(5)&R7Register(6);
	  if(Mode80=INACTIF) then
	    BlockPointer(0) <= R7Register(7);
	  --
	  else
	    BlockPointer(0) <= INACTIF;
	  end if; 
    -- Registers R4/R5
    -- Linearization of the auxiliary pointer formed by registers R4 and R5
    -- The Zp signal corresponds to the bank selection.
	else
	  BlockPointer <= R6Register(6)&R4Register(5)&R5Register(6)&R5Register(7);  
	end if;  
  end if;
end process;
          
-- Horizontal synchronization signal
h_Video_On <= ACTIF when(h_Count<H_VIDEO) else 
              INACTIF;
              
h_sync_n <= INACTIF when(h_Count>=H_VIDEO+H_FRONT_PORCH and h_Count<H_VIDEO+H_HORIZ_SYNC) else 
            ACTIF;

-- Vertical synchronization signal
v_Video_On <= ACTIF when(v_Count_i<V_VIDEO) else 
              INACTIF;
              
v_sync_n     <= INACTIF when(v_Count_i>=V_VIDEO+V_FRONT_PORCH and v_Count_i<V_VIDEO+V_HORIZ_SYNC) else 
                ACTIF;

-- Insert output (datasheet, page 14). The foreground dots are those generated by
-- a 1 in the character generator, before the negative attribute (the decoder
-- performs the negative by inverting the dots in 40 columns).
QROMFg      <= QROM when (Negative=INACTIF) else not QROM;
Fg80User    <= MSBUser80&MSBUser80&MSBUser80&LSBUser80&LSBUser80&LSBUser80&"00";
WindowPixel <= ACTIF when (UpdatePixel=ACTIF and FlagUbLb=INACTIF and FlagS=INACTIF) else
               INACTIF;
InsPixel    <= QIns(RVBPixel);
Overlay     <= InsPixel when (WindowPixel=ACTIF) else MarginInsert;
-- Boxing and inlay (PAT5 = 0): black is forced where I = 0, after the cursor
-- complement (the insert attribute is processed last, datasheet page 24).
ForceBlack  <= ACTIF when (WindowPixel=ACTIF and InsertMode(1)=INACTIF and InsPixel=INACTIF) else
               INACTIF;

-- RGB signal generation
-- The FlagUbLb and FlagS flags allow updating the half-margins based on the Ub and Lb bits of the PAT register.
green <= MarginColour(1)      when(FlagUbLb=ACTIF or FlagS=ACTIF)               else -- Display half-margins based on Ub, Lb bits of PAT register. 
         MarginColour(1)      when(Border=ACTIF)                                else -- Display border
         '0'                  when(ForceBlack=ACTIF)                            else -- Insert: black forced (boxing, inlay)
         not Qgreen(RVBPixel) when(UpdatePixel=ACTIF and LatchComplement=ACTIF) else -- Update line pixels with complement
         Qgreen(RVBPixel)     when(UpdatePixel=ACTIF)                           else -- Update line pixels
         INACTIF;                                                                    -- Display frame in black

blue <= MarginColour(2)       when(FlagUbLb=ACTIF or FlagS=ACTIF)               else -- Display half-margins based on Ub, Lb bits of PAT register. 
        MarginColour(2)       when(Border=ACTIF)                                else -- Display border
        '0'                   when(ForceBlack=ACTIF)                            else -- Insert: black forced (boxing, inlay)
        not Qblue(RVBPixel)   when(UpdatePixel=ACTIF and LatchComplement=ACTIF) else -- Update line pixels with complement
        Qblue(RVBPixel)       when(UpdatePixel=ACTIF)                           else -- Update line pixels
        INACTIF;                                                                     -- Display frame in black

red <= MarginColour(0)        when(FlagUbLb=ACTIF or FlagS=ACTIF)               else -- Display half-margins based on Ub, Lb bits of PAT register. 
       MarginColour(0)        when(Border=ACTIF)                                else -- Display border
       '0'                    when(ForceBlack=ACTIF)                            else -- Insert: black forced (boxing, inlay)
       not Qred(RVBPixel)     when(UpdatePixel=ACTIF and LatchComplement=ACTIF) else -- Update line pixels with complement
       Qred(RVBPixel)         when(UpdatePixel=ACTIF)                           else -- Update line pixels
       INACTIF;                                                                      -- Display frame in black

------------------------------------------------------------------------------------
-- Generate the colors for quadrichrome characters pointed to by R3.              --
-- The R3 register is organized as follows:                                       --
--  Bit7    Bit6    Bit5     Bit4    Bit3    Bit2    Bit1    Bit0                 --
--  White   Cyan   Magenta   Blue    Yellow  Green   Red     Black                --
-- The rightmost asserted bit defines Color 0, the second asserted bit            --
-- defines Color 1, the third asserted bit defines Color 2, and the fourth        --
-- asserted bit defines Color 3.                                                  --
-- If more than four bits are set, the remaining asserted bits are ignored.       --
-- If fewer than four bits are set, the undefined colors are assigned to white.   --
-- The purpose of this combinational logic is to generate the four color signals  --
-- (Color0, Color1, Color2 and Color3) according to the asserted bits, starting   --
-- from bit 0 up to bit 7.                                                        --
-- The advantage of this implementation is that the entire processing is purely   --
-- combinational, making the color signals available immediately. Although a      --
-- sequential implementation would have required less logic, it would also have   --
-- introduced additional latency.                                                 --
------------------------------------------------------------------------------------
Color0 <= BlackColour   when (CBlack=ACTIF)   else
          RedColour     when (CRed=ACTIF)     else
          GreenColour   when (CGreen=ACTIF)   else
          YellowColour  when (CYellow=ACTIF)  else
          BlueColour    when (CBlue=ACTIF)    else
          MagentaColour when (CMagenta=ACTIF) else
          CyanColour    when (CCyan=ACTIF)    else        
          WhiteColour;
        
Color1 <= RedColour     when (CRed=ACTIF     and Color0/=RedColour)     else
          GreenColour   when (CGreen=ACTIF   and Color0/=GreenColour)   else
          YellowColour  when (CYellow=ACTIF  and Color0/=YellowColour)  else
          BlueColour    when (CBlue=ACTIF    and Color0/=BlueColour)    else
          MagentaColour when (CMagenta=ACTIF and Color0/=MagentaColour) else
          CyanColour    when (CCyan=ACTIF    and Color0/=CyanColour)    else          
          WhiteColour;   

        
Color2 <= GreenColour   when (CGreen=ACTIF   and Color1/=GreenColour   and Color0/=GreenColour)   else
          YellowColour  when (CYellow=ACTIF  and Color1/=YellowColour  and Color0/=YellowColour)  else
          BlueColour    when (CBlue=ACTIF    and Color1/=BlueColour    and Color0/=BlueColour)    else
          MagentaColour when (CMagenta=ACTIF and Color1/=MagentaColour and Color0/=MagentaColour) else
          CyanColour    when (CCyan=ACTIF    and Color1/=CyanColour    and Color0/=CyanColour)    else
          WhiteColour;  
          
Color3 <= WhiteColour   when(CWhite=ACTIF)   else
          CyanColour    when(CCyan=ACTIF)    else
          MagentaColour when(CMagenta=ACTIF) else
          BlueColour    when (CBlue=ACTIF)   else
          YellowColour  when (CYellow=ACTIF) else
          WhiteColour;

    
-- Set the cursor modes
-- bit5 bit4
--  0     0  --> Steady cursor, inverts the character.
--  1     0  --> Blinking cursor, inverts the character.
--  0     1  --> Steady cursor, underlines the character.
--  1     1  --> Blinking cursor, underlines the character.
CursorMode <= CM;

------------------------------------------------------------------------------------------
--                          Cursor Display Enable Generation                            --
--                                                                                      --
-- The C flag (bit 6) of the MAT register enables cursor display when it is set.        --
--                                                                                      --
-- In 40-column mode, the cursor is displayed when the current VRAM address matches     --
-- MainPointer, which corresponds to the primary address formed by registers R6 and R7. --
--                                                                                      --
-- In 80-column mode, the address parity must also be taken into account before         --
-- asserting the DisplayCursor signal.                                                  --
------------------------------------------------------------------------------------------
process(Int_DISP_VRAMAddr, MainPointer(9 downto 0), C, Mode80_i, ParityRow, ParityColumn)
variable Test0 : std_logic;
variable Test1 : std_logic;
begin
  Test0 := INACTIF;
  if(Int_DISP_VRAMAddr=MainPointer(9 downto 0)) then
    Test0 := ACTIF; 
  end if;
  
  Test1 := INACTIF;
  if(ParityRow=ParityColumn) or (Mode80_i=INACTIF) then
    Test1 := ACTIF; 
  end if;
   
  DisplayCursor <= Test0 and Test1 and c;
end process;


PATBlink   <= EnableBlinking; -- Blink enable (PAT register)
PATConceal <= EnableMask;     -- Character masking enable (PAT register)
     
-- Computation of the final address for pointers R6/R7
-- Y is multiplied by 40 + X
MainPointer <= Y*forty+X;
      
-- Computation of the final address for pointers R4/R5
-- Yp is multiplied by 40 + Xp
AuxiliaryPointer <= Yp*forty+Xp;

-- Validation of line 1 when register R4 or R6 is <8 and has an odd value.
-- Test on R4_Bit4_0 and R6_Bit4_0 < 8.
EnableLine <= ACTIF when(R4_Bit4_0(4 downto 3)="00" and R4_Bit4_0(0)=ACTIF and CurrentPointer=PointerR4R5) else  
              ACTIF when(R6_Bit4_0(4 downto 3)="00" and R6_Bit4_0(0)=ACTIF and CurrentPointer=PointerR6R7) else 
              INACTIF;

             
-- MCU VRAM addressing
VRAM_Ad_MCU <= MainPointer(9 downto 0) when (CurrentPointer=PointerR6R7) else
               AuxiliaryPointer(9 downto 0);
 
-- VRAM addressing for display management
VRAM_Ad_DISP <= DISP_VRAMAddr;

-- Bank numbers.
-- The 16 KB space of the EF9345 is made of 16 blocks of 1 KB, Z = D(1:0) & B(1:0),
-- grouped in 4 districts of 4 blocks. The 2 or 3 buffers of a character code (and
-- the row buffers displayed) lie at successive block addresses MODULO 4 inside a
-- district (datasheet, figure 8 and page 11: "row buffers lay inside a district,
-- at two or three successive block addresses (modulo 4)"). Only the block bits
-- B(1:0) are incremented; the district bit is kept.
-- With 8 KB, Z3 (physical A13) is ignored: block Z is the same memory as block
-- Z + 8, as on an 8 KB EF9345 board where A13 is not connected.
-- (Previously bp+1 and bp+2 were computed modulo 8: a code starting at block 2 or
-- 3 of a district spilled into the next district, e.g. into the displayed page.)
bp  <= to_integer(unsigned(BlockPointer(2 downto 0)));
-- Integer arithmetic (district = bp / 4, block = bp mod 4): it avoids the
-- ambiguous "&" between the STD_LOGIC_UNSIGNED and NUMERIC_STD packages.
bp1 <= 4*(bp/4) + ((bp+1) mod 4);
bp2 <= 4*(bp/4) + ((bp+2) mod 4);

-- Routing of display-related VRAM data: bank of the user-defined character
-- slice (Z3 ignored, as for the CPU accesses).
VRAMDisplay_array(0) <= VRAMDISPLAY_0;
VRAMDisplay_array(1) <= VRAMDISPLAY_1;
VRAMDisplay_array(2) <= VRAMDISPLAY_2;
VRAMDisplay_array(3) <= VRAMDISPLAY_3;
VRAMDisplay_array(4) <= VRAMDISPLAY_4;
VRAMDisplay_array(5) <= VRAMDISPLAY_5;
VRAMDisplay_array(6) <= VRAMDISPLAY_6;
VRAMDisplay_array(7) <= VRAMDISPLAY_7;
UserCaracter <= VRAMDisplay_array(bp);

-------------------------
-- VRAM R/W management --
-------------------------
-- RW_VRAM(0) writes bank bp, RW_VRAM(1) bank bp1, RW_VRAM(2) bank bp2.
process(RW_VRAM, bp, bp1, bp2)
begin
  VRAMWe <= (others => INACTIF);

  if (RW_VRAM(0)=ACTIF) then
    VRAMWe(bp) <= ACTIF;
  end if;

  if (RW_VRAM(1)=ACTIF) then
    VRAMWe(bp1) <= ACTIF;
  end if;

  if (RW_VRAM(2)=ACTIF) then
    VRAMWe(bp2) <= ACTIF;
  end if;
end process;

-------------------------------------------------
--      VRAM write output bus management       --
-------------------------------------------------
-- SaveMCUData1 goes to bank bp, SaveMCUData2 to bank bp1, SaveMCUData3 to bank
-- bp2. The other banks receive SaveMCUData1 but are not write-enabled.
process(bp1, bp2, SaveMCUData1, SaveMCUData2, SaveMCUData3)
begin
  for i in 0 to 7 loop
    if (i=bp1) then
      VRAMOutMCU_array(i) <= SaveMCUData2;
    elsif (i=bp2) then
      VRAMOutMCU_array(i) <= SaveMCUData3;
    else
      VRAMOutMCU_array(i) <= SaveMCUData1;
    end if;
  end loop;
end process;

-- VRAM write output bus management
VRAMOutMCU_0 <= VRAMOutMCU_array(0);
VRAMOutMCU_1 <= VRAMOutMCU_array(1);
VRAMOutMCU_2 <= VRAMOutMCU_array(2);
VRAMOutMCU_3 <= VRAMOutMCU_array(3);
VRAMOutMCU_4 <= VRAMOutMCU_array(4);
VRAMOutMCU_5 <= VRAMOutMCU_array(5);
VRAMOutMCU_6 <= VRAMOutMCU_array(6);
VRAMOutMCU_7 <= VRAMOutMCU_array(7);

-- MCU VRAM data routing
VRAMInMCU_array_1(0) <= VRAMInMCU_0; -- Memory bank0
VRAMInMCU_array_1(1) <= VRAMInMCU_1; -- Memory bank1
VRAMInMCU_array_1(2) <= VRAMInMCU_2; -- Memory bank2
VRAMInMCU_array_1(3) <= VRAMInMCU_3; -- Memory bank3
VRAMInMCU_array_1(4) <= VRAMInMCU_4; -- Memory bank4
VRAMInMCU_array_1(5) <= VRAMInMCU_5; -- Memory bank5
VRAMInMCU_array_1(6) <= VRAMInMCU_6; -- Memory bank6
VRAMInMCU_array_1(7) <= VRAMInMCU_7; -- Memory bank7

-- The 3 bytes of a code are read from banks bp, bp1 and bp2
ReadMCUData1 <= VRAMInMCU_array_1(bp);
ReadMCUData2 <= VRAMInMCU_array_1(bp1);
ReadMCUData3 <= VRAMInMCU_array_1(bp2);

end Behavioral;


