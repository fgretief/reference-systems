---------------------------------------------------------------------------------------------------
-- Description
---------------------------------------------------------------------------------------------------
-- AHB-Lite slave to AXI4-Lite master, one word at a time, one clock. The Maker board uses
-- this between the SmartFusion2 MSS FIC_0 master and spw_adapter_main. HSIZE is two bits
-- and HRESP is one bit, which is the MSS FIC_0 shape. HTRANS(1) starts a transfer.
-- HREADY stays low from the data phase until AXI4-Lite returns B or R. A non-OKAY AXI
-- response is HRESP = 1 for that completion cycle. WSTRB is all ones: the MSS software
-- uses 32-bit accesses. The low 12 address bits are the ones spw_adapter_main decodes;
-- the full 32-bit HADDR is still forwarded.
--
-- Documentation: systems/spw_adaptor/README.md

---------------------------------------------------------------------------------------------------
-- Libraries
---------------------------------------------------------------------------------------------------
library ieee;
    use ieee.std_logic_1164.all;
    use ieee.numeric_std.all;

---------------------------------------------------------------------------------------------------
-- Entity
---------------------------------------------------------------------------------------------------
entity ahbl_to_axilite is
    port (
        Clk                 : in    std_logic;
        Rst_n               : in    std_logic;
        -- AHB-Lite slave, MSS FIC_0 widths.
        Haddr               : in    std_logic_vector(31 downto 0);
        Htrans              : in    std_logic_vector(1 downto 0);
        Hwrite              : in    std_logic;
        Hsize               : in    std_logic_vector(1 downto 0);
        Hwdata              : in    std_logic_vector(31 downto 0);
        Hready              : out   std_logic;
        Hrdata              : out   std_logic_vector(31 downto 0);
        Hresp               : out   std_logic;
        -- AXI4-Lite master.
        M_AxiLite_AwAddr    : out   std_logic_vector(31 downto 0);
        M_AxiLite_AwValid   : out   std_logic;
        M_AxiLite_AwReady   : in    std_logic;
        M_AxiLite_WData     : out   std_logic_vector(31 downto 0);
        M_AxiLite_WStrb     : out   std_logic_vector(3 downto 0);
        M_AxiLite_WValid    : out   std_logic;
        M_AxiLite_WReady    : in    std_logic;
        M_AxiLite_BResp     : in    std_logic_vector(1 downto 0);
        M_AxiLite_BValid    : in    std_logic;
        M_AxiLite_BReady    : out   std_logic;
        M_AxiLite_ArAddr    : out   std_logic_vector(31 downto 0);
        M_AxiLite_ArValid   : out   std_logic;
        M_AxiLite_ArReady   : in    std_logic;
        M_AxiLite_RData     : in    std_logic_vector(31 downto 0);
        M_AxiLite_RResp     : in    std_logic_vector(1 downto 0);
        M_AxiLite_RValid    : in    std_logic;
        M_AxiLite_RReady    : out   std_logic
    );
end entity;

---------------------------------------------------------------------------------------------------
-- Architecture
---------------------------------------------------------------------------------------------------
architecture rtl of ahbl_to_axilite is

    type t_state is (ST_IDLE, ST_DATA, ST_WADDR, ST_WDATA, ST_BRESP, ST_RADDR, ST_RDATA);

    signal State    : t_state;
    signal Addr_r   : std_logic_vector(31 downto 0);
    signal Write_r  : std_logic;
    signal Wdata_r  : std_logic_vector(31 downto 0);
    signal Hrdata_r : std_logic_vector(31 downto 0);
    signal Hresp_r  : std_logic;

begin

    Hready <= '1' when State = ST_IDLE else '0';
    Hrdata <= Hrdata_r;
    Hresp  <= Hresp_r;

    M_AxiLite_AwAddr  <= Addr_r;
    M_AxiLite_AwValid <= '1' when State = ST_WADDR else '0';
    M_AxiLite_WData   <= Wdata_r;
    M_AxiLite_WStrb   <= "1111";
    M_AxiLite_WValid  <= '1' when State = ST_WDATA else '0';
    M_AxiLite_BReady  <= '1' when State = ST_BRESP else '0';
    M_AxiLite_ArAddr  <= Addr_r;
    M_AxiLite_ArValid <= '1' when State = ST_RADDR else '0';
    M_AxiLite_RReady  <= '1' when State = ST_RDATA else '0';

    -----------------------------------------------------------------------------------------------
    -- Address phase while idle. The following cycle is the AHB data phase: HWDATA is valid then,
    -- and HREADY is already low. HSIZE is unused; the transfer is a 32-bit word.
    -----------------------------------------------------------------------------------------------
    p_ahb : process (Clk) is
    begin
        if rising_edge(Clk) then
            if Rst_n = '0' then
                State    <= ST_IDLE;
                Addr_r   <= (others => '0');
                Write_r  <= '0';
                Wdata_r  <= (others => '0');
                Hrdata_r <= (others => '0');
                Hresp_r  <= '0';
            else
                case State is
                    when ST_IDLE =>
                        Hresp_r <= '0';
                        if Htrans(1) = '1' then
                            Addr_r  <= Haddr;
                            Write_r <= Hwrite;
                            State   <= ST_DATA;
                        end if;

                    when ST_DATA =>
                        if Write_r = '1' then
                            Wdata_r <= Hwdata;
                            State   <= ST_WADDR;
                        else
                            State <= ST_RADDR;
                        end if;

                    when ST_WADDR =>
                        if M_AxiLite_AwReady = '1' then
                            State <= ST_WDATA;
                        end if;

                    when ST_WDATA =>
                        if M_AxiLite_WReady = '1' then
                            State <= ST_BRESP;
                        end if;

                    when ST_BRESP =>
                        if M_AxiLite_BValid = '1' then
                            if M_AxiLite_BResp = "00" then
                                Hresp_r <= '0';
                            else
                                Hresp_r <= '1';
                            end if;
                            State <= ST_IDLE;
                        end if;

                    when ST_RADDR =>
                        if M_AxiLite_ArReady = '1' then
                            State <= ST_RDATA;
                        end if;

                    when ST_RDATA =>
                        if M_AxiLite_RValid = '1' then
                            Hrdata_r <= M_AxiLite_RData;
                            if M_AxiLite_RResp = "00" then
                                Hresp_r <= '0';
                            else
                                Hresp_r <= '1';
                            end if;
                            State <= ST_IDLE;
                        end if;
                end case;
            end if;
        end if;
    end process;

end architecture;
