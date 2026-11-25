#include <stdint.h>
#include <stdio.h>

#define IMG_WIDTH 7
#define IMG_HEIGHT 7
#define N_SIZE 3

int main(void)
{
    static const uint8_t input[IMG_HEIGHT][IMG_WIDTH] = {
        {0, 0, 0, 0, 0, 0, 0},
        {0, 0, 0, 0, 0, 0, 0},
        {0, 0, 0, 0, 0, 0, 0},
        {0, 0, 0, 20, 4, 0, 0},
        {0, 0, 0, 0, 0, 0, 0},
        {0, 0, 0, 0, 0, 0, 0},
        {0, 0, 0, 0, 0, 0, 0}
    };

    static const int nucleu[N_SIZE][N_SIZE] = {
        {0, 0, 0},
        {0, 3, -1},
        {0, 0, 0}
    };

    int result[IMG_HEIGHT][IMG_WIDTH] = { 0 };

    if ((N_SIZE != 3 && N_SIZE != 5 && N_SIZE != 7) ||
        N_SIZE > IMG_WIDTH || N_SIZE > IMG_HEIGHT) {
        printf("Dimensiune invalida pentru nucleu.\n");
        return 1;
    }

    int out_width = IMG_WIDTH - N_SIZE + 1;
    int out_height = IMG_HEIGHT - N_SIZE + 1;

    printf("Imaginea:\n");
    for (int y = 0; y < IMG_HEIGHT; ++y) {
        for (int x = 0; x < IMG_WIDTH; ++x) {
            printf("%4u", (unsigned)input[y][x]);
        }
        printf("\n");
    }

    printf("\nNucleul %dx%d:\n", N_SIZE, N_SIZE);
    for (int y = 0; y < N_SIZE; ++y) {
        for (int x = 0; x < N_SIZE; ++x) {
            printf("%4d", nucleu[y][x]);
        }
        printf("\n");
    }

    for (int y = 0; y < out_height; ++y) {
        for (int x = 0; x < out_width; ++x) {
            int sum = 0;

            for (int ny = 0; ny < N_SIZE; ++ny) {
                for (int nx = 0; nx < N_SIZE; ++nx) {
                    sum += (int)input[y + ny][x + nx] * nucleu[ny][nx];
                }
            }

            if (sum < 0) {
                sum = 0;
            }
            else if (sum > 255) {
                sum = 255;
            }

            result[y][x] = sum;
        }
    }

    printf("\nRezultat %dx%d:\n", out_height, out_width);
    for (int y = 0; y < out_height; ++y) {
        for (int x = 0; x < out_width; ++x) {
            printf("%4d", result[y][x]);
        }
        printf("\n");
    }

    return 0;
}

//intrebari: Pixelii sa ramana trimis cate unul pe 8 biti sau ca in lab in cuvant de 32
//ce pixeli ar trebuii sa adaug prin reducerea la imagine si nucleu
//