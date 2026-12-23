// Compare decoded samples on the same texel grid. PNG encoders can differ.
// Build as C++23 with -I../Kit/jobs -lpng -lz. Optional OpenMP uses one
// pair of plates per worker. Both roots must contain the selected variants.
#include "plates.hpp"
#include <atomic>
#include <mutex>

struct Variant {
    string family;
    int id;
};

static string compare(const string& host, const string& returned, const Variant& variant,
                      int channelGroup, int edge) {
    const auto& [family, id] = variant;
    string layer = channelGroup == 0 ? "colour" : channelGroup == 1 ? "traits" :
                   family == "fur" ? "length-um" : "height";
    string file = "/" + family + "-" + number(id) + "/" + layer + ".png";

    auto cpu = Plate::read(host + file);
    auto gpu = Plate::read(returned + file);
    const int channels = channelGroup == 0 ? 4 : channelGroup == 1 ? 3 : 1;
    const int bits = channels == 1 ? 16 : 8;
    for (auto im : {&cpu, &gpu}) {
        demand(im->w == edge && im->h == edge && im->bits == bits &&
               im->ch == channels, "Unexpected layout in " + file);
    }

    int pixels = 0, samples = 0, peak = 0, xPeak = -1, yPeak = -1, cPeak = -1;
    int overOne = 0, overFour = 0, alpha = 0, cutout = 0;
    uint64_t sum = 0;
    for (int y = 0; y < cpu.h; ++y) {
        size_t row = y * cpu.step();
        if (std::memcmp(cpu.v.data() + row, gpu.v.data() + row, cpu.step()) == 0) continue;
        for (int x = 0; x < cpu.w; ++x) {
            int first = (y * cpu.w + x) * channels;
            bool changed = false;
            for (int c = 0; c < channels; ++c) {
                int i = first + c;
                int a = bits == 16 ? cpu.scalar(i) : cpu.v[i];
                int b = bits == 16 ? gpu.scalar(i) : gpu.v[i];
                int error = std::abs(a - b);
                if (!error) continue;
                if (error > peak) {
                    peak = error;
                    xPeak = x;
                    yPeak = y;
                    cPeak = c;
                }
                ++samples;
                sum += error;
                changed = true;
                overOne += error > 1;
                overFour += error > 4;
                if (c == 3) {
                    ++alpha;
                    // This is the same outline threshold used by proof.cc.
                    cutout += (a >= 96) != (b >= 96);
                }
            }
            pixels += changed;
        }
    }

    std::ostringstream row;
    row << family << "," << id << "," << layer << "," << bits << "," << channels << ","
        << cpu.w * cpu.h << "," << pixels << "," << samples << "," << peak << ","
        << overOne << "," << overFour << "," << sum << "," << xPeak << "," << yPeak
        << "," << cPeak << "," << alpha << "," << cutout << "\n";
    return row.str();
}

int main(int argc, char** argv) {
    const bool smoke = argc == 4 && string(argv[3]) == "--smoke";
    if (argc != 3 && !smoke) {
        std::cerr << "compare-masters HOST_ROOT RETURNED_ROOT [--smoke]\n";
        return 2;
    }
    vector<Variant> variants;
    auto add = [&](const string& family, int count, int firstSmoke) {
        for (int i = 0; i < (smoke ? 2 : count); ++i)
            variants.push_back({family, smoke ? firstSmoke + i : i});
    };
    // The smoke ranges match Kit/jobs/run.sbatch.
    add("fur", 48, 7);
    add("leaf", 12, 5);
    add("branch", 72, 22);
    const int total = 3 * static_cast<int>(variants.size());
    vector<string> rows(total);
    std::mutex output;
    std::atomic<int> failures{0};
#ifdef _OPENMP
#pragma omp parallel for schedule(dynamic, 1)
#endif
    for (int i = 0; i < total; ++i) {
        try {
            rows[i] = compare(argv[1], argv[2], variants[i / 3], i % 3, smoke ? 512 : 8192);
        } catch (const std::exception& error) {
            std::lock_guard<std::mutex> lock(output);
            std::cerr << error.what() << "\n";
            ++failures;
        }
    }
    if (failures) return 1;
    std::cout << "family,id,layer,bits,channels,pixels,pixels_changed,samples_changed,"
                 "max_difference,samples_over_1,samples_over_4,sum_difference,peak_x,"
                 "peak_y,peak_channel,alpha_changed,outline_changed\n";
    for (const auto& row : rows) std::cout << row;
    return std::cout.good() ? 0 : 1;
}
