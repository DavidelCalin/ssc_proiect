library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity conv2d is
    generic (
        K_SIZE     : positive := 3; --schimbare la size prin switch uri pe placa?
        IMG_WIDTH  : positive := 7;
        IMG_HEIGHT : positive := 7
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        valid_in  : in  std_logic;
        pixel_in  : in  std_logic_vector(7 downto 0);
        weights   : in  std_logic_vector(K_SIZE*K_SIZE*8-1 downto 0);

        valid_out : out std_logic;
        pixel_out : out std_logic_vector(7 downto 0)
    );
end entity conv2d;

architecture rtl of conv2d is

    constant MAX_PIX     : positive := 49;
    constant TREE_LEVELS : positive := 6;  

    type line_buffer_t is array (0 to K_SIZE-2, 0 to IMG_WIDTH-1)
        of std_logic_vector(7 downto 0);

    type window_t is array (0 to K_SIZE-1, 0 to K_SIZE-1)
        of std_logic_vector(7 downto 0);

    type tree_t is array (0 to TREE_LEVELS, 0 to MAX_PIX-1)
        of signed(23 downto 0);

    signal line_buffer : line_buffer_t;
    signal window_reg  : window_t;
    signal tree_pipe   : tree_t;
    signal valid_pipe  : std_logic_vector(0 to TREE_LEVELS);

    signal row_count : integer range 0 to IMG_HEIGHT-1 := 0;
    signal col_count : integer range 0 to IMG_WIDTH-1 := 0;

    function pix_at_level(level : natural; total_pix : positive)
        return positive is
        variable count : natural := total_pix;
    begin
        for i in 1 to level loop
            count := (count + 1) / 2;
        end loop;

        return count;
    end function;

begin

    assert K_SIZE = 3 or K_SIZE = 5 or K_SIZE = 7
        report "K_SIZE trebuie sa fie 3, 5 sau 7"
        severity failure;

    assert IMG_WIDTH >= K_SIZE and IMG_HEIGHT >= K_SIZE
        report "Imaginea trebuie sa fie cel putin la fel de mare ca nucleul"
        severity failure;

    process(clk)
        variable window_now   : window_t;
        variable window_valid : boolean;
        variable sample       : std_logic_vector(7 downto 0);
        variable previous_row : integer;
        variable pixel_value  : signed(8 downto 0);
        variable weight_value : signed(7 downto 0);
        variable product      : signed(16 downto 0);
    begin
        if rising_edge(clk) then
            if rst = '1' then
                row_count  <= 0;
                col_count  <= 0;
                valid_pipe <= (others => '0');
                valid_out  <= '0';
                pixel_out  <= (others => '0');

                line_buffer <= (others => (others => (others => '0')));
                window_reg  <= (others => (others => (others => '0')));
                tree_pipe   <= (others => (others => (others => '0')));

            else
                window_valid := false;
                window_now := window_reg;
              --mutarea si schimbarea nucleului
                if valid_in = '1' then
                    if col_count = 0 then
                        window_now := (others => (others => (others => '0')));
                    end if;
                    for r in 0 to K_SIZE-1 loop
                        if r = K_SIZE-1 then
                            sample := pixel_in;
                        else
                            previous_row := row_count - (K_SIZE-1-r);

                            if previous_row >= 0 then
                                sample := line_buffer(
                                    previous_row mod (K_SIZE-1),
                                    col_count
                                );
                            else
                                sample := (others => '0');
                            end if;
                        end if;

                        if col_count = 0 then
                            window_now(r, K_SIZE-1) := sample;
                        else
                            for c in 0 to K_SIZE-2 loop
                                window_now(r, c) := window_reg(r, c+1);
                            end loop;

                            window_now(r, K_SIZE-1) := sample;
                        end if;
                    end loop;
                    line_buffer(row_count mod (K_SIZE-1), col_count)
                        <= pixel_in;

                    window_reg <= window_now;

                    if row_count >= K_SIZE-1 and col_count >= K_SIZE-1 then
                        window_valid := true;
                    end if;

                    if col_count = IMG_WIDTH-1 then
                        col_count <= 0;

                        if row_count = IMG_HEIGHT-1 then
                            row_count <= 0;
                        else
                            row_count <= row_count + 1;
                        end if;
                    else
                        col_count <= col_count + 1;
                    end if;
                end if;

                --calcularea produselor                
                for i in 0 to MAX_PIX-1 loop    
                    if i < K_SIZE*K_SIZE and window_valid then
                        pixel_value := signed(
                            '0' & window_now(i / K_SIZE, i mod K_SIZE)
                        );

                        weight_value := signed(
                            weights(i*8+7 downto i*8)
                        );

                        product := pixel_value * weight_value;
                        tree_pipe(0, i) <= resize(product, 24);
                    else
                        tree_pipe(0, i) <= (others => '0');
                    end if;
                end loop;

                -- Arborele si paralelizarea pentru adunarile produselor 
                for level in 1 to TREE_LEVELS loop
                    for i in 0 to MAX_PIX-1 loop
                        if i < pix_at_level(level, K_SIZE*K_SIZE) then
                            if (2*i + 1) <
                                pix_at_level(level-1, K_SIZE*K_SIZE) then

                                tree_pipe(level, i) <=
                                    tree_pipe(level-1, 2*i) +
                                    tree_pipe(level-1, 2*i+1);
                            else
                                tree_pipe(level, i) <=
                                    tree_pipe(level-1, 2*i);
                            end if;
                        else
                            tree_pipe(level, i) <= (others => '0');
                        end if;
                    end loop;
                end loop;

                --nu stiu daca merge aici ca teoretic ar trebuii sa trimita si prin pipeline bit-ul  si sa intarzie
                if window_valid then
                    valid_pipe(0) <= '1';
                else
                    valid_pipe(0) <= '0';
                end if;

                for level in 1 to TREE_LEVELS loop
                    valid_pipe(level) <= valid_pipe(level-1);
                end loop;

                valid_out <= valid_pipe(TREE_LEVELS);

                -- Incadrare in interval 0-255
                if valid_pipe(TREE_LEVELS) = '1' then
                    if tree_pipe(TREE_LEVELS, 0) < to_signed(0, 24) then
                        pixel_out <= (others => '0');
                    elsif tree_pipe(TREE_LEVELS, 0) > to_signed(255, 24) then
                        pixel_out <= (others => '1');
                    else
                        pixel_out <= std_logic_vector(
                            to_unsigned(
                                to_integer(tree_pipe(TREE_LEVELS, 0)),
                                8
                            )
                        );
                    end if;
                end if;
            end if;
        end if;
    end process;

end architecture rtl;