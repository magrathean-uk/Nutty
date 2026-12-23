// Test visible fractions at a moving texture footprint in the 36 mm field.
// All coordinates are in native source pixels. Mixed bytes are a negative control.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <stdexcept>
#include <vector>

using Byte = std::uint8_t;
constexpr int N = 8192, W = 1024;
constexpr int channels = 7;
constexpr const char* labels[channels] = {
    "coverage16", "means_soft", "moments_filter", "moments_shade",
    "packed_point", "packed_filter_bytes", "packed_shade"
};
struct Field {
    Byte mean[8], sd[8], bits[8], shadowed[8];
};
std::vector<Field> lut(W*W);
std::vector<Byte> occ(N*N);
void check(bool ok) { if (!ok) throw std::runtime_error("Invalid shadow input"); }

void load(const char *path) {
    std::ifstream f(path, std::ios::binary);
    std::vector<Byte> strip(8*N*17);
    for (int y=0; y<W; ++y) {
        check(bool(f.read(reinterpret_cast<char*>(strip.data()),strip.size())));
        for (int x=0; x<W; ++x) {
            Field &cell=lut[y*W+x];
            int totals[8]{}, squares[8]{};
            for (int v=0; v<8; ++v) for (int u=0; u<8; ++u) {
                int q=v*N+x*8+u;
                unsigned char mask=0;
                for (int d=0; d<8; ++d) {
                    int value=strip[17*q+d*2];
                    totals[d]+=value;
                    squares[d]+=value*value;
                    if (strip[17*q+d*2+1]*90>16*255) {
                        mask |= (1<<d);
                        cell.shadowed[d]++;
                    }
                }
                occ[y*8*N+q]=mask;
            }
            for (int d=0; d<8; ++d) {
                double avg=totals[d]/64.;
                double stddev=std::sqrt(squares[d]/64. - avg*avg);
                cell.mean[d]=std::lround(avg);
                cell.sd[d]=std::lround(stddev*2.);
                cell.bits[d]=(std::lround(avg*31./255.)<<3) | std::lround(7.*std::sqrt(stddev/127.5));
            }
        }
    }
    check(f.peek()==EOF);
}
double soft(double mean, double scale) {
    double u=std::clamp(.5+(mean-16)/(2.*scale),0.,1.);
    return u*u*(3.-2.*u);
}
double packed(unsigned a, unsigned b) {
    int v=a&7, w=b&7;
    return soft(((a>>3)+(b>>3))*(45./31.),std::max(.35,(v*v+w*w)*(45./49.)));
}
using Values=std::array<double, channels>;
Values sample(int x, int y, int d) {
    Values vals{};
    int e=(d+1)%8;
    int col=x/8,row=y/8;
    double fx=x%8/8., fy=y%8/8.;
    double mu=0, sd=0, a=0, b=0;
    for (int j=0; j<2; ++j) for(int i=0; i<2; ++i) {
        const auto &f=lut[(row+j)*W+(col+i)%W];
        double weight=(i?fx:1.-fx)*(j?fy:1.-fy);
        double m=(f.mean[d]+f.mean[e])*(45./255.);
        double s=(f.sd[d]+f.sd[e])*(45./255.);
        mu+=weight*m;
        sd+=weight*s;
        a+=weight*f.bits[d];
        b+=weight*f.bits[e];
        vals[0]+=weight*f.shadowed[d]/64.;
        vals[1]+=weight*soft(m,8.);
        vals[3]+=weight*soft(m,std::max(.35,s));
        if (i==(fx>=.5) && j==(fy>=.5)) vals[4]=packed(f.bits[d],f.bits[e]);
        vals[6]+=weight*packed(f.bits[d],f.bits[e]);
    }
    vals[2]=soft(mu,std::max(.35,sd));
    vals[5]=packed(std::lround(a),std::lround(b));
    return vals;
}
double reference(int x,int y,int d) {
    int count=0;
    for (int j=0;j<8;++j) for (int i=0;i<8;++i)
        count+=(occ[(y+j)*N+(x+i)%N]>>d)&1;
    return count/64.;
}
struct Stats {
    unsigned long long steps=0, spikes=0;
    std::array<int,2001> hist{};
    double change=0;
    void push(double delta) {
        double absolute=std::abs(delta);
        hist.at(std::lround(absolute*1000))++;
        change+=absolute;
        spikes+=absolute>.10+1e-10;
        ++steps;
    }
    void save(const char* group, int k) const {
        unsigned long long count=0;
        int p=0;
        while ((count+=hist[p])*100<steps*95) p++;
        std::printf("%s,%s,%llu,%.6f,%.1f,%.6f\n",group,labels[k],steps,
                    change*100./steps,p*.1,spikes*100./steps);
    }
};
void trial(const char *name,double dx,double dy,int count) {
    Stats metrics[channels];
    for (int path=0; path<1024; ++path) {
        int beginX=(path*3989)%N;
        int span=N-24-static_cast<int>(std::ceil(dy*(count-1)));
        int beginY=N-17-(path*1867)%span;
        Values last[8]{};
        for (int i=0; i<count; ++i) {
            int x=(beginX+static_cast<int>(std::lround(i*dx)))%N;
            int y=beginY-static_cast<int>(std::lround(i*dy));
            check(x>=0 && y>=0 && y<N-8);
            for (int d=0; d<8; ++d) {
                double truth=reference(x,y,d);
                auto predicted=sample(x,y,d);
                if (x%8==0 && y%8==0) check(predicted[0]==truth);
                for (int k=0; k<channels; ++k) {
                    double error=predicted[k]-truth;
                    if (i>0) metrics[k].push(error-last[d][k]);
                    last[d][k]=error;
                }
            }
        }
    }
    for (int k=0;k<channels;++k) metrics[k].save(name,k);
}
int main(int argc, char** argv) {
    check(argc==2);
    load(argv[1]);
    std::puts("motion,method,pairs,mean_change_error_pp,p95_change_error_pp,over10pp_percent");
    trial("side_1px",1,0,65);
    trial("up_1px",0,1,65);
    trial("run60",0,1.5*4096/60,60);
    trial("run120",0,1.5*4096/120,119);
    trial("turn60",1.57*N/(2*std::acos(-1.)*60),1.5*4096/60,60);
    trial("turn120",1.57*N/(2*std::acos(-1.)*120),1.5*4096/120,119);
}
