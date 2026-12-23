// The one-kilopixel proxy is evaluated on every block. Azimuth bins of odd
// index are always held out. Heights 8, 16, 24 and 32 are held out as well.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <vector>

namespace {
using Byte = std::uint8_t;
using Count = std::uint64_t;
constexpr int width = 8192, outWidth = width / 8;
constexpr int tests[] = {8, 16, 24, 32};
constexpr int levels[] = {4, 12, 20, 36};
constexpr int methods = 12;
constexpr const char *names[methods] = {
    "threshold8", "soft8", "moments8", "coverage4", "coverage8", "packed4", "packed8",
    "mean5sd3", "mean6sd2", "shared8", "shared4", "shared2"
};
constexpr int sizeMiB[] = {8, 8, 16, 16, 32, 8, 16, 8, 8, 9, 10, 12};
void check(bool ok, const char *why) {
    if (!ok) throw std::runtime_error(why);
}

struct Metric {
    Count cases = 0, excessive = 0;
    double sum = 0, bias = 0;
    std::array<Count, 1001> residual{};
    void add(double estimate, double truth) {
        const double e = estimate - truth;
        const double abs = std::abs(e);
        cases++;
        sum += abs;
        bias += e;
        excessive += abs > 0.10 + 1e-10;
        residual[static_cast<unsigned>(abs * 1000 + 0.5)]++;
    }
    void show(const char *group, int i, int elevation) const {
        Count total = 0;
        int p95 = 0;
        while ((total += residual[p95]) * 100 < cases * 95) p95++;
        std::printf("%s,%s,%d,%d,%llu,%.6f,%.6f,%.1f,%.6f\n", group, names[i], sizeMiB[i],
                    elevation, static_cast<unsigned long long>(cases), sum * 100 / cases,
                    bias * 100 / cases, p95 * .1, excessive * 100.0 / cases);
    }
};
Metric all[2][methods][4], join[methods][4], wrap[methods][4], fork[methods][4];

struct Block {
    int sum[17]{}, sumsquared[16]{}, truth[16][4]{}, count[8][4]{};
    double average[8]{}, deviation[8]{}, plain[8][4]{}, packed[8][4]{};
    double five[8]{}, six[8]{}, sd3[8]{}, sd2[8]{}, shared[3][8]{};
    void add(const Byte *p) {
        for (int a = 0; a < 16; a++) {
            int value = p[a];
            sum[a] += value;
            for (int k = 0; k < 4; k++) truth[a][k] += value * 90 > tests[k] * 255;
            if ((a & 1) == 0) {
                sumsquared[a/2] += value * value;
                for (int k = 0; k < 4; k++) count[a/2][k] += value * 90 > levels[k] * 255;
            }
        }
        sum[16] += p[16];
    }
    void finish(const Byte *proxy) {
        check((sum[16] + 32) / 64 == proxy[8], "sky differs");
        for (int d = 0; d < 8; d++) {
            check((sum[d*2] + 32) / 64 == proxy[d], "proxy differs");
            average[d] = proxy[d] * 90. / 255;
            double mean = sum[d*2] / 64.;
            double sd = std::sqrt(sumsquared[d] / 64. - mean * mean);
            deviation[d] = std::round(sd * 2) * 45. / 255;
            five[d] = std::round(31 * mean / 255.) * 90. / 31;
            six[d] = std::round(63 * mean / 255.) * 90. / 63;
            auto nonUniform = [sd](int top) {
                double bin = std::round(top * std::sqrt(sd / 127.5)) / top;
                return 45 * bin * bin;
            };
            sd3[d] = nonUniform(7);
            sd2[d] = nonUniform(3);
            for (int k = 0; k < 4; k++) {
                int n = count[d][k];
                plain[d][k] = ((255*n + 32)/64)/255.;
                packed[d][k] = ((15*n + 32)/64)/15.;
            }
        }
        for (int i = 0; i < 3; ++i) {
            int group = 8 >> i;
            for (int first = 0; first < 8; first += group) {
                double sumSD = 0;
                for (int j = first; j < first + group; ++j) sumSD += deviation[j];
                double sigma = std::round(sumSD / group * 255. / 45.) * 45. / 255.;
                for (int j = first; j < first + group; ++j) shared[i][j] = sigma;
            }
        }
    }
    double coverage(int axis, int k, int stride, bool quantised) const {
        auto &data = quantised ? packed : plain;
        int a = (axis / stride) * stride / 2, b = (a + stride / 2) % 8;
        double t = (axis % stride) / double(stride);
        int low = k == 3 ? 2 : k;
        double v = double(tests[k] - levels[low]) / (levels[low+1] - levels[low]);
        return std::lerp(std::lerp(data[a][low], data[b][low], t),
                         std::lerp(data[a][low+1], data[b][low+1], t), v);
    }
    void measure(int x, int y) const {
        bool atJoin = y >= 304 && y < 312;
        bool atWrap = x < 4 || x >= outWidth - 4;
        bool atFork = x >= 532 && x < 564 && y >= 497 && y < 529;
        for (int axis = 0; axis < 16; axis++) {
            int a = axis / 2, b = ((axis + 1) / 2) % 8;
            double mu = .5 * (average[a] + average[b]);
            double sd = .5 * (deviation[a] + deviation[b]);
            for (int k = 0; k < 4; k++) {
                const double ref = truth[axis][k] / 64.;
                const double diff = mu - tests[k];
                auto soft = [diff](double radius) {
                    double t = std::clamp(0.5 + diff / (2. * radius), 0., 1.);
                    return t*t*(3.-2.*t);
                };
                auto compact = [&](const double *mean, const double *sigma) {
                    double r = std::max(.35, sigma[a] + sigma[b]);
                    double t = std::clamp(.5 + (.5*(mean[a]+mean[b]) - tests[k]) / (2.*r), 0., 1.);
                    return t*t*(3.-2.*t);
                };
                double p[] = { diff > 0 ? 1. : 0., soft(8.), soft(std::max(0.35, sd * 2.)),
                               coverage(axis,k,4,false), coverage(axis,k,2,false),
                               coverage(axis,k,4,true), coverage(axis,k,2,true),
                               compact(five,sd3), compact(six,sd2), compact(average,shared[0]),
                               compact(average,shared[1]), compact(average,shared[2]) };
                for (int j = 0; j < methods; j++) {
                    all[axis & 1][j][k].add(p[j], ref);
                    if (axis & 1) {
                        if (atJoin) join[j][k].add(p[j], ref);
                        if (atWrap) wrap[j][k].add(p[j], ref);
                        if (atFork) fork[j][k].add(p[j], ref);
                    }
                }
            }
        }
    }
};
}
int main(int argc, char **argv) {
    check(argc == 3, "Expected the master and its proxy");
    std::ifstream full(argv[1], std::ios::binary), proxy(argv[2], std::ios::binary);
    std::vector<Byte> rows(8 * width * 17), p(outWidth * 9);
    Count total[17]{}, covered = 0;
    for (int y = 0; y < outWidth; y++) {
        check(bool(full.read(reinterpret_cast<char *>(rows.data()), rows.size())), "short master");
        check(bool(proxy.read(reinterpret_cast<char *>(p.data()), p.size())), "short proxy");
        for (int x = 0; x < outWidth; x++) {
            Block block;
            for (int r = 0; r < 8; r++)
                for (int c = 0; c < 8; c++)
                    block.add(rows.data() + (width * r + x * 8 + c) * 17);
            block.finish(p.data() + x * 9);
            block.measure(x, y);
            for (int j = 0; j < 17; j++) total[j] += block.sum[j];
            covered += block.truth[0][1];
        }
    }
    check(full.peek() == EOF && proxy.peek() == EOF, "extra bytes");
    for (auto s : total) std::cerr << s << " ";
    std::cerr << "\nRight 16 degrees shadowed " << covered << " of " << width * width << "\n";
    std::cout << "sample,method,MiB_no_sky,angle_degrees,cases,mae_pp,bias_pp,p95_pp,over10pp_percent\n";
    for (int j = 0; j < methods; j++) for (int k = 0; k < 4; k++) {
        all[0][j][k].show("even",j,tests[k]);
        all[1][j][k].show("held",j,tests[k]);
        join[j][k].show("join",j,tests[k]);
        wrap[j][k].show("wrap",j,tests[k]);
        fork[j][k].show("fork",j,tests[k]);
    }
}
