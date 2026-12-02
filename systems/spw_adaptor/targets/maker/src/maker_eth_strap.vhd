---------------------------------------------------------------------------------------------------
-- Description
---------------------------------------------------------------------------------------------------
-- VSC8541 strap and reset for the Maker Board, at 100 Mb/s.
--
-- The board's REFCLK_SEL resistors lose to the PHY's internal pull-ups, so the PHY samples a
-- 125 MHz reference unless the fabric drives the straps and then releases reset. REFCLK_SEL is
-- 0,1: a 50 MHz reference. COMA_MODE is held low. GTX_CLK is the 125 MHz gigabit clock and is
-- held low; the MAC is configured for 100 Mb/s and takes its transmit clock from the PHY.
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
entity maker_eth_strap is
    port (
        Clk         : in  std_logic;
        Rst_n       : in  std_logic;
        RefClkSel0  : out std_logic;
        RefClkSel1  : out std_logic;
        ComaMode    : out std_logic;
        GtxClk      : out std_logic;
        Eth_nReset  : out std_logic
    );
end entity;

---------------------------------------------------------------------------------------------------
-- Architecture
---------------------------------------------------------------------------------------------------
architecture rtl of maker_eth_strap is

    -- 50 MHz, about 1.3 ms with the PHY held in reset after the fabric is running.
    signal Count : unsigned(15 downto 0);

begin

    RefClkSel0 <= '0';
    RefClkSel1 <= '1';
    ComaMode   <= '0';
    GtxClk     <= '0';
    Eth_nReset <= Count(Count'high);

    p_reset : process (Clk) is
    begin
        if rising_edge(Clk) then
            if Rst_n = '0' then
                Count <= (others => '0');
            elsif Count(Count'high) = '0' then
                Count <= Count + 1;
            end if;
        end if;
    end process;

end architecture;
