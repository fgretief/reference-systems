---------------------------------------------------------------------------------------------------
-- Description
---------------------------------------------------------------------------------------------------
-- Fabric block of spw_adaptor, shared by the Maker and Everest targets. One OpenWire port,
-- with no OpenSPP and no RMAP. The CPU port is an AXI4-Lite slave. On the Maker board an
-- AHB-Lite to AXI4-Lite bridge sits in front of it, because the SmartFusion2 MSS FIC_0
-- master is AHB-Lite. On Everest the Mi-V AXI4 master reaches this slave through the
-- interconnect. Four single-ended pins leave the device; the LVDS drivers and receivers
-- sit outside the FPGA.
--
-- Clk is 50 MHz. On the Maker board that net is MCCC_CLK_BASE. On Everest it is the CCC
-- fabric clock. The AXI master clock has to be this same clock. OpenWire transmits at
-- Clk / RunDiv_g = 10 Mb/s.
--
-- Only the low 12 address bits are decoded, so the slave can sit on any 4 KB boundary.
-- On the Maker board the CPU window is the FIC region at 0x30000000. Accesses are
-- 32-bit words. WSTRB is ignored.
--
--   offset  register
--   0x000   STATUS  read. bit 0 tx ready, bit 1 rx valid, bit 2 rx last, bit 3 rx EEP,
--                   bit 4 tx dropped, bit 8 OpenWire interrupt
--   0x004   TX      write. bits 7:0 character, bit 8 end of packet, bit 9 error end of packet
--   0x008   RX      read. bits 7:0 character, bit 8 end of packet, bit 9 EEP, bit 31 valid.
--                   A read with bit 31 set takes the character out of the holding register.
--   0x00C   CTRL    write. bit 0 clears the tx-dropped flag and the latched interrupt
--   0x010   LED     read/write. bits 7:0, 1 means LED on. The pins are active low.
--                   The Maker board uses all eight. Everest uses bits 3:0 (D1 to D4).
--   0x014   BTN     read. bit 0 is User_Pb1, bit 1 is User_Pb2. 1 means pressed.
--                   Maker: USER_PB1 (SW1) and USER_PB2 (SW2), high while pressed.
--                   Everest: S2 and S3, wired straight through.
--   0x100   OpenWire management block, AXI4-Lite, 256 bytes. Word accesses.
--
-- Documentation: systems/spw_adaptor/README.md

---------------------------------------------------------------------------------------------------
-- Libraries
---------------------------------------------------------------------------------------------------
library ieee;
    use ieee.std_logic_1164.all;
    use ieee.numeric_std.all;

library openwire;

---------------------------------------------------------------------------------------------------
-- Entity
---------------------------------------------------------------------------------------------------
entity spw_adapter_main is
    port (
        -- 50 MHz fabric clock. Reset is active low.
        Clk                 : in    std_logic;
        Rst_n               : in    std_logic;
        -- AXI4-Lite slave. Address bits above 11 are ignored.
        S_AxiLite_AwAddr    : in    std_logic_vector(31 downto 0);
        S_AxiLite_AwValid   : in    std_logic;
        S_AxiLite_AwReady   : out   std_logic;
        S_AxiLite_WData     : in    std_logic_vector(31 downto 0);
        S_AxiLite_WStrb     : in    std_logic_vector(3 downto 0);
        S_AxiLite_WValid    : in    std_logic;
        S_AxiLite_WReady    : out   std_logic;
        S_AxiLite_BResp     : out   std_logic_vector(1 downto 0);
        S_AxiLite_BValid    : out   std_logic;
        S_AxiLite_BReady    : in    std_logic;
        S_AxiLite_ArAddr    : in    std_logic_vector(31 downto 0);
        S_AxiLite_ArValid   : in    std_logic;
        S_AxiLite_ArReady   : out   std_logic;
        S_AxiLite_RData     : out   std_logic_vector(31 downto 0);
        S_AxiLite_RResp     : out   std_logic_vector(1 downto 0);
        S_AxiLite_RValid    : out   std_logic;
        S_AxiLite_RReady    : in    std_logic;
        -- SpaceWire, single ended
        Spw_DOut            : out   std_logic;
        Spw_SOut            : out   std_logic;
        Spw_DIn             : in    std_logic;
        Spw_SIn             : in    std_logic;
        -- Active low at the pin. A 1 in the LED register lights the LED.
        Led                 : out   std_logic_vector(7 downto 0);
        -- High while pressed.
        User_Pb1            : in    std_logic;
        User_Pb2            : in    std_logic
    );
end entity;

---------------------------------------------------------------------------------------------------
-- Architecture
---------------------------------------------------------------------------------------------------
architecture rtl of spw_adapter_main is

    constant C_LINK_HZ : real := 50.0e6;
    constant C_RUNDIV  : positive := 5;
    constant C_OKAY    : std_logic_vector(1 downto 0) := "00";

    type t_wr is (WR_IDLE, WR_MIB, WR_RESP);
    type t_rd is (RD_IDLE, RD_MIB, RD_RESP);

    signal Rst : std_logic;

    signal WrState : t_wr;
    signal RdState : t_rd;
    signal AwPend  : std_logic;
    signal WPend   : std_logic;
    signal AwAddr_r : unsigned(11 downto 0);
    signal WData_r  : std_logic_vector(31 downto 0);
    signal WrAddr   : unsigned(11 downto 0);
    signal WrData   : std_logic_vector(31 downto 0);
    signal RdAddr   : unsigned(11 downto 0);
    signal BResp_r  : std_logic_vector(1 downto 0);
    signal RData_r  : std_logic_vector(31 downto 0);
    signal RResp_r  : std_logic_vector(1 downto 0);

    signal TxPend  : std_logic;
    signal TxData  : std_logic_vector(7 downto 0);
    signal TxLast  : std_logic;
    signal TxDrop  : std_logic;
    signal TxReady : std_logic;

    signal RxFull  : std_logic;
    signal RxData  : std_logic_vector(7 downto 0);
    signal RxLast  : std_logic;
    signal RxPop   : std_logic;

    signal LedOn : std_logic_vector(7 downto 0);
    signal PbMeta : std_logic_vector(1 downto 0);
    signal PbSync : std_logic_vector(1 downto 0);

    signal PktTxData  : std_logic_vector(7 downto 0);
    signal PktTxLast  : std_logic;
    signal PktTxValid : std_logic;
    signal PktRxData  : std_logic_vector(7 downto 0);
    signal PktRxLast  : std_logic;
    signal PktRxValid : std_logic;
    signal PktRxReady : std_logic;

    signal Irq    : std_logic;
    signal IrqLat : std_logic;

    signal MibAwAddr  : std_logic_vector(7 downto 0);
    signal MibAwValid : std_logic;
    signal MibAwReady : std_logic;
    signal MibWData   : std_logic_vector(31 downto 0);
    signal MibWValid  : std_logic;
    signal MibWReady  : std_logic;
    signal MibBResp   : std_logic_vector(1 downto 0);
    signal MibBValid  : std_logic;
    signal MibArAddr  : std_logic_vector(7 downto 0);
    signal MibArValid : std_logic;
    signal MibArReady : std_logic;
    signal MibRData   : std_logic_vector(31 downto 0);
    signal MibRResp   : std_logic_vector(1 downto 0);
    signal MibRValid  : std_logic;

    signal RegRead : std_logic_vector(31 downto 0);
    signal RxWord  : std_logic_vector(31 downto 0);

begin

    Rst <= not Rst_n;

    S_AxiLite_AwReady <= '1' when WrState = WR_IDLE and AwPend = '0' else '0';
    S_AxiLite_WReady  <= '1' when WrState = WR_IDLE and WPend = '0' else '0';
    S_AxiLite_ArReady <= '1' when RdState = RD_IDLE else '0';
    S_AxiLite_BValid  <= '1' when WrState = WR_RESP else '0';
    S_AxiLite_BResp   <= BResp_r;
    S_AxiLite_RValid  <= '1' when RdState = RD_RESP else '0';
    S_AxiLite_RData   <= RData_r;
    S_AxiLite_RResp   <= RResp_r;

    -----------------------------------------------------------------------------------------------
    -- OpenWire. Time codes and distributed interrupts are left off. The management port is the
    -- 256-byte window at offset 0x100.
    -----------------------------------------------------------------------------------------------
    i_wire : entity openwire.owr_core
        generic map (
            LinkClkFreq_g   => C_LINK_HZ,
            TxFifoDepth_g   => 16,
            RxFifoDepth_g   => 16,
            TimeCodes_g     => false,
            Interrupts_g    => false,
            LinkDisabled_g  => false,
            LinkStart_g     => true,
            AutoStart_g     => true,
            RunDiv_g        => C_RUNDIV,
            SyncStages_g    => 2
        )
        port map (
            Rst               => Rst,
            UserClk           => Clk,
            LinkClk           => Clk,
            MgmtClk           => Clk,
            S_Pkt_TData       => PktTxData,
            S_Pkt_TLast       => PktTxLast,
            S_Pkt_TValid      => PktTxValid,
            S_Pkt_TReady      => TxReady,
            M_Pkt_TData       => PktRxData,
            M_Pkt_TLast       => PktRxLast,
            M_Pkt_TValid      => PktRxValid,
            M_Pkt_TReady      => PktRxReady,
            S_Tc_TData        => (others => '0'),
            S_Tc_TValid       => '0',
            S_Tc_TReady       => open,
            M_Tc_TData        => open,
            M_Tc_TValid       => open,
            M_Tc_TReady       => '1',
            S_Int_TData       => (others => '0'),
            S_Int_TValid      => '0',
            S_Int_TReady      => open,
            S_IntAck_TData    => (others => '0'),
            S_IntAck_TValid   => '0',
            S_IntAck_TReady   => open,
            M_Int_TData       => open,
            M_Int_TValid      => open,
            M_Int_TReady      => '1',
            M_IntAck_TData    => open,
            M_IntAck_TValid   => open,
            M_IntAck_TReady   => '1',
            S_AxiLite_ArAddr  => MibArAddr,
            S_AxiLite_ArValid => MibArValid,
            S_AxiLite_ArReady => MibArReady,
            S_AxiLite_AwAddr  => MibAwAddr,
            S_AxiLite_AwValid => MibAwValid,
            S_AxiLite_AwReady => MibAwReady,
            S_AxiLite_WData   => MibWData,
            S_AxiLite_WStrb   => "1111",
            S_AxiLite_WValid  => MibWValid,
            S_AxiLite_WReady  => MibWReady,
            S_AxiLite_BResp   => MibBResp,
            S_AxiLite_BValid  => MibBValid,
            S_AxiLite_BReady  => '1',
            S_AxiLite_RData   => MibRData,
            S_AxiLite_RResp   => MibRResp,
            S_AxiLite_RValid  => MibRValid,
            S_AxiLite_RReady  => '1',
            Irq               => Irq,
            Spw_DOut          => Spw_DOut,
            Spw_SOut          => Spw_SOut,
            Spw_DIn           => Spw_DIn,
            Spw_SIn           => Spw_SIn,
            Phy_TxEn          => open,
            Phy_RxEn          => open
        );

    PktTxData  <= TxData;
    PktTxLast  <= TxLast;
    PktTxValid <= TxPend;
    PktRxReady <= (not RxFull) or RxPop;

    RegRead <= (
        0      => (not TxPend) or TxReady,
        1      => RxFull,
        2      => RxLast,
        3      => RxLast and RxData(0),
        4      => TxDrop,
        8      => IrqLat,
        others => '0'
    );

    RxWord <= RxFull & "000000000000000000000" & (RxLast and RxData(0)) & RxLast & RxData;

    -- Active-low board LEDs: a 1 in the register lights the LED.
    Led <= not LedOn;

    -- A completed read of RX takes the character. The data was already registered.
    RxPop <= '1' when RdState = RD_RESP and S_AxiLite_RReady = '1'
                  and RdAddr(8) = '0' and RdAddr(7 downto 0) = x"08" and RxFull = '1'
             else '0';

    -----------------------------------------------------------------------------------------------
    -- AXI4-Lite. One write and one read can be in flight. Offset 0x100 is forwarded to the
    -- OpenWire management port. Local registers answer with OKAY.
    -----------------------------------------------------------------------------------------------
    p_axilite : process (Clk) is
        variable AwNow  : std_logic;
        variable WNow   : std_logic;
        variable Addr_v : unsigned(11 downto 0);
        variable Data_v : std_logic_vector(31 downto 0);
    begin
        if rising_edge(Clk) then
            if Rst_n = '0' then
                WrState    <= WR_IDLE;
                RdState    <= RD_IDLE;
                AwPend     <= '0';
                WPend      <= '0';
                AwAddr_r   <= (others => '0');
                WData_r    <= (others => '0');
                WrAddr     <= (others => '0');
                WrData     <= (others => '0');
                RdAddr     <= (others => '0');
                BResp_r    <= C_OKAY;
                RData_r    <= (others => '0');
                RResp_r    <= C_OKAY;
                TxPend     <= '0';
                TxData     <= (others => '0');
                TxLast     <= '0';
                TxDrop     <= '0';
                RxFull     <= '0';
                RxData     <= (others => '0');
                RxLast     <= '0';
                IrqLat     <= '0';
                MibAwAddr  <= (others => '0');
                MibAwValid <= '0';
                MibWData   <= (others => '0');
                MibWValid  <= '0';
                MibArAddr  <= (others => '0');
                MibArValid <= '0';
                LedOn      <= (others => '0');
                PbMeta     <= (others => '0');
                PbSync     <= (others => '0');
            else
                PbMeta <= User_Pb2 & User_Pb1;
                PbSync <= PbMeta;
                if Irq = '1' then
                    IrqLat <= '1';
                end if;

                if RxPop = '1' then
                    RxFull <= '0';
                end if;
                if PktRxValid = '1' and PktRxReady = '1' then
                    RxData <= PktRxData;
                    RxLast <= PktRxLast;
                    RxFull <= '1';
                end if;

                if TxPend = '1' and TxReady = '1' then
                    TxPend <= '0';
                end if;

                if MibAwValid = '1' and MibAwReady = '1' then
                    MibAwValid <= '0';
                end if;
                if MibWValid = '1' and MibWReady = '1' then
                    MibWValid <= '0';
                end if;
                if MibArValid = '1' and MibArReady = '1' then
                    MibArValid <= '0';
                end if;

                AwNow  := AwPend;
                Addr_v := AwAddr_r;
                if WrState = WR_IDLE and AwPend = '0' and S_AxiLite_AwValid = '1' then
                    AwNow  := '1';
                    Addr_v := unsigned(S_AxiLite_AwAddr(11 downto 0));
                end if;
                WNow   := WPend;
                Data_v := WData_r;
                if WrState = WR_IDLE and WPend = '0' and S_AxiLite_WValid = '1' then
                    WNow   := '1';
                    Data_v := S_AxiLite_WData;
                end if;

                case WrState is
                    when WR_IDLE =>
                        if AwNow = '1' and WNow = '1' then
                            AwPend <= '0';
                            WPend  <= '0';
                            WrAddr <= Addr_v;
                            WrData <= Data_v;
                            if Addr_v(8) = '1' then
                                WrState    <= WR_MIB;
                                MibAwAddr  <= std_logic_vector(Addr_v(7 downto 0));
                                MibWData   <= Data_v;
                                MibAwValid <= '1';
                                MibWValid  <= '1';
                            else
                                if Addr_v(7 downto 0) = x"04" then
                                    if TxPend = '0' or TxReady = '1' then
                                        TxData <= Data_v(7 downto 0);
                                        TxLast <= Data_v(8);
                                        if Data_v(8) = '1' then
                                            TxData <= (0 => Data_v(9), others => '0');
                                        end if;
                                        TxPend <= '1';
                                    else
                                        TxDrop <= '1';
                                    end if;
                                elsif Addr_v(7 downto 0) = x"0C" and Data_v(0) = '1' then
                                    TxDrop <= '0';
                                    IrqLat <= '0';
                                elsif Addr_v(7 downto 0) = x"10" then
                                    LedOn <= Data_v(7 downto 0);
                                end if;
                                BResp_r <= C_OKAY;
                                WrState <= WR_RESP;
                            end if;
                        else
                            AwPend   <= AwNow;
                            WPend    <= WNow;
                            AwAddr_r <= Addr_v;
                            WData_r  <= Data_v;
                        end if;

                    when WR_MIB =>
                        if MibBValid = '1' then
                            BResp_r <= MibBResp;
                            WrState <= WR_RESP;
                        end if;

                    when WR_RESP =>
                        if S_AxiLite_BReady = '1' then
                            WrState <= WR_IDLE;
                        end if;
                end case;

                case RdState is
                    when RD_IDLE =>
                        if S_AxiLite_ArValid = '1' then
                            RdAddr <= unsigned(S_AxiLite_ArAddr(11 downto 0));
                            if S_AxiLite_ArAddr(8) = '1' then
                                RdState    <= RD_MIB;
                                MibArAddr  <= S_AxiLite_ArAddr(7 downto 0);
                                MibArValid <= '1';
                            else
                                if S_AxiLite_ArAddr(7 downto 0) = x"08" then
                                    RData_r <= RxWord;
                                elsif S_AxiLite_ArAddr(7 downto 0) = x"00" then
                                    RData_r <= RegRead;
                                elsif S_AxiLite_ArAddr(7 downto 0) = x"10" then
                                    RData_r <= (23 downto 0 => '0') & LedOn;
                                elsif S_AxiLite_ArAddr(7 downto 0) = x"14" then
                                    RData_r <= (29 downto 0 => '0') & PbSync;
                                else
                                    RData_r <= (others => '0');
                                end if;
                                RResp_r <= C_OKAY;
                                RdState <= RD_RESP;
                            end if;
                        end if;

                    when RD_MIB =>
                        if MibRValid = '1' then
                            RData_r <= MibRData;
                            RResp_r <= MibRResp;
                            RdState <= RD_RESP;
                        end if;

                    when RD_RESP =>
                        if S_AxiLite_RReady = '1' then
                            RdState <= RD_IDLE;
                        end if;
                end case;
            end if;
        end if;
    end process;

end architecture;
