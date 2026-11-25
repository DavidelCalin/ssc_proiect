library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity test_branch is
    generic (
        K_SIZE : positive := 5
    );
end entity;

architecture sim of test_branch is
    constant IMG_SIZE : positive := 7;
    constant OUT_SIZE : positive := IMG_SIZE-K_SIZE+1;
    constant CENTER   : natural := (K_SIZE/2)*K_SIZE + (K_SIZE/2);
    constant TARGET   : natural :=
        ((IMG_SIZE-K_SIZE)/2)*OUT_SIZE + ((IMG_SIZE-K_SIZE)/2);

    signal clk       : std_logic := '0';
    signal rst       : std_logic := '1';
    signal valid_in  : std_logic := '0';
    signal pixel_in  : std_logic_vector(7 downto 0) := (others => '0');

    signal weights : std_logic_vector(K_SIZE*K_SIZE*8-1 downto 0)
                     := (others => '0');

    signal valid_out : std_logic;
    signal pixel_out : std_logic_vector(7 downto 0);
    signal frame_done: std_logic := '0';
begin
    clk <= not clk after 5 ns;

    dut : entity work.conv2d
        generic map (
            K_SIZE     => K_SIZE,
            IMG_WIDTH  => IMG_SIZE,
            IMG_HEIGHT => IMG_SIZE
        )
        port map (
            clk       => clk,
            rst       => rst,
            valid_in  => valid_in,
            pixel_in  => pixel_in,
            weights   => weights,
            valid_out => valid_out,
            pixel_out => pixel_out
        );

    stimulus : process
        variable test_weights :
            std_logic_vector(K_SIZE*K_SIZE*8-1 downto 0);
        variable value : integer;
    begin
        test_weights := (others => '0');

        test_weights(CENTER*8+7 downto CENTER*8) :=
            std_logic_vector(to_signed(3, 8));

        test_weights((CENTER+1)*8+7 downto (CENTER+1)*8) :=
            std_logic_vector(to_signed(-1, 8));

        weights <= test_weights;

        wait until rising_edge(clk);
        wait until rising_edge(clk);
        rst <= '0';

        for i in 0 to IMG_SIZE*IMG_SIZE-1 loop
            if i = 3*IMG_SIZE+3 then
                value := 20;
            elsif i = 3*IMG_SIZE+4 then
                value := 4;
            else
                value := 0;
            end if;

            pixel_in <= std_logic_vector(to_unsigned(value, 8));
            valid_in <= '1';
            wait until rising_edge(clk);
        end loop;

        valid_in <= '0';

        for i in 0 to 10 loop
            wait until rising_edge(clk);
        end loop;

        frame_done <= '1';
        wait;
    end process;

    checker : process
        variable output_index : natural := 0;
        variable expected    : integer;
    begin
        loop
            wait until rising_edge(clk);
            wait for 1 ns;

            if valid_out = '1' then
                if output_index = TARGET then
                    expected := 56;
                else
                    expected := 0;
                end if;

                assert to_integer(unsigned(pixel_out)) = expected
                    report "Valoare de iesire incorecta la index " &
                           integer'image(output_index)
                    severity failure;

                output_index := output_index + 1;
            end if;

            if frame_done = '1' then
                assert output_index = OUT_SIZE*OUT_SIZE
                    report "Numar incorect de pixeli validi la iesire"
                    severity failure;

                report "Test trecut pentru K_SIZE=" &
                       integer'image(K_SIZE)
                    severity note;
                wait;
            end if;
        end loop;
    end process;
end architecture;